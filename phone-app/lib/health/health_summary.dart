import '../shell.dart' show nightDateOf;

/// What a reading from Apple Health or Health Connect is about.
enum HealthKind {
  asleep,
  light,
  deep,
  rem,
  awake,
  inBed,
  oxygen,
  breathing,
  heartRate,
  restingHeartRate,
  hrv,
  breathingDisturbances,
  activeEnergy,
  exerciseMinutes,
  workout,
  weight,
}

const _sleepKinds = {
  HealthKind.asleep,
  HealthKind.light,
  HealthKind.deep,
  HealthKind.rem,
  HealthKind.awake,
  HealthKind.inBed,
};

const _asleepKinds = {
  HealthKind.asleep,
  HealthKind.light,
  HealthKind.deep,
  HealthKind.rem,
};

/// One reading, reduced to what the summaries need. Kept apart from the
/// health plugin's own class so the summaries can be tested without a phone.
class HealthSample {
  const HealthSample(
    this.kind,
    this.from,
    this.to,
    this.value, {
    this.source = '',
    this.label,
  });

  final HealthKind kind;
  final DateTime from;
  final DateTime to;

  /// The number in its usual unit: percent for oxygen, breaths or beats a
  /// minute, milliseconds for heart rate variability, events an hour for
  /// breathing disturbances, kcal, minutes, kg. Unused for sleep stages,
  /// which are measured by their time span.
  final double value;

  /// The app or device that wrote it.
  final String source;

  /// A workout's activity, for example RUNNING.
  final String? label;
}

/// A night with less sleep than this is a nap or a watch taken off early, and
/// is not summarised (the recorder uses the same two hours for a real night).
const minAsleepMinutes = 120;

