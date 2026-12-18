import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Passes what the program wants on the iPhone's Lock Screen, Dynamic Island
/// and Home Screen widgets to iOS (AppDelegate.swift, LiveBridge). The program
/// sends 'live:routine:{...}', 'live:end' and 'widget:{...}' through BSNative;
/// the night recorder calls [recordingStarted] and [recordingStopped].
/// Android has none of these, so nothing is sent there.
class LiveBridge {
  static const _channel = MethodChannel('breathestrong/live');

  static Future<void> _call(String method, [Map<String, Object?>? args]) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod(method, args);
    } catch (_) {
      // An older iPhone without Live Activities, or widgets switched off:
      // the app carries on as before.
    }
  }

  /// A message from the program. Returns true when it was one of ours.
  static bool fromWeb(String m) {
    if (m.startsWith('widget:')) {
      _call('widget', {'json': m.substring(7)});
      return true;
    }
    if (m.startsWith('live:routine:')) {
      try {
        final s = jsonDecode(m.substring(13));
        if (s is Map<String, dynamic>) _call('routine', s);
      } catch (_) {}
      return true;
    }
    if (m == 'live:end') {
      _call('routineEnd');
      return true;
    }
    return false;
  }

  static Future<void> recordingStarted(DateTime start) =>
      _call('recordStart', {'start': start.millisecondsSinceEpoch});

  static Future<void> recordingStopped() => _call('recordEnd');
}
