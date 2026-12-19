import 'package:breathe_strong_recorder/analysis/night_analyzer.dart';
import 'package:breathe_strong_recorder/night_activity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 19, 22, 2);

  ({String phase, DateTime? until}) at({
    bool mic = false,
    bool calibrated = true,
    AnalyzerPhase phase = AnalyzerPhase.recording,
    int chime = 0,
    int recording = 0,
  }) => nightCardPhase(
    micInterrupted: mic,
    calibrated: calibrated,
    phase: phase,
    secondsUntilChime: chime,
    secondsUntilRecording: recording,
    now: now,
  );

  test('measuring the room counts down to the buzz', () {
    final c = at(calibrated: false, phase: AnalyzerPhase.settling, chime: 18);
    expect(c.phase, 'settling');
    expect(c.until, now.add(const Duration(seconds: 18)));
  });

  test('the quiet start counts down to recording', () {
    final c = at(phase: AnalyzerPhase.waiting, recording: 540);
    expect(c.phase, 'waiting');
    expect(c.until, now.add(const Duration(minutes: 9)));
  });

  test('the night itself has no countdown', () {
    final c = at();
    expect(c.phase, 'recording');
    expect(c.until, isNull);
  });

  test('a busy microphone shows as paused at any stage', () {
    expect(at(mic: true).phase, 'paused');
    expect(at(mic: true, calibrated: false).phase, 'paused');
    expect(at(mic: true, phase: AnalyzerPhase.waiting).until, isNull);
  });
}
