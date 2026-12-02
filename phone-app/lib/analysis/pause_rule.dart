/// The one rule for "snoring stopped, then came back with a loud sound",
/// used live (to save a recording of the moment) and when a night is read
/// back (to list the moments). It describes a sound pattern. It does not
/// measure breathing.
class PauseRule {
  /// A second is quiet when its loudest moment is under this, in dB above
  /// the room: the same line a sound must cross to be a snore.
  static const quietBelowDb = 8.0;

  /// The silence must last at least this long, and no longer than [maxQuiet].
  static const minQuiet = 10;
  static const maxQuiet = 90;

  /// It must also outlast this many of the sleeper's own breaths, so slow,
  /// regular snoring is not mistaken for a silence.
  static const breaths = 2.5;

  /// Steady snoring beforehand: this many snores in the last [lookBack] s.
  static const lookBack = 60;
  static const minSnores = 4;

  /// The sound that ends the silence must be this much louder than the
  /// usual snore before it.
  static const louderByDb = 6.0;

  /// Soft sounds in the silence mean breathing went on, only without the
  /// snore. A second counts as a soft sound at this many dB above the room;
  /// two or more of them and the moment is not counted. The first
  /// [settleSecs] are left out: a snore's tail can run into them.
  static const softSoundDb = 3.0;
  static const softSoundsAllowed = 1;
  static const settleSecs = 2;

  /// True when breathing or movement could be heard during the silence.
  /// [quietPeaks] is the loudest moment of each second of it, in order.
  static bool soundsHeard(List<double> quietPeaks) {
    var n = 0;
    for (var i = settleSecs; i < quietPeaks.length; i++) {
      if (quietPeaks[i] >= softSoundDb) n++;
    }
    return n > softSoundsAllowed;
  }

  /// [quiet] seconds of silence, whose per-second peaks are [quietPeaks]; [snoreSecs] and [snorePeaks] are the snores
  /// in the [lookBack] seconds before it, oldest first; [restartDb] is the
  /// loudest of the two seconds that end it. Returns the usual loudness of
  /// the snores before the silence when the moment counts, otherwise null.
  static double? usualIfCounted({
    required int quiet,
    required List<int> snoreSecs,
    required List<double> snorePeaks,
    required double restartDb,
    required List<double> quietPeaks,
  }) {
    if (quiet < minQuiet || quiet > maxQuiet) return null;
    if (soundsHeard(quietPeaks)) return null;
    if (snoreSecs.length < minSnores) return null;
    final gaps = [
      for (var i = 1; i < snoreSecs.length; i++) snoreSecs[i] - snoreSecs[i - 1]
    ]..sort();
    final breath = gaps.isEmpty ? 4 : gaps[gaps.length ~/ 2];
    if (quiet < breaths * breath) return null;
    final peaks = [...snorePeaks]..sort();
    final usual = peaks[peaks.length ~/ 2];
    return restartDb >= usual + louderByDb ? usual : null;
  }
}
