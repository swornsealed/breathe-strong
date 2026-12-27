import 'dart:convert';
import 'dart:io';

import 'package:health/health.dart';

import '../shell.dart';
import 'health_summary.dart';

// Reads the night and the day from Apple Health (iPhone) or Health Connect
// (Android) and hands short summaries to the program, which only draws them.
// Only the kinds the user picked in the program are asked for or read. Read
// only: nothing is written to the health store. The raw readings stay on the phone; only the
// summaries in health_summary.dart go to the program.

final _health = Health();
bool _configured = false;

/// The name people see for the phone's health store.
String get healthStoreName =>
    Platform.isIOS ? 'Apple Health' : 'Health Connect';

/// What the user can pick to see, as the program names each choice, and the
/// health store's types behind it. Only picked choices are asked for or read.
/// Types a platform does not have are left out, because asking for one throws.
/// Breathing disturbances are never read.
Map<String, Map<HealthDataType, HealthKind>> get _choices => {
      'sleep': {
        HealthDataType.SLEEP_ASLEEP: HealthKind.asleep,
        HealthDataType.SLEEP_LIGHT: HealthKind.light,
        HealthDataType.SLEEP_DEEP: HealthKind.deep,
        HealthDataType.SLEEP_REM: HealthKind.rem,
        HealthDataType.SLEEP_AWAKE: HealthKind.awake,
        if (Platform.isIOS) HealthDataType.SLEEP_IN_BED: HealthKind.inBed,
        if (Platform.isAndroid)
          HealthDataType.SLEEP_AWAKE_IN_BED: HealthKind.awake,
      },
      'heart': {
        HealthDataType.HEART_RATE: HealthKind.heartRate,
        HealthDataType.RESTING_HEART_RATE: HealthKind.restingHeartRate,
      },
      'breath': {HealthDataType.RESPIRATORY_RATE: HealthKind.breathing},
      'oxygen': {HealthDataType.BLOOD_OXYGEN: HealthKind.oxygen},
      'workouts': {
        HealthDataType.ACTIVE_ENERGY_BURNED: HealthKind.activeEnergy,
        if (Platform.isIOS)
          HealthDataType.EXERCISE_TIME: HealthKind.exerciseMinutes,
        HealthDataType.WORKOUT: HealthKind.workout,
      },
    };

/// The choices that can be picked, steps included.
const allHealthPicks = {'sleep', 'steps', 'heart', 'breath', 'oxygen', 'workouts'};

/// The types read for [picks], and what each is summarised as.
Map<HealthDataType, HealthKind> _typesFor(Set<String> picks) => {
      for (final e in _choices.entries)
        if (picks.contains(e.key)) ...e.value,
    };

/// Everything asked of the health store for [picks].
List<HealthDataType> _askFor(Set<String> picks) => [
      ..._typesFor(picks).keys,
      if (picks.contains('steps')) HealthDataType.STEPS,
    ];

Future<void> _configure() async {
  if (_configured) return;
  await _health.configure();
  _configured = true;
}

bool _asked = false;

/// Once each time the app runs, on iPhone: ask Apple Health again for what the
/// program reads. Apple shows nothing if he has already answered. After the
/// app is reinstalled or moved to a new phone the program still says health
/// is on, but Apple has forgotten the answer and every read comes back empty
/// with no error (seen Dec 2026: no steps for three days the Health app had).
Future<void> _askOnce(Set<String> picks) async {
  if (_asked || !Platform.isIOS) return;
  _asked = true;
  final types = _askFor(picks);
  if (types.isEmpty) return;
  try {
    await _health.requestAuthorization(
      types,
      permissions: [for (final _ in types) HealthDataAccess.READ],
    );
  } catch (_) {}
}

/// Shows the health store's permission sheet. Returns what to tell the
/// program: 'ok', 'install' (Health Connect is missing or out of date, and
/// its Play Store page was opened), or 'error'. On iPhone a refusal can't be
/// seen: Apple Health simply returns no readings.
Future<String> connectHealth() async {
  try {
    await _configure();
    if (Platform.isAndroid) {
      final status = await _health.getHealthConnectSdkStatus();
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        await _health.installHealthConnect();
        return 'install';
      }
    }
    final types = _askFor(await bridge.healthPicks());
    if (types.isEmpty) return 'off';
    await _health.requestAuthorization(
      types,
      permissions: [for (final _ in types) HealthDataAccess.READ],
    );
    // Health Connect only shares the last 30 days unless history is allowed.
    if (Platform.isAndroid &&
        await _health.isHealthDataHistoryAvailable() &&
        !await _health.isHealthDataHistoryAuthorized()) {
      await _health.requestHealthDataHistoryAuthorization();
    }
    return 'ok';
  } catch (_) {
    return 'error';
  }
}

