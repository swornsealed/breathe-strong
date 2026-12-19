import 'dart:convert';

import 'package:flutter/services.dart';

/// "Remind me" in the program: one reminder for the next session, shown by
/// the phone at the time he picked. Only ever one at a time; asking again
/// replaces it. Nothing leaves the phone.

/// A reminder the program asked for, checked and tidied.
class RemindRequest {
  const RemindRequest(this.seconds, this.title, this.body);

  /// How long from now, in seconds.
  final int seconds;
  final String title;
  final String body;
}

const remindSoonest = Duration(minutes: 1);
const remindLatest = Duration(hours: 24);
const _titleMax = 60;
const _bodyMax = 140;

String _tidy(Object? text, int max) {
  if (text is! String) return '';
  final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= max ? t : '${t.substring(0, max - 1).trimRight()}…';
}

/// Reads the program’s message, `{"at": epoch-ms, "title": "...",
/// "body": "..."}`. Null when it is not usable: not JSON, no title, or a
/// time less than a minute or more than a day ahead.
RemindRequest? parseRemind(String message, {required DateTime now}) {
  Object? data;
  try {
    data = jsonDecode(message);
  } catch (_) {
    return null;
  }
  if (data is! Map) return null;
  final at = data['at'];
  if (at is! num || !at.isFinite) return null;
  final ahead = DateTime.fromMillisecondsSinceEpoch(at.round()).difference(now);
  if (ahead < remindSoonest || ahead > remindLatest) return null;
  final title = _tidy(data['title'], _titleMax);
  if (title.isEmpty) return null;
  return RemindRequest(ahead.inSeconds, title, _tidy(data['body'], _bodyMax));
}

const _channel = MethodChannel('breathestrong/remind');

/// Handles one message from the program and says how it went: 'ok',
/// 'denied' (he said no to notifications) or 'failed'. Null for "cancel",
/// which has nothing to report.
Future<String?> handleRemind(String message, {DateTime? now}) async {
  if (message == 'cancel') {
    try {
      await _channel.invokeMethod<String>('cancel');
    } catch (_) {}
    return null;
  }
  final r = parseRemind(message, now: now ?? DateTime.now());
  if (r == null) return 'failed';
  try {
    final answer = await _channel.invokeMethod<String>('schedule', {
      'seconds': r.seconds,
      'title': r.title,
      'body': r.body,
    });
    return answer == 'ok' || answer == 'denied' ? answer! : 'failed';
  } catch (_) {
    return 'failed';
  }
}
