import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'analysis/night_report.dart';
import 'analysis/trends.dart';
import 'night_calendar.dart';
import 'night_sync.dart';
import 'shell.dart';
import 'storage/night_store.dart';

/// What the lock screen and home screen widgets show (ios/BreatheWidgets).
///
/// The widgets cannot see the app's data. The app saves small notes for
/// them in a shared space on the phone and asks them to redraw:
///  - 'night': the latest recorded night's score;
///  - 'program': today's plan and a dated preview for tomorrow;
///  - 'recorderSince': the active recording start time, or an empty string.
/// Nothing here leaves the phone.

/// The latest night's score, its band (0 quiet to 3 heavy), the evening it
/// began and, only when the score has dropped from the baseline, by how many
/// percent. Empty when no night has a score yet. Uses the same nights as the
/// trend card: real nights, one per evening.
Map<String, Object?> widgetNight(List<Night> nights) {
  final byDay = <DateTime, Night>{};
  for (final n in nights) {
    final s = n.started;
    if (s == null || n.inProgress || n.stats['score'] is! int) continue;
    final minutes = (n.stats['recorded_minutes'] ?? 0) as int;
    if (minutes < autoLogMinMinutes) continue;
    final day = nightDay(s);
    final has = byDay[day];
    if (has == null ||
        minutes > ((has.stats['recorded_minutes'] ?? 0) as int)) {
      byDay[day] = n;
    }
  }
  if (byDay.isEmpty) return {};
  final days = byDay.keys.toList()..sort();
  final trend = Trend([
    for (final d in days)
      NightPoint(d, byDay[d]!.stats['score'] as int, const []),
  ]);
  final latest = trend.points.last;
  final change = trend.change;
  final pct = change == null ? 0 : (change * 100).round();
  String two(int n) => n.toString().padLeft(2, '0');
  return {
    'score': latest.score,
    'band': scoreBand(latest.score),
    'night':
        '${latest.day.year}-${two(latest.day.month)}-${two(latest.day.day)}',
    if (pct >= 1) 'drop': pct,
  };
}

/// Checks what the program handed over and keeps only the fields the
/// widgets use. Null when it is not usable.
Map<String, Object?>? widgetProgram(String? text) {
  if (text == null || text.isEmpty) return null;
  try {
    final m = jsonDecode(text);
    if (m is! Map) return null;
    final day = m['day'];
    if (day is! String || !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(day)) {
      return null;
    }
    int whole(Object? v) => v is num ? v.round() : 0;
    String title(Object? v) => v is String && v.length <= 60 ? v : '';
    bool validMinutes(Object? v) => v is int && v > 0 && v <= 240;
    final next = title(m['next']);
    final first = title(m['firstSession']);
    final tomorrow = m['tomorrow'];
    final rankText = m['rank'];
    final rank = rankText is String && RegExp(r'^[A-Za-z]{3,10} [1-5]$').hasMatch(rankText) ? rankText : '';
    final tier = m['tier'];
    final date = DateTime.tryParse('${day}T00:00:00Z');
    if (date == null || date.toIso8601String().split('T').first != day) {
      return null;
    }
    final expected = date.add(const Duration(days: 1)).toIso8601String();

    return {
      'day': day,
      'week': whole(m['week']),
      'started': m['started'] == true,
      'done': whole(m['done']).clamp(0, 4),
      'of': 4,
      'next': next,
      if (next.isNotEmpty && validMinutes(m['minutes'])) 'minutes': m['minutes'],
      if (tomorrow is String &&
          tomorrow == expected.split('T').first &&
          first.isNotEmpty) ...{
        'tomorrow': tomorrow,
        'firstSession': first,
        if (validMinutes(m['firstMinutes'])) 'firstMinutes': m['firstMinutes'],
      },
      'streak': whole(m['streak']).clamp(0, 366),
      if (rank.isNotEmpty && tier is int && tier >= 0 && tier <= 5) ...{
        'rank': rank,
        'tier': tier,
      },
    };
  } catch (_) {
    return null;
  }
}

/// The link to the widgets. Only the iPhone has them.
class WidgetLink {
  static const _channel = MethodChannel('breathestrong/widget');

  /// Called with 'record', 'session', 'next' or 'open' when a widget is tapped.
  void Function(String action)? onTap;

  bool _listening = false;

  /// Starts listening for taps, and hands over one that opened the app.
  Future<void> start() async {
    if (!Platform.isIOS) return;
    if (!_listening) {
      _listening = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'tapped') await _takePending();
      });
    }
    await _takePending();
  }

  Future<void> _takePending() async {
    try {
      final action = await _channel.invokeMethod<String>('pending');
      if (action != null) onTap?.call(action);
    } catch (_) {}
  }

  // Separate from the asynchronous night snapshot so an older refresh
  // cannot overwrite a start or stop. Never send audio to the widget.
  Future<void> recorderChanged(DateTime? started) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('save', {
        'recorderSince': started == null
            ? ''
            : (started.millisecondsSinceEpoch ~/ 1000).toString(),
      });
    } catch (_) {}
  }

  /// Saves the latest night and, when the program is loaded, today's
  /// sessions, and asks the widgets to redraw. Safe to call often.
  Future<void> update() async {
    if (!Platform.isIOS) return;
    try {
      final night = widgetNight(await NightStore.list());
      final program = widgetProgram(await bridge.widgetState());
      await _channel.invokeMethod<bool>('save', {
        'night': jsonEncode(night),
        if (program != null) 'program': jsonEncode(program),
      });
    } catch (_) {}
  }
}

final widgetLink = WidgetLink();
