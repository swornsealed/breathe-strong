import 'dart:convert';
import 'dart:io';

import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:breathe_strong_recorder/widget_data.dart';
import 'package:flutter_test/flutter_test.dart';

Night night(String started, int score, {int minutes = 400}) =>
    Night(Directory('/none/$started'), {
      'started': started,
      'stats': {'score': score, 'recorded_minutes': minutes},
    });

void main() {
  group('the night the widgets show', () {
    test('no nights gives nothing to show', () {
      expect(widgetNight([]), isEmpty);
      expect(widgetNight([night('2026-12-01T22:30:00', 20, minutes: 30)]),
          isEmpty,
          reason: 'a short test is not a night');
    });

    test('the latest real night, with its band and the evening it began', () {
      final n = widgetNight([
        night('2026-12-10T22:30:00', 31),
        night('2026-12-12T00:40:00', 12), // after midnight: the 11th's night
        night('2026-12-12T14:00:00', 55, minutes: 20), // a short test
      ]);
      expect(n['score'], 12);
      expect(n['band'], 1);
      expect(n['night'], '2026-12-11');
      expect(n.containsKey('drop'), isFalse, reason: 'too few nights to say');
    });

    test('a drop from the baseline is given, a rise is not', () {
      List<Night> run(int early, int late) => [
            for (var d = 1; d <= 10; d++)
              night('2026-11-${d.toString().padLeft(2, '0')}T22:00:00', early),
            for (var d = 11; d <= 16; d++)
              night('2026-11-${d}T22:00:00', late),
          ];
      expect(widgetNight(run(40, 20))['drop'], 50);
      expect(widgetNight(run(20, 40)).containsKey('drop'), isFalse);
      expect(widgetNight(run(20, 20)).containsKey('drop'), isFalse);
    });

    test('it is plain JSON', () {
      final n = widgetNight([night('2026-12-10T22:30:00', 31)]);
      expect(jsonDecode(jsonEncode(n)), n);
    });
  });

  group('what the program hands over', () {
    test('a good note is kept, with only the fields the widgets use', () {
      final p = widgetProgram(jsonEncode({
        'day': '2026-12-12',
        'week': 14,
        'started': true,
        'done': 2,
        'of': 4,
        'next': 'Airway routine',
        'minutes': 12,
        'tomorrow': '2026-12-13',
        'firstSession': 'Breathing trainer',
        'firstMinutes': 5,
        'streak': 9,
        'rank': 'Bronze 2',
        'tier': 1,
        'extra': 'ignored',
      }))!;
      expect(p, {
        'day': '2026-12-12',
        'week': 14,
        'started': true,
        'done': 2,
        'of': 4,
        'next': 'Airway routine',
        'minutes': 12,
        'tomorrow': '2026-12-13',
        'firstSession': 'Breathing trainer',
        'firstMinutes': 5,
        'streak': 9,
        'rank': 'Bronze 2',
        'tier': 1,
      });
    });

    test('older pages still work with no duration or preview', () {
      final p = widgetProgram(jsonEncode({
        'day': '2026-12-12',
        'next': 'Breathing session',
      }))!;
      expect(p['next'], 'Breathing session');
      expect(p.containsKey('minutes'), isFalse);
      expect(p.containsKey('tomorrow'), isFalse);
    });

    test('bad durations and stale previews are ignored', () {
      for (final minutes in [-1, 0, 241, 2.5, '12']) {
        final p = widgetProgram(jsonEncode({
          'day': '2026-12-12',
          'next': 'Breathing session',
          'minutes': minutes,
          'tomorrow': '2026-12-14',
          'firstSession': 'Breathing trainer',
          'firstMinutes': 8,
        }))!;
        expect(p.containsKey('minutes'), isFalse);
        expect(p.containsKey('tomorrow'), isFalse);
        expect(p.containsKey('firstSession'), isFalse);
        expect(p.containsKey('firstMinutes'), isFalse);
      }
    });

    test('nothing, rubbish or a bad date is refused', () {
      expect(widgetProgram(null), isNull);
      expect(widgetProgram(''), isNull);
      expect(widgetProgram('not json'), isNull);
      expect(widgetProgram('[1,2]'), isNull);
      expect(widgetProgram(jsonEncode({'day': '12 Dec'})), isNull);
      expect(widgetProgram(jsonEncode({'day': '2026-02-30'})), isNull);
    });

    test('odd numbers are brought into range', () {
      final p = widgetProgram(jsonEncode(
          {'day': '2026-12-12', 'done': 9, 'streak': -3, 'next': 7}))!;
      expect(p['done'], 4);
      expect(p['streak'], 0);
      expect(p['next'], '');
      expect(p['started'], false);
    });
  });
}
