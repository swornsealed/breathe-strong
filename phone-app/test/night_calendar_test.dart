import 'dart:io';

import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:breathe_strong_recorder/night_calendar.dart';
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter_test/flutter_test.dart';

Night night(String started, int score, int minutes) => Night(
    Directory('/none/$started'), {
      'started': started,
      'stats': {'score': score, 'recorded_minutes': minutes}
    });

void main() {
  test('a night belongs to the evening it began', () {
    expect(nightDay(DateTime(2026, 12, 1, 23, 19)), DateTime(2026, 12, 1));
    expect(nightDay(DateTime(2026, 12, 2, 0, 40)), DateTime(2026, 12, 1));
    expect(nightDay(DateTime(2027, 1, 1, 1, 0)), DateTime(2026, 12, 31));
  });

  test('score bands and their words agree', () {
    expect([0, 4, 5, 14, 15, 29, 30, 100].map(scoreBand),
        [0, 0, 1, 1, 2, 2, 3, 3]);
    expect([0, 5, 15, 30].map(scoreLabel),
        ['Quiet night', 'Light snoring', 'Moderate snoring', 'Heavy snoring']);
    expect(scoreBandNames.length, 4);
  });

  test('nights are placed on their day, longest recording first', () {
    final nights = [
      night('2026-12-01T23:19:11', 40, 419),
      night('2026-12-01T21:00:00', 0, 6), // a short test the same evening
      night('2026-12-03T00:30:00', 12, 380), // after midnight: the 2nd
      night('2026-11-30T23:00:00', 55, 400), // another month
      Night(Directory('/none/x'), {'in_progress': true}), // no start date
    ];
    final dec = NightCalendar.byDay(nights, DateTime(2026, 12, 15));
    expect(dec.keys.toList()..sort(), [1, 2]);
    expect(dec[1]!.stats['score'], 40);
    expect(dec[2]!.stats['score'], 12);
    expect(NightCalendar.byDay(nights, DateTime(2026, 11)).keys, [30]);
    expect(NightCalendar.byDay(nights, DateTime(2026, 10)), isEmpty);
  });
}