/// How far back each sync reads. The program keeps what it was sent before.
const syncDays = 30;

DateTime? _lastSync;
Future<String>? _running;

/// A forced read that follows a good one this closely is answered from it.
/// When the app opens, the phone and the program each ask for an update
/// within a couple of seconds of one another: this makes that one read.
const _justDone = Duration(seconds: 60);

/// Reads the last [syncDays] days and hands the summaries to the program, if
/// it has health data switched on. Safe to call often: it waits 15 minutes
/// between reads unless [force] is set, and two calls at once share one read.
Future<String> syncHealth({bool force = false}) {
  if (!bridge.pageReady) return Future.value('none');
  final running = _running;
  if (running != null) return running;
  final last = _lastSync;
  if (last != null) {
    final since = DateTime.now().difference(last);
    if (force && since < _justDone) return Future.value('ok');
    if (!force && since < const Duration(minutes: 15)) {
      return Future.value('none');
    }
  }
  return _running = _read().whenComplete(() => _running = null);
}

Future<String> _read() async {
  try {
    if (!await bridge.healthWanted()) return 'off';
    final picks = await bridge.healthPicks();
    if (picks.isEmpty) return 'off';
    await _configure();
    await _askOnce(picks);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // From noon the day before the first day, so its night is complete.
    final start = today.subtract(const Duration(days: syncDays, hours: 12));
    final samples = <HealthSample>[];
    for (final e in _typesFor(picks).entries) {
      try {
        final points = await _health.getHealthDataFromTypes(
          types: [e.key],
          startTime: start,
          endTime: now,
        );
        for (final p in _health.removeDuplicates(points)) {
          final s = _sample(p, e.value);
          if (s != null) samples.add(s);
        }
      } catch (_) {
        // Not on this phone's system version, or not allowed: skip it.
      }
    }
    final steps = <String, int>{};
    // What the health store answered for the last few days, shown in the
    // program when a day has no steps so the cause can be seen.
    final said = <String>[];
    for (var i = 0; picks.contains('steps') && i <= syncDays; i++) {
      final day = today.subtract(Duration(days: i));
      final end = i == 0 ? now : day.add(const Duration(days: 1));
      try {
        final n = await _health.getTotalStepsInInterval(day, end);
        if (n > 0) steps[_dateKey(day)] = n;
        if (i < 4) said.add('${_dateKey(day).substring(5)} total $n');
      } catch (e) {
        if (i < 4) said.add('${_dateKey(day).substring(5)} total failed ${_short(e)}');
      }
      // The day's total came back empty (seen Dec 2026 on days the Health app
      // had steps for): count the step records themselves, from whichever one
      // source has the most, so a watch and a phone are not added together.
      if (i < 7 && !steps.containsKey(_dateKey(day))) {
        try {
          final points = await _health.getHealthDataFromTypes(
            types: [HealthDataType.STEPS],
            startTime: day,
            endTime: end,
          );
          final bySource = <String, double>{};
          for (final p in _health.removeDuplicates(points)) {
            final v = p.value;
            if (v is! NumericHealthValue) continue;
            final src = p.sourceName.isNotEmpty ? p.sourceName : p.sourceId;
            bySource[src] = (bySource[src] ?? 0) + v.numericValue.toDouble();
          }
          final best = bySource.values.fold<double>(0, (m, x) => x > m ? x : m);
          if (best > 0) steps[_dateKey(day)] = best.round();
          if (i < 4) said.add('records ${points.length}, ${best.round()}');
        } catch (e) {
          if (i < 4) said.add('records failed ${_short(e)}');
        }
      }
    }
    final payload = {
      'v': 1,
      'src': healthStoreName,
      'nights': nightSummaries(samples),
      'days': daySummaries(samples, steps),
      'stepNote': said.join(' · '),
    };
    final result = await bridge.sendHealth(jsonEncode(payload));
    if (result == 'ok') _lastSync = DateTime.now();
    return result;
  } catch (_) {
    return 'error';
  }
}

String _short(Object e) {
  final t = '$e'.replaceAll(RegExp(r'\s+'), ' ');
  return t.length > 60 ? t.substring(0, 60) : t;
}

String _dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

HealthSample? _sample(HealthDataPoint p, HealthKind kind) {
  final v = p.value;
  double value;
  String? label;
  if (v is NumericHealthValue) {
    value = v.numericValue.toDouble();
  } else if (v is WorkoutHealthValue) {
    value = 0;
    label = v.workoutActivityType.name;
  } else {
    value = 0;
  }
  if (!value.isFinite) return null;
  return HealthSample(
    kind,
    p.dateFrom,
    p.dateTo,
    value,
    source: p.sourceName.isNotEmpty ? p.sourceName : p.sourceId,
    label: label,
  );
}
