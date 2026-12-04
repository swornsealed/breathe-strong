/// What a recorded clip turned out to be, as the user labels it in the
/// morning, and the phone's own suggestion for it.
library;

import 'dart:math' as math;

enum SoundLabel {
  snoring('snoring', 'Snoring'),
  cough('cough', 'Cough'),

  /// Both at once. Left out of the score like the rest, because the cough
  /// makes the loudness unreliable.
  mixed('snore_cough', 'Snoring and coughing'),
  choking('choking', 'Choking or gasping'),
  noise('noise', 'Other noise (door, movement)');

  const SoundLabel(this.key, this.name);

  /// How the label is saved in feedback.json.
  final String key;
  final String name;

  /// Anything but snoring comes out of the snore score.
  bool get countsAsSnoring => this == snoring;

  /// 'not_snoring' is what the first version of the app saved.
  static SoundLabel? of(Object? saved) => saved == 'not_snoring'
      ? noise
      : values.where((l) => l.key == saved).firstOrNull;
}

/// The phone's guess at a clip, and how sure it is (0 to 1).
class Suggestion {
  const Suggestion(this.label, this.confidence);
  final SoundLabel label;
  final double confidence;

  Map<String, Object?> toJson() => {
        'label': label.key,
        'confidence': double.parse(confidence.toStringAsFixed(2)),
      };

  static Suggestion? fromJson(Object? j) {
    if (j is! Map) return null;
    final label = SoundLabel.of(j['label']);
    final c = j['confidence'];
    return label == null || c is! num ? null : Suggestion(label, c.toDouble());
  }
}

/// A guess is only offered when the phone is at least this sure.
const suggestAtLeast = 0.5;

/// Turns the phone's sound classifier output (sound name -> how sure, 0 to
/// 1, the most it reached anywhere in the clip) into one of our labels.
/// The classifier's names are matched by their words, because they are read
/// from the phone and not fixed here.
Suggestion? suggestFrom(Map<String, double> scores,
    {double atLeast = suggestAtLeast}) {
  double best(bool Function(String id) match) => scores.entries
      .where((e) => match(e.key.toLowerCase()))
      .fold(0.0, (m, e) => math.max(m, e.value));
  bool any(String id, List<String> words) => words.any(id.contains);
  // Sounds a sleeping person makes, and silence, are never "other noise".
  const body = ['silence', 'breath', 'snor', 'cough', 'gasp', 'chok', 'sigh',
    'wheez', 'sniff', 'sneez', 'throat'];
  final by = {
    SoundLabel.snoring: best((id) => id.contains('snor')),
    SoundLabel.cough: best((id) => id.contains('cough')),
    SoundLabel.choking: best((id) => any(id, ['gasp', 'chok'])),
    SoundLabel.noise: best((id) => !any(id, body)),
  };
  final snore = by[SoundLabel.snoring]!, cough = by[SoundLabel.cough]!;
  if (snore >= atLeast && cough >= atLeast) {
    return Suggestion(SoundLabel.mixed, math.min(snore, cough));
  }
  final top = by.entries.reduce((a, b) => b.value > a.value ? b : a);
  return top.value >= atLeast ? Suggestion(top.key, top.value) : null;
}