String _day(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

String _clock(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

double _r1(double v) => (v * 10).round() / 10;

double? _mean(Iterable<double> v) =>
    v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

/// Minutes covered by [spans], with overlaps counted once.
int unionMinutes(Iterable<(DateTime, DateTime)> spans) {
  final s = spans.where((x) => x.$2.isAfter(x.$1)).toList()
    ..sort((a, b) => a.$1.compareTo(b.$1));
  var total = Duration.zero;
  DateTime? start, end;
  for (final (a, b) in s) {
    if (end == null || a.isAfter(end)) {
      if (start != null) total += end!.difference(start);
      start = a;
      end = b;
    } else if (b.isAfter(end)) {
      end = b;
    }
  }
  if (start != null) total += end!.difference(start);
  return total.inMinutes;
}

/// Oxygen comes as a fraction (0 to 1) from Apple Health and as a percent
/// from Health Connect. Always returns a percent.
double oxygenPercent(double v) => v <= 1.0 ? v * 100 : v;

/// Sleep readings that start in the afternoon are naps, not the night.
bool _isNap(DateTime from) => from.hour >= 12 && from.hour < 18;

/// Minutes each letter of a night's timeline covers.
const hypSlotMinutes = 5;

/// A timeline is cut off after this long, so a watch left recording all day
/// doesn't send a huge one.
const hypMaxSlots = 16 * 60 ~/ hypSlotMinutes;

const _hypCode = {
  HealthKind.deep: 'D',
  HealthKind.rem: 'R',
  HealthKind.light: 'L',
  HealthKind.asleep: 'S',
  HealthKind.awake: 'A',
};

/// Minutes each number of a night's heart rate line covers.
const hrSlotMinutes = 10;

/// Heart rate through the night for the program to draw: one whole number per
/// [hrSlotMinutes] from [from] (the mean of the readings in that slot), '-'
/// where nothing was read. Returns the clock time of the first slot and the
/// numbers joined by commas, or null when fewer than three slots have one.
(String, String)? heartTimeline(
  List<HealthSample> beats,
  DateTime from,
  DateTime to,
) {
  final start =
      DateTime(from.year, from.month, from.day, from.hour, from.minute);
  var n = (to.difference(start).inMinutes / hrSlotMinutes).ceil();
  if (n > 96) n = 96;
  if (n <= 0) return null;
  final sum = List<double>.filled(n, 0);
  final count = List<int>.filled(n, 0);
  for (final s in beats) {
    final i = s.from.difference(start).inMinutes ~/ hrSlotMinutes;
    if (i < 0 || i >= n) continue;
    sum[i] += s.value;
    count[i]++;
  }
  if (count.where((c) => c > 0).length < 3) return null;
  final parts = <String>[
    for (var i = 0; i < n; i++)
      count[i] > 0 ? '${(sum[i] / count[i]).round()}' : '-',
  ];
  return (_clock(start), parts.join(','));
}

/// The night as one letter per [hypSlotMinutes], from the first sleep
/// reading: D deep, R REM, L core or light, S asleep with no stage, A awake,
/// '-' nothing recorded. Each slot takes the stage that covers most of it.
/// Returns the clock time of the first slot and the letters, or null when
/// there is nothing to draw.
(String, String)? hypnogram(List<HealthSample> sleep) {
  final staged = sleep.where((s) => _hypCode.containsKey(s.kind)).toList();
  if (staged.isEmpty) return null;
  var from = staged.map((s) => s.from).reduce((a, b) => a.isBefore(b) ? a : b);
  from = DateTime(from.year, from.month, from.day, from.hour, from.minute);
  final to = staged.map((s) => s.to).reduce((a, b) => a.isAfter(b) ? a : b);
  final n = (to.difference(from).inMinutes / hypSlotMinutes)
      .ceil()
      .clamp(0, hypMaxSlots);
  if (n == 0) return null;
  final cover = List.generate(n, (_) => <String, int>{});
  for (final s in staged) {
    final code = _hypCode[s.kind]!;
    final a = s.from.difference(from).inSeconds;
    final b = s.to.difference(from).inSeconds;
    final first = (a ~/ (hypSlotMinutes * 60)).clamp(0, n);
    final last = ((b - 1) ~/ (hypSlotMinutes * 60)).clamp(-1, n - 1);
    for (var i = first; i <= last; i++) {
      final lo = i * hypSlotMinutes * 60, hi = lo + hypSlotMinutes * 60;
      final o = (b < hi ? b : hi) - (a > lo ? a : lo);
      if (o > 0) cover[i][code] = (cover[i][code] ?? 0) + o;
    }
  }
  final out = StringBuffer();
  for (final c in cover) {
    if (c.isEmpty) {
      out.write('-');
      continue;
    }
    // A stage beats plain "asleep" written over the same minutes by the same
    // source; otherwise the most covered letter wins.
    final best = c.entries.reduce((x, y) {
      final xs = x.key == 'S' ? x.value ~/ 2 : x.value;
      final ys = y.key == 'S' ? y.value ~/ 2 : y.value;
      return ys > xs ? y : x;
    });
    out.write(best.key);
  }
  return (_clock(from), out.toString());
}

/// One summary per night, keyed by the evening it began (as the program's log
/// names nights). When several apps recorded the same night (a watch and the
/// phone, say), the one with the most sleep is used for the sleep figures, so
/// nothing is counted twice. Overnight readings (oxygen, breathing, heart) are
/// taken from any source between falling asleep and waking. The summaries are
/// only what the program draws: nothing here judges a reading, and breathing
/// disturbances are not read or passed on at all.
Map<String, Map<String, Object>> nightSummaries(List<HealthSample> samples) {
  final bySource = <String, Map<String, List<HealthSample>>>{};
  for (final s in samples) {
    if (!_sleepKinds.contains(s.kind) || _isNap(s.from)) continue;
    bySource
        .putIfAbsent(nightDateOf(s.from), () => {})
        .putIfAbsent(s.source, () => [])
        .add(s);
  }
  final out = <String, Map<String, Object>>{};
  for (final entry in bySource.entries) {
    String? best;
    var bestAsleep = 0;
    for (final src in entry.value.entries) {
      final m = unionMinutes(src.value
          .where((s) => _asleepKinds.contains(s.kind))
          .map((s) => (s.from, s.to)));
      if (m > bestAsleep) {
        bestAsleep = m;
        best = src.key;
      }
    }
    if (best == null || bestAsleep < minAsleepMinutes) continue;
    final sleep = entry.value[best]!;
    final asleep = sleep.where((s) => _asleepKinds.contains(s.kind)).toList();
    final start = asleep.map((s) => s.from).reduce((a, b) => a.isBefore(b) ? a : b);
    final end = asleep.map((s) => s.to).reduce((a, b) => a.isAfter(b) ? a : b);
    final bedStart = sleep.map((s) => s.from).reduce((a, b) => a.isBefore(b) ? a : b);
    final bedEnd = sleep.map((s) => s.to).reduce((a, b) => a.isAfter(b) ? a : b);
    int? stage(HealthKind k) {
      final m = unionMinutes(
          sleep.where((s) => s.kind == k).map((s) => (s.from, s.to)));
      return m > 0 ? m : null;
    }

    final awake = unionMinutes(sleep
        .where((s) => s.kind == HealthKind.awake)
        .map((s) => (s.from.isBefore(start) ? start : s.from,
            s.to.isAfter(end) ? end : s.to)));
    bool during(HealthSample s) => !s.from.isBefore(start) && !s.from.isAfter(end);
    List<double> values(HealthKind k) => [
          for (final s in samples)
            if (s.kind == k && during(s)) s.value,
        ];

    final ox = values(HealthKind.oxygen).map(oxygenPercent).toList();
    final br = _mean(values(HealthKind.breathing));
    final hr = _mean(values(HealthKind.heartRate));
    final morning = _day(end);
    final rhr = samples
        .where((s) =>
            s.kind == HealthKind.restingHeartRate && _day(s.from) == morning)
        .map((s) => s.value)
        .lastOrNull;
    final hrLine = heartTimeline(
      [
        for (final s in samples)
          if (s.kind == HealthKind.heartRate && during(s)) s,
      ],
      start,
      end,
    );
    final deep = stage(HealthKind.deep);
    final rem = stage(HealthKind.rem);
    final light = stage(HealthKind.light);
    final oxAvg = _mean(ox);
    final hyp = hypnogram(sleep);
    out[entry.key] = {
      'src': best,
      'asleep': bestAsleep,
      'bed': bedEnd.difference(bedStart).inMinutes,
      'start': _clock(start),
      'end': _clock(end),
      'awake': awake,
      'deep': ?deep,
      'rem': ?rem,
      'light': ?light,
      if (oxAvg != null) 'oxAvg': _r1(oxAvg),
      if (ox.isNotEmpty) 'oxMin': ox.reduce((a, b) => a < b ? a : b).round(),
      if (ox.isNotEmpty) 'oxMax': ox.reduce((a, b) => a > b ? a : b).round(),
      if (ox.isNotEmpty) 'oxN': ox.length,
      if (br != null) 'br': _r1(br),
      if (hr != null) 'hrSleep': hr.round(),
      if (rhr != null) 'rhr': rhr.round(),
      if (hrLine != null) 'hrAt': hrLine.$1,
      if (hrLine != null) 'hrs': hrLine.$2,
      if (hyp != null) 'hypAt': hyp.$1,
      if (hyp != null) 'hyp': hyp.$2,
    };
  }
  return out;
}

/// The source that wrote the most of [kind] on one day, and its total. A
/// watch and a phone can both write active energy; adding them would count
/// the same movement twice.
double? _topSource(Iterable<HealthSample> day, HealthKind kind) {
  final total = <String, double>{};
  for (final s in day.where((s) => s.kind == kind)) {
    total[s.source] = (total[s.source] ?? 0) + s.value;
  }
  return total.values.fold<double?>(
      null, (best, v) => best == null || v > best ? v : best);
}

/// One summary per calendar day: [steps] (already totalled per day by the
/// health store, which removes duplicates between watch and phone), active
/// energy, exercise minutes, workouts, weight and resting heart rate.
Map<String, Map<String, Object>> daySummaries(
  List<HealthSample> samples,
  Map<String, int> steps,
) {
  final byDay = <String, List<HealthSample>>{};
  for (final s in samples) {
    if (_sleepKinds.contains(s.kind)) continue;
    byDay.putIfAbsent(_day(s.from), () => []).add(s);
  }
  final days = {...byDay.keys, ...steps.keys};
  final out = <String, Map<String, Object>>{};
  for (final d in days) {
    final list = byDay[d] ?? const <HealthSample>[];
    final kcal = _topSource(list, HealthKind.activeEnergy);
    final ex = _topSource(list, HealthKind.exerciseMinutes);
    final workouts = <HealthSample>[];
    final sorted = list.where((s) => s.kind == HealthKind.workout).toList()
      ..sort((a, b) => b.to.difference(b.from).compareTo(a.to.difference(a.from)));
    for (final w in sorted) {
      // The same workout written by two apps: keep the longer copy.
      final dup = workouts.any((k) {
        final a = w.from.isAfter(k.from) ? w.from : k.from;
        final b = w.to.isBefore(k.to) ? w.to : k.to;
        final overlap = b.difference(a);
        return overlap > w.to.difference(w.from) * 0.5;
      });
      if (!dup) workouts.add(w);
    }
    workouts.sort((a, b) => a.from.compareTo(b.from));
    final kg = list
        .where((s) => s.kind == HealthKind.weight)
        .map((s) => s.value)
        .lastOrNull;
    final rhr = list
        .where((s) => s.kind == HealthKind.restingHeartRate)
        .map((s) => s.value)
        .lastOrNull;
    final st = steps[d];
    final m = <String, Object>{
      if (st != null && st > 0) 'steps': st,
      if (kcal != null) 'kcal': kcal.round(),
      if (ex != null) 'exMin': ex.round(),
      if (workouts.isNotEmpty)
        'workouts': [
          for (final w in workouts)
            {
              'type': w.label ?? 'OTHER',
              'min': w.to.difference(w.from).inMinutes,
              'at': _clock(w.from),
            },
        ],
      if (kg != null) 'kg': _r1(kg),
      if (rhr != null) 'rhr': rhr.round(),
    };
    if (m.isNotEmpty) out[d] = m;
  }
  return out;
}
