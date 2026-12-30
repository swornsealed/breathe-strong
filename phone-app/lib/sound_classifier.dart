import 'dart:io';
import 'package:flutter/services.dart';

import 'analysis/sound_labels.dart';

/// The phone's own sound classifier, run on saved clips after the night.
/// On iPhone this is Apple's built-in, on-device classifier (Sound
/// Analysis); nothing leaves the phone. Where there is none (Android for
/// now), [suggest] returns null and clips are labelled by hand only.
class SoundClassifier {
  static const channel = MethodChannel('breathestrong/sound_labels');

  /// Hands the iPhone's sound back to the program's pages. Recording a night
  /// and playing a clip both leave the phone's audio set up as for a call;
  /// left like that, the session tones went silent until the app was closed
  /// and reopened (owner, Dec 2026). Called when a night ends and when the
  /// night's screen closes. Never while a night is being recorded.
  static Future<void> handBack() async {
    if (!Platform.isIOS) return;
    try {
      await channel.invokeMethod<String>('handBack');
    } catch (_) {
      // The tones also recover on the page's side; nothing to do here.
    }
  }

  /// The classifier's raw answer for one clip: sound name -> how sure. Null
  /// when the phone has no classifier or could not read the file.
  static Future<Map<String, double>?> scores(String path) async {
    try {
      final raw = await channel
          .invokeMethod<Map<Object?, Object?>>('classify', {'paths': [path]});
      final m = raw?[path];
      if (m is! Map) return null;
      return {
        for (final s in m.entries)
          if (s.value is num) '${s.key}': (s.value as num).toDouble()
      };
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// A suggestion for each clip the phone could read, by file name. Null
  /// when the phone has no classifier.
  static Future<Map<String, Suggestion?>?> suggest(List<String> paths) async {
    if (paths.isEmpty) return {};
    try {
      final raw = await channel
          .invokeMethod<Map<Object?, Object?>>('classify', {'paths': paths});
      if (raw == null) return null;
      final out = <String, Suggestion?>{};
      for (final e in raw.entries) {
        final scores = <String, double>{};
        final m = e.value;
        if (m is Map) {
          for (final s in m.entries) {
            if (s.value is num) scores['${s.key}'] = (s.value as num).toDouble();
          }
        }
        out['${e.key}'.split('/').last] = suggestFrom(scores);
      }
      return out;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
