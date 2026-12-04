import 'package:breathe_strong_recorder/analysis/sound_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('labels read back, including the first version\'s not_snoring', () {
    expect(SoundLabel.of('cough'), SoundLabel.cough);
    expect(SoundLabel.of('snore_cough'), SoundLabel.mixed);
    expect(SoundLabel.of('not_snoring'), SoundLabel.noise);
    expect(SoundLabel.of('nonsense'), isNull);
    expect(SoundLabel.values.where((l) => l.countsAsSnoring),
        [SoundLabel.snoring]);
  });

  test('the phone\'s sound names become a suggestion', () {
    expect(suggestFrom({'snoring': 0.9, 'breathing': 0.6})!.label,
        SoundLabel.snoring);
    expect(suggestFrom({'cough': 0.8, 'snoring': 0.2})!.label, SoundLabel.cough);
    expect(suggestFrom({'cough': 0.7, 'snoring': 0.6})!.label, SoundLabel.mixed);
    expect(suggestFrom({'gasp': 0.7})!.label, SoundLabel.choking);
    expect(suggestFrom({'door_slam': 0.8, 'breathing': 0.3})!.label,
        SoundLabel.noise);
    // Breathing and silence are never "other noise"; unsure gives nothing.
    expect(suggestFrom({'breathing': 0.9, 'silence': 0.9}), isNull);
    expect(suggestFrom({'snoring': 0.3}), isNull);
  });

  test('suggestions round-trip', () {
    final s = Suggestion.fromJson(const Suggestion(SoundLabel.cough, 0.8312).toJson())!;
    expect(s.label, SoundLabel.cough);
    expect(s.confidence, 0.83);
  });
}
