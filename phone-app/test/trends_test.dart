import 'package:breathe_strong_recorder/analysis/trends.dart';
import 'package:flutter_test/flutter_test.dart';

NightPoint p(int day, int score, [List<Map<String, dynamic>> hours = const []]) =>
    NightPoint(DateTime(2026, 12, day), score, hours);

List<Map<String, dynamic>> hours(Map<int, int> load) => [
      for (final e in load.entries) {'hour': e.key, 'minutes': 60, 'load': e.value}
    ];

void main() {
  test('while the baseline is being built there is no change to give', () {
    final t = Trend([p(1, 30), p(2, 28), p(3, 26)]);
    expect(t.recent, 28); // the middle score
    expect(t.recentNights, 3);
    expect(t.change, isNull);
    expect(t.sentence, 'Building your baseline: 3 of 10 nights.');
    expect(Trend([]).recent, isNull);
    expect(Trend([]).sentence, isNull);
    expect(Trend([]).best, isNull);
  });

  test('one bad night does not swing the figure', () {
    // The six real nights of 1 to 6 December.
    final t = Trend([p(1, 25), p(2, 13), p(3, 49), p(4, 17), p(5, 13), p(6, 20)]);
    expect(t.recent, 18.5);
    expect(t.baseline, 18.5);
    expect(t.wait, 9); // four more for the baseline, then five after it
  });

  test('the baseline is the first ten nights, and now never shares one', () {
    final base = [for (var i = 0; i < 10; i++) p(i + 1, 40)];
    // Four nights after the baseline: not enough yet.
    var t = Trend([...base, for (var i = 0; i < 4; i++) p(i + 11, 20)]);
    expect(t.change, isNull);
    expect(t.sentence, 'Baseline set. Trend in 1 more night.');
    // Five: the change is from those five alone.
    t = Trend([...base, for (var i = 0; i < 5; i++) p(i + 11, 20)]);
    expect(t.baseline, 40);
    expect(t.recent, 20);
    expect(t.recentNights, 5);
    expect(t.change, closeTo(0.5, 0.001));
    expect(t.sentence, 'Down 50% from your baseline.');
    expect(t.average.length, 15);
  });

  test('a rise is never given as a percentage', () {
    final t = Trend([
      for (var i = 0; i < 10; i++) p(i + 1, 20),
      for (var i = 0; i < 6; i++) p(i + 11, 30),
    ]);
    expect(t.change, lessThan(0));
    expect(t.sentence, 'Now 30 · baseline 20.');
    expect(t.sentence, isNot(contains('%')));
    expect(t.sentence, isNot(contains('Up')));
  });

  test('level with the baseline reads as the two scores', () {
    final t = Trend([for (var i = 0; i < 16; i++) p(i + 1, 25)]);
    expect(t.sentence, 'Now 25 · baseline 25.');
  });

  test('now is at most the last fourteen nights after the baseline', () {
    final t = Trend([
      for (var i = 0; i < 10; i++) p(i + 1, 40),
      for (var i = 0; i < 6; i++) p(i + 11, 40),
      for (var i = 0; i < 14; i++) p(i + 17, 10),
    ]);
    expect(t.recent, 10);
    expect(t.recentNights, 14);
  });

  test('best and worst nights', () {
    final t = Trend([p(1, 30), p(2, 12), p(3, 44), p(4, 20)]);
    expect(t.best!.day.day, 2);
    expect(t.worst!.day.day, 3);
  });

  test('the usual night needs three nights and counts loudness', () {
    final h = hours({23: 30, 0: 90, 1: 150, 2: 20});
    expect(Trend([p(1, 20, h), p(2, 20, h)]).usualHours, isEmpty);
    final t = Trend([p(1, 20, h), p(2, 20, h), p(3, 20, h)]);
    expect(t.usualHourOrder, [23, 0, 1, 2]);
    expect(t.usualHours[1], closeTo(150 / 180, 1e-9));
    expect(t.usualWorstHour, 1);
    final quiet = hours({23: 0, 0: 2});
    expect(Trend([p(1, 0, quiet), p(2, 0, quiet), p(3, 0, quiet)]).usualWorstHour,
        isNull);
  });

  test('an hour recorded on only one night is left out', () {
    final t = Trend([
      p(1, 20, hours({23: 30, 0: 60})),
      p(2, 20, hours({0: 60})),
      p(3, 20, hours({0: 60})),
    ]);
    expect(t.usualHours.keys, [0]);
  });

  test('hour names', () {
    expect([0, 3, 12, 15, 23].map(hourName),
        ['midnight', '3 am', 'noon', '3 pm', '11 pm']);
  });

  group('attention', () {
    Trend withPauses(List<int> pauses) => Trend([
          for (var i = 0; i < pauses.length; i++)
            NightPoint(DateTime(2026, 12, 1 + i), 20, const [],
                pauses: pauses[i])
        ]);

    test('raised when three of the last seven nights show the pattern', () {
      final t = withPauses([0, 2, 0, 1, 0, 0, 4]);
      expect(t.pauseNights, 3);
      expect(t.pauseWindow, 7);
      expect(t.attention, isTrue);
    });

    test('two nights are not enough, however many times each', () {
      expect(withPauses([0, 9, 0, 0, 0, 0, 9]).attention, isFalse);
    });

    test('nights older than the last seven do not count', () {
      final t = withPauses([3, 3, 3, 0, 0, 0, 0, 0, 0, 1]);
      expect(t.pauseNights, 1);
      expect(t.attention, isFalse);
    });

    test('with only three nights recorded, all three must show it', () {
      expect(withPauses([1, 1, 1]).attention, isTrue);
      expect(withPauses([1, 0, 1]).attention, isFalse);
      expect(withPauses([1, 0, 1]).pauseWindow, 3);
    });
  });
}
