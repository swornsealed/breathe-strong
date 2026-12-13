import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'main.dart';
import 'shell.dart';

/// Daily reminders, set on the phone itself. Nothing goes through a server.
///
/// The program keeps the choice (on or off) and the two times. Each time the
/// app opens or is left, the app reads them and hands the iPhone the next
/// week's reminders, replacing whatever was waiting:
///  - the core, at the time he chose, left out today once the core is done;
///  - "record tonight", at his bedtime, left out tonight while a recording
///    is running.
/// After three days without the app being opened the core reminder changes
/// its wording, and after a week the reminders stop until he opens it again.
/// The words never mention snoring: they show on a locked screen.

/// What the program says about reminders (window.bsReminders.state).
class ReminderState {
  const ReminderState({
    required this.on,
    required this.core,
    required this.night,
    required this.day,
    required this.started,
    required this.coreDone,
    required this.coreMin,
  });

  final bool on;

  /// Minutes after midnight for the core reminder and the bedtime one.
  final int core;
  final int night;

  /// The program's own date (yyyy-mm-dd) that [coreDone] is about.
  final String day;

  /// False before the program's start date.
  final bool started;
  final bool coreDone;
  final int coreMin;

  /// Null when the text is not usable, so nothing is changed.
  static ReminderState? parse(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final m = jsonDecode(text);
      if (m is! Map) return null;
      final core = _minutes(m['core']);
      final night = _minutes(m['night']);
      final day = m['day'];
      if (core == null || night == null || day is! String) return null;
      final mins = m['coreMin'];
      return ReminderState(
        on: m['on'] == true,
        core: core,
        night: night,
        day: day,
        started: m['started'] == true,
        coreDone: m['coreDone'] == true,
        coreMin: mins is num ? mins.round().clamp(5, 60).toInt() : 20,
      );
    } catch (_) {
      return null;
    }
  }

  static int? _minutes(Object? v) {
    if (v is! String) return null;
    final m = RegExp(r'^(\d\d):(\d\d)$').firstMatch(v);
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return h * 60 + min;
  }
}

/// One reminder to show at [at]. The id always starts "bs-".
class Reminder {
  const Reminder(this.id, this.title, this.body, this.at);

  final String id;
  final String title;
  final String body;
  final DateTime at;
}

String _ymd(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The reminders for the next [days] days from [now]. Empty when reminders
/// are off or the program has not started.
List<Reminder> planReminders(
  ReminderState s,
  DateTime now, {
  bool recording = false,
  int days = 7,
}) {
  if (!s.on || !s.started) return const [];
  final today = DateTime(now.year, now.month, now.day);
  final doneToday = s.coreDone && s.day == _ymd(today);
  final out = <Reminder>[];
  for (var d = 0; d < days; d++) {
    final core = DateTime(
      today.year,
      today.month,
      today.day + d,
      s.core ~/ 60,
      s.core % 60,
    );
    if (core.isAfter(now) && !(d == 0 && doneToday)) {
      out.add(
        d < 3
            ? Reminder(
                'bs-core-$d',
                'Your ${s.coreMin}-minute core',
                'Breathing session and airway routine.',
                core,
              )
            : Reminder(
                'bs-core-$d',
                'Back to it today?',
                'A few days off is fine. ${s.coreMin} minutes gets you '
                    'going again.',
                core,
              ),
      );
    }
    final night = DateTime(
      today.year,
      today.month,
      today.day + d,
      s.night ~/ 60,
      s.night % 60,
    );
    if (night.isAfter(now) && !(d == 0 && recording)) {
      out.add(
        Reminder(
          'bs-night-$d',
          'Record tonight',
          'Phone by the bed, plugged in.',
          night,
        ),
      );
    }
  }
  return out;
}

/// The link to the iPhone's notifications. Only the iPhone has it.
class ReminderLink {
  static const _channel = MethodChannel('breathestrong/reminders');

  bool get supported => Platform.isIOS;

  /// Asks the iPhone for permission to notify, tells the program the answer
  /// and sets the reminders if it was yes.
  Future<void> ask() async {
    if (!supported) return;
    var granted = false;
    try {
      granted = await _channel.invokeMethod<bool>('ask') ?? false;
    } catch (_) {}
    await bridge.remindersGranted(granted);
    await update();
  }

  /// Reads the program's choice and sets the next week's reminders. Changes
  /// nothing when the program is not loaded. Safe to call often.
  Future<void> update() async {
    if (!supported) return;
    try {
      final state = ReminderState.parse(await bridge.reminderState());
      if (state == null) return;
      final plan = planReminders(
        state,
        DateTime.now(),
        recording: recorder.isRunning,
      );
      await _channel.invokeMethod<bool>('set', {
        'items': [
          for (final r in plan)
            {
              'id': r.id,
              'title': r.title,
              'body': r.body,
              'at': r.at.millisecondsSinceEpoch,
            },
        ],
      });
    } catch (_) {}
  }
}

final reminderLink = ReminderLink();
