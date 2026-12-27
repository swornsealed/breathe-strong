import 'package:breathe_strong_recorder/health/health_summary.dart';
import 'package:flutter_test/flutter_test.dart';

HealthSample s(HealthKind k, String from, String to,
        {double value = 0, String source = 'Watch', String? label}) =>
    HealthSample(k, DateTime.parse(from), DateTime.parse(to), value,
        source: source, label: label);

void main() {
  test('overlapping spans are counted once', () {
    final a = DateTime(2026, 12, 1, 23);
    expect(
        unionMinutes([
          (a, a.add(const Duration(minutes: 60))),
          (a.add(const Duration(minutes: 30)), a.add(const Duration(minutes: 90))),
          (a.add(const Duration(minutes: 120)), a.add(const Duration(minutes: 130))),
        ]),
        100);
    expect(unionMinutes(const []), 0);
  });

  test('oxygen is always a percent', () {
    expect(oxygenPercent(0.95), closeTo(95, 1e-9));
    expect(oxygenPercent(96), 96);
  });

  test('a night is summarised under the evening it began', () {
    final n = nightSummaries([
      s(HealthKind.inBed, '2026-12-01T22:50:00', '2026-12-02T06:40:00'),
      s(HealthKind.light, '2026-12-01T23:10:00', '2026-12-02T01:00:00'),
      s(HealthKind.deep, '2026-12-02T01:00:00', '2026-12-02T02:00:00'),
      s(HealthKind.awake, '2026-12-02T02:00:00', '2026-12-02T02:20:00'),
      s(HealthKind.rem, '2026-12-02T02:20:00', '2026-12-02T06:30:00'),
      s(HealthKind.oxygen, '2026-12-02T03:00:00', '2026-12-02T03:00:00',
          value: 0.96),
      s(HealthKind.oxygen, '2026-12-02T04:00:00', '2026-12-02T04:00:00',
          value: 0.88),
      // Daytime reading: not part of the night.
      s(HealthKind.oxygen, '2026-12-02T12:00:00', '2026-12-02T12:00:00',
          value: 0.80),
      s(HealthKind.breathing, '2026-12-02T03:00:00', '2026-12-02T03:00:00',
          value: 14),
      s(HealthKind.breathing, '2026-12-02T05:00:00', '2026-12-02T05:00:00',
          value: 15),
      s(HealthKind.restingHeartRate, '2026-12-02T07:00:00',
          '2026-12-02T07:00:00',
          value: 58),
      // Never passed on, even if some source hands one over.
      s(HealthKind.breathingDisturbances, '2026-12-01T23:10:00',
          '2026-12-02T06:30:00',
          value: 3.4),
      s(HealthKind.heartRate, '2026-12-01T23:12:00', '2026-12-01T23:12:00',
          value: 60),
      s(HealthKind.heartRate, '2026-12-01T23:18:00', '2026-12-01T23:18:00',
          value: 62),
      s(HealthKind.heartRate, '2026-12-01T23:25:00', '2026-12-01T23:25:00',
          value: 58),
      s(HealthKind.heartRate, '2026-12-01T23:45:00', '2026-12-01T23:45:00',
          value: 55),
    ]);
    expect(n.keys.toList(), ['2026-12-01']);
    final night = n['2026-12-01']!;
    expect(night['asleep'], 110 + 60 + 250);
    expect(night['light'], 110);
    expect(night['deep'], 60);
    expect(night['rem'], 250);
    expect(night['awake'], 20);
    expect(night['bed'], 470);
    expect(night['start'], '23:10');
    expect(night['end'], '06:30');
    expect(night['oxAvg'], 92);
    expect(night['oxMin'], 88);
    expect(night['oxMax'], 96);
    expect(night.containsKey('oxLow'), false);
    expect(night['oxN'], 2);
    expect(night['br'], 14.5);
    expect(night['rhr'], 58);
    expect(night.containsKey('bd'), false);
    expect(night.containsKey('hrv'), false);
    expect(night['hrSleep'], 59);
    // One number per ten minutes from falling asleep: 23:10, 23:20, 23:30,
    // 23:40, then nothing read until morning.
    expect(night['hrAt'], '23:10');
    expect((night['hrs'] as String).startsWith('61,58,-,55,-'), true);
    expect((night['hrs'] as String).split(',').length, 44);
    // In bed (22:50) is left off: the timeline starts at the first stage.
    expect(night['hypAt'], '23:10');
    expect(night['hyp'],
        'L' * 22 + 'D' * 12 + 'A' * 4 + 'R' * 50);
  });

  test('a timeline slot takes the stage covering most of it', () {
    final h = hypnogram([
      s(HealthKind.light, '2026-12-01T23:00:00', '2026-12-01T23:07:00'),
      s(HealthKind.deep, '2026-12-01T23:07:00', '2026-12-01T23:10:00'),
      // Nothing from 23:10 to 23:15, then plain "asleep" from the phone
      // under a stage from the watch.
      s(HealthKind.asleep, '2026-12-01T23:15:00', '2026-12-01T23:25:00'),
      s(HealthKind.rem, '2026-12-01T23:20:00', '2026-12-01T23:25:00'),
    ])!;
    expect(h.$1, '23:00');
    expect(h.$2, 'LD-SR');
    expect(hypnogram(const []), isNull);
  });

  test('a timeline stops after 16 hours', () {
    final h = hypnogram([
      s(HealthKind.asleep, '2026-12-01T20:00:00', '2026-12-02T20:00:00'),
    ])!;
    expect(h.$2.length, hypMaxSlots);
  });

  test('when a watch and the phone both record, the fuller one is used', () {
    final n = nightSummaries([
      s(HealthKind.asleep, '2026-12-01T23:00:00', '2026-12-02T03:00:00',
          source: 'iPhone'),
      s(HealthKind.light, '2026-12-01T23:00:00', '2026-12-02T03:00:00'),
      s(HealthKind.deep, '2026-12-02T03:00:00', '2026-12-02T06:00:00'),
    ]);
    expect(n['2026-12-01']!['src'], 'Watch');
    expect(n['2026-12-01']!['asleep'], 420);
  });

  test('naps and short nights are left out', () {
    expect(
        nightSummaries([
          s(HealthKind.asleep, '2026-12-02T14:00:00', '2026-12-02T17:00:00'),
          s(HealthKind.asleep, '2026-12-03T23:00:00', '2026-12-04T00:30:00'),
        ]),
        isEmpty);
  });

  test('days: steps, the larger source for energy, workouts once, weight', () {
    final d = daySummaries([
      s(HealthKind.activeEnergy, '2026-12-02T09:00:00', '2026-12-02T10:00:00',
          value: 300),
      s(HealthKind.activeEnergy, '2026-12-02T09:00:00', '2026-12-02T10:00:00',
          value: 120, source: 'iPhone'),
      s(HealthKind.workout, '2026-12-02T17:00:00', '2026-12-02T17:40:00',
          label: 'WALKING'),
      s(HealthKind.workout, '2026-12-02T17:01:00', '2026-12-02T17:39:00',
          source: 'Strava', label: 'WALKING'),
      s(HealthKind.weight, '2026-12-02T07:00:00', '2026-12-02T07:00:00',
          value: 92.44),
    ], {
      '2026-12-02': 8123,
      '2026-12-03': 0,
    });
    expect(d.keys.toList(), ['2026-12-02']);
    final day = d['2026-12-02']!;
    expect(day['steps'], 8123);
    expect(day['kcal'], 300);
    expect(day['kg'], 92.4);
    expect(day['workouts'], [
      {'type': 'WALKING', 'min': 40, 'at': '17:00'},
    ]);
  });
}
