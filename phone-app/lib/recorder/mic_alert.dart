import 'dart:io';

import 'package:flutter/services.dart';

/// Tells him when the night has lost the microphone (a call, an alarm,
/// another app) and has not got it back: one notification with a buzz, shown
/// by the phone itself so it still arrives if the app has been put to sleep.
/// It never says what was heard. iPhone only: Android already says so in the
/// recording notification.
class MicAlert {
  static const _channel = MethodChannel('breathestrong/remind');

  /// How long the microphone may be gone before he is told.
  static const after = Duration(seconds: 20);

  static bool _pending = false;

  /// Asks, once, to be allowed to show notifications. Called when a night
  /// starts, while the app is on screen.
  static Future<void> allow() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<String>('allow');
    } catch (_) {}
  }

  /// The microphone has just been lost: tell him in [after] unless it comes
  /// back first.
  static Future<void> lost() async {
    if (!Platform.isIOS || _pending) return;
    _pending = true;
    try {
      await _channel.invokeMethod<String>('micLost', {
        'seconds': after.inSeconds,
        'title': 'Night recording paused',
        'body': 'A call or another app has the microphone. It picks up '
            'again by itself when it can. Tap to check.',
      });
    } catch (_) {}
  }

  /// The microphone is back, or the night is over: nothing to tell.
  static Future<void> back() async {
    if (!Platform.isIOS || !_pending) return;
    _pending = false;
    try {
      await _channel.invokeMethod<String>('micBack');
    } catch (_) {}
  }
}
