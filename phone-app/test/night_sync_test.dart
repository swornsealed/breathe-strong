import 'dart:io';

import 'package:breathe_strong_recorder/night_sync.dart';
import 'package:breathe_strong_recorder/shell.dart';
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter_test/flutter_test.dart';

Night night(String started, int minutes,
        {int? score = 30, Object? logged, bool inProgress = false}) =>
    Night(Directory('/none/$started'), {
      'started': started,
      'in_progress': inProgress,
      'logged': ?logged,
      'stats': {'score': score, 'recorded_minutes': minutes},
    });

void main() {
  test('a recording that stopped by itself after a few minutes has no score',
      () {
    Night cut(int minutes, {bool cutShort = true, bool inProgress = false}) =>
        Night(Directory('/none/cut'), {
          'started': '2026-12-28T23:29:00',
          'in_progress': inProgress,
          'cut_short': cutShort,
          'stats': {'score': 0, 'recorded_minutes': minutes},
        });
    expect(stoppedEarly(cut(15)), isTrue);
    // A full night that an alarm cut off is still a night.
    expect(stoppedEarly(cut(autoLogMinMinutes)), isFalse);
    // A short try-out he ended himself keeps its score.
    expect(stoppedEarly(cut(15, cutShort: false)), isFalse);
    expect(stoppedEarly(cut(15, inProgress: true)), isFalse);
  });

  List<String> due(List<Night> nights) =>
      nightsToLog(nights).map((n) => n.summary['started'] as String).toList();

  test('a real night is sent by itself; a short test is not', () {
    expect(
        due([
          night('2026-12-01T23:19:11', 419),
          night('2026-12-02T10:45:00', 6),
          night('2026-12-03T23:00:00', autoLogMinMinutes),
          night('2026-12-04T23:00:00', autoLogMinMinutes - 1),
        ]),
        ['2026-12-01T23:19:11', '2026-12-03T23:00:00']);
  });

  test('never twice, and never unfinished or unscored nights', () {
    expect(
        due([
          night('2026-12-01T23:00:00', 400, logged: 'sent'),
          night('2026-12-02T23:00:00', 400, logged: 'kept'),
          night('2026-12-03T23:00:00', 400, inProgress: true),
          night('2026-12-04T23:00:00', 400, score: null),
          Night(Directory('/none/x'), {'in_progress': false}),
        ]),
        isEmpty);
  });

  test('one per evening: the longest, and none once that evening is logged',
      () {
    expect(
        due([
          night('2026-12-05T22:00:00', 150),
          night('2026-12-06T00:40:00', 380), // same evening, after midnight
        ]),
        ['2026-12-06T00:40:00']);
    expect(
        due([
          night('2026-12-05T22:00:00', 150),
          night('2026-12-06T00:40:00', 380, logged: 'sent'),
        ]),
        isEmpty);
  });

  test('oldest first', () {
    expect(
        due([
          night('2026-12-09T23:00:00', 400),
          night('2026-12-07T23:00:00', 400),
        ]),
        ['2026-12-07T23:00:00', '2026-12-09T23:00:00']);
  });

  test('marking a night logged is written to its summary', () {
    final dir = Directory.systemTemp.createTempSync('night_sync_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final n = Night(dir, {
      'started': '2026-12-01T23:19:11',
      'stats': {'score': 40, 'recorded_minutes': 419}
    });
    markLogged(n, 'sent');
    expect(NightStore.load(dir)!.summary['logged'], 'sent');
    expect(nightsToLog([NightStore.load(dir)!]), isEmpty);
  });

  test('with the program not loaded nothing is sent or marked', () async {
    final n = night('2026-12-01T23:19:11', 419);
    expect(await bridge.sendScore(n.started!, 40, auto: true), 'none');
    expect(await logNight(n, auto: true), isNull);
    expect(n.summary.containsKey('logged'), isFalse);
    expect(await syncNights(), 0);
  });
}
