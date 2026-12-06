/// What several nights say together. Works from the figures each night keeps
/// in its summary, so it never re-reads whole nights.
library;

class NightPoint {
  NightPoint(this.day, this.score, this.hours, {this.pauses = 0});

  /// Times that night that snoring stopped in complete silence and came
  /// back with a much louder sound.
  final int pauses;

  /// The evening the night began.
  final DateTime day;
  final int score;

  /// Snoring by clock hour: {'hour', 'minutes', 'load'}.
  final List<Map<String, dynamic>> hours;
}

class Trend {
  Trend(this.points);

  /// Oldest first, one per evening.
  final List<NightPoint> points;

  /// The middle score of a set of nights, so one bad night does not swing
  /// it. The program works its figures out the same way.
  static double _middle(Iterable<int> v) {
    final s = v.toList()..sort();
    if (s.isEmpty) return 0;
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
  }

  /// The first nights are the baseline; the figure for "now" comes from up
  /// to [window] of the nights after them, once there are [nowMin]. The two
  /// never share a night: a change worked out from the same nights on both
  /// sides is always zero.
  static const baselineNights = 10, window = 14, nowMin = 5;

  List<NightPoint> get _after =>
      points.length > baselineNights ? points.sublist(baselineNights) : const [];

  /// The line on the chart: for each night, the middle score of the nights
  /// up to it (at most [window]).
  late final List<double> average = [
    for (var i = 0; i < points.length; i++)
      _middle(points
          .sublist(i < window - 1 ? 0 : i - window + 1, i + 1)
          .map((p) => p.score))
  ];

  /// The baseline: the middle score of the first nights.
  double? get baseline => points.isEmpty
      ? null
      : _middle(points.take(baselineNights).map((p) => p.score));

  /// The one headline figure: the middle score of the latest nights. Once
  /// there are enough nights after the baseline, only those are used.
  double? get recent {
    if (points.isEmpty) return null;
    final a = _after;
    final use = a.length >= nowMin ? a : points;
    return _middle(use
        .skip(use.length > window ? use.length - window : 0)
        .map((p) => p.score));
  }

  /// How many nights [recent] is worked out from.
  int get recentNights {
    final a = _after.length >= nowMin ? _after.length : points.length;
    return a > window ? window : a;
  }

  /// How far below the baseline the latest nights are, as a fraction, or
  /// null until there are enough nights after the baseline to say.
  double? get change {
    final b = baseline;
    if (b == null || b <= 0 || _after.length < nowMin) return null;
    return (b - recent!) / b;
  }

  /// Nights still to record before [change] can be given.
  int get wait {
    final n = points.length;
    final toBase = n >= baselineNights ? 0 : baselineNights - n;
    final got = _after.length > nowMin ? nowMin : _after.length;
    return toBase + nowMin - got;
  }

  NightPoint? get best => points.isEmpty
      ? null
      : points.reduce((a, b) => b.score < a.score ? b : a);

  NightPoint? get worst => points.isEmpty
      ? null
      : points.reduce((a, b) => b.score > a.score ? b : a);

  /// One plain sentence about the direction. Only a drop is given as a
  /// percentage. A score that is level or higher is given as the two scores
  /// side by side: nothing is hidden, and nobody is handed a rising number
  /// to lose heart over.
  String? get sentence {
    if (points.isEmpty) return null;
    final c = change;
    if (c == null) {
      final n = points.length;
      if (n < baselineNights) {
        return 'Building your baseline: $n of $baselineNights nights.';
      }
      return 'Baseline set. Trend in $wait more night${wait == 1 ? '' : 's'}.';
    }
    final pct = (c * 100).round();
    if (pct >= 1) return 'Down $pct% from your baseline.';
    return 'Now ${recent!.round()} · baseline ${baseline!.round()}.';
  }

  /// How many nights the warning looks back over, and how many of them
  /// must show the stop-and-restart pattern before it is raised.
  static const attentionWindow = 7;
  static const attentionNights = 3;

  /// Of the latest nights (up to [attentionWindow]), how many had the
  /// stop-and-restart pattern at least once.
  int get pauseNights => points
      .skip(points.length > attentionWindow ? points.length - attentionWindow : 0)
      .where((p) => p.pauses > 0)
      .length;

  /// How many nights that count is out of.
  int get pauseWindow =>
      points.length > attentionWindow ? attentionWindow : points.length;

  /// The pattern keeps coming back: worth raising with a doctor. A sound
  /// pattern on several nights, not a measure of breathing.
  bool get attention => pauseNights >= attentionNights;

  /// How much of each clock hour is usually spent snoring, loudness counted:
  /// hour -> 0..1. Only hours recorded on at least two nights. Empty with
  /// fewer than three nights.
  late final Map<int, double> usualHours = () {
    final withHours = points.where((p) => p.hours.isNotEmpty).toList();
    if (withHours.length < 3) return <int, double>{};
    final minutes = <int, int>{}, load = <int, int>{}, nights = <int, int>{};
    for (final p in withHours.length > 14
        ? withHours.sublist(withHours.length - 14)
        : withHours) {
      for (final h in p.hours) {
        final hour = (h['hour'] as num).toInt();
        final m = (h['minutes'] as num).toInt();
        if (m < 10) continue;
        minutes[hour] = (minutes[hour] ?? 0) + m;
        load[hour] = (load[hour] ?? 0) + (h['load'] as num).toInt();
        nights[hour] = (nights[hour] ?? 0) + 1;
      }
    }
    return {
      for (final hour in minutes.keys)
        if (nights[hour]! >= 2) hour: load[hour]! / (3 * minutes[hour]!)
    };
  }();

  /// The usual hours in the order a night runs: evening, then morning.
  List<int> get usualHourOrder => usualHours.keys.toList()
    ..sort((a, b) => ((a + 12) % 24).compareTo((b + 12) % 24));

  /// The clock hour that is usually worst, if any hour stands out.
  int? get usualWorstHour {
    if (usualHours.isEmpty) return null;
    final e = usualHours.entries.reduce((a, b) => b.value > a.value ? b : a);
    return e.value < 0.05 ? null : e.key;
  }
}

/// "3 am", "midnight", "noon".
String hourName(int hour) => hour == 0
    ? 'midnight'
    : hour == 12
        ? 'noon'
        : hour < 12
            ? '$hour am'
            : '${hour - 12} pm';
