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

  static double _mean(Iterable<int> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

  /// The running average of up to the last seven nights, one per night.
  late final List<double> average = [
    for (var i = 0; i < points.length; i++)
      _mean(points.sublist(i < 6 ? 0 : i - 6, i + 1).map((p) => p.score))
  ];

  /// Average of the latest nights (up to seven).
  double? get recent => points.isEmpty ? null : average.last;

  /// Average of the seven nights before those, when there are enough of
  /// them to compare (at least three earlier nights).
  double? get before {
    if (points.length < 10) {
      // Fewer than seven recent plus three earlier: compare with the first
      // nights instead, once there are at least six in all.
      if (points.length < 6) return null;
      return _mean(points.take(3).map((p) => p.score));
    }
    final end = points.length - 7;
    return _mean(points.sublist(end < 7 ? 0 : end - 7, end).map((p) => p.score));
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

  NightPoint? get best => points.isEmpty
      ? null
      : points.reduce((a, b) => b.score < a.score ? b : a);

  NightPoint? get worst => points.isEmpty
      ? null
      : points.reduce((a, b) => b.score > a.score ? b : a);

  /// One plain sentence about the direction, or null with too few nights.
  String? get sentence {
    final r = recent, b = before;
    if (r == null || b == null) return null;
    final change = (r - b).round();
    final against = points.length < 10 ? 'your first nights' : 'the week before';
    if (change.abs() < 2) return 'About the same as $against.';
    return change < 0
        ? 'Down ${-change} from $against.'
        : 'Up $change from $against.';
  }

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
