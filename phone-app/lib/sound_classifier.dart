import 'package:flutter/services.dart';

import 'analysis/sound_labels.dart';

/// The phone's own sound classifier, run on saved clips after the night.
/// On iPhone this is Apple's built-in, on-device classifier (Sound
/// Analysis); nothing leaves the phone. Where there is none (Android for
/// now), [suggest] returns null and clips are labelled by hand only.
class SoundClassifier {
  static const channel = MethodChannel('breathestrong/sound_labels');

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
