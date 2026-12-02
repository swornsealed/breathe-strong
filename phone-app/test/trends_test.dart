import 'package:breathe_strong_recorder/analysis/trends.dart';
import 'package:flutter_test/flutter_test.dart';

NightPoint p(int day, int score, [List<Map<String, dynamic>> hours = const []]) =>
    NightPoint(DateTime(2026, 12, day), score, hours);

List<Map<String, dynamic>> hours(Map<int, int> load) => [
      for (final e in load.entries) {'hour': e.key, 'minutes': 60, 'load': e.value}
    ];

void main() {
  test('too few nights: no comparison yet', () {
    final t = Trend([p(1, 30), p(2, 28), p(3, 26)]);
    expect(t.recent, closeTo(28, 0.01));
    expect(t.before, isNull);
    expect(t.sentence, isNull);
    expect(Trend([]).recent, isNull);
    expect(Trend([]).best, isNull);
  });

  test('six to nine nights compare with the first three', () {
    final t = Trend([for (var i = 0; i < 8; i++) p(i + 1, 40 - i * 3)]);
    expect(t.before, closeTo(37, 0.01)); // 40, 37, 34
    expect(t.sentence, startsWith('Down '));
    expect(t.sentence, contains('your first nights'));
  });

  test('ten or more nights compare the last seven with the seven before', () {
    final t = Trend([
      for (var i = 0; i < 7; i++) p(i + 1, 20),
      for (var i = 0; i < 7; i++) p(i + 8, 30),
    ]);
    expect(t.recent, closeTo(30, 0.01));
    expect(t.before, closeTo(20, 0.01));
    expect(t.sentence, 'Up 10 from the week before.');
    expect(t.average.first, 20);
    expect(t.average.length, 14);
  });

  test('a small change is called about the same', () {
    final t = Trend([for (var i = 0; i < 14; i++) p(i + 1, i < 7 ? 25 : 26)]);
    expect(t.sentence, 'About the same as the week before.');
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
