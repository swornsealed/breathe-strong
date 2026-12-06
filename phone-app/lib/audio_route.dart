import 'dart:io';

import 'package:flutter/services.dart';

/// Recording leaves the iPhone in record mode, where sound comes quietly out
/// of the earpiece at the top, or not at all until the recorder lets go.
/// Before a clip plays, the phone's own code (AppDelegate.swift) puts it back
/// into ordinary playback: through the loudspeaker at media volume, playing
/// with the silent switch on. Setting this through the audio player's own
/// switch still left the sound in the earpiece.
class AudioRoute {
  static const channel = MethodChannel('breathestrong/audio_route');

  /// Not while a night is being recorded: playback mode would turn the
  /// microphone off. Never throws; if the phone refuses, the clip plays anyway.
  static Future<void> speaker() async {
    if (!Platform.isIOS) return;
    try {
      await channel.invokeMethod<String>('speaker');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}
