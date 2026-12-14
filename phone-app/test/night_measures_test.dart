import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:breathe_strong_recorder/analysis/sound_labels.dart';
import 'package:flutter_test/flutter_test.dart';

/// A night starting 23:00. [snoreDb] gives the loudness of the snores in a
/// minute (null = quiet); a snore lands every 4 s. [extra] adds or replaces
/// single seconds: second -> (snores, peak dB), or null to drop the second.
String night(int minutes, double? Function(int minute) snoreDb,
    {Map<int, (int, double)?> extra = const {}}) {
  final b = StringBuffer('timestamp,elapsed_s,status,db_fs,db_rel_floor,'
      'peak_db_rel_floor,lf_db_rel_floor,lf_ratio,candidate_events,snores\n');
  final start = DateTime(2026, 12, 1, 23);
  String two(int n) => n.toString().padLeft(2, '0');
  for (var s = 0; s < minutes * 60; s++) {
    final t = start.add(Duration(seconds: s));
    final stamp = '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    var snores = 0;
    var peak = 1.0;
    final db = snoreDb(s ~/ 60);
    if (db != null && s % 4 == 0) {
      snores = 1;
      peak = db;
    }
    if (extra.containsKey(s)) {
      final e = extra[s];
      if (e == null) {
        snores = 0;
        peak = 1.0;
      } else {
        snores = e.$1;
        peak = e.$2;
      }
    }
    b.writeln('$stamp,$s,ok,-50.0,0.5,$peak,1.0,0.9,$snores,$snores');
  }
  return b.toString();
}

void main() {
  test('minutes are sorted by loudness and the score weights them', () {
    // 100 minutes: 10 light, 20 loud, 5 very loud, 65 quiet.
    final r = NightReport.parse(night(
        100,
        (m) => m < 10
            ? 10
            : m < 30
                ? 20
                : m < 35
                    ? 30
                    : null));
    expect(r.recordedMinutes, 100);
    expect(
        [r.lightMinutes, r.loudMinutes, r.veryLoudMinutes, r.quietMinutes],
        [10, 20, 5, 65]);
    expect(r.snoringMinutes, 35);
    // (10 + 2*20 + 3*5) / (3*100) = 21.7%
    expect(r.score, 22);
    expect(scoreLabel(r.score), 'Moderate snoring');
    expect(r.levelOf(0), 1);
    expect(r.levelOf(15), 2);
    expect(r.levelOf(32), 3);
    expect(r.levelOf(50), 0);
  });

  test('loud snoring scores higher than the same time of soft snoring', () {
    final soft = NightReport.parse(night(120, (m) => m < 60 ? 10 : null));
    final loud = NightReport.parse(night(120, (m) => m < 60 ? 30 : null));
    expect(soft.snoringMinutes, loud.snoringMinutes);
    expect(soft.score, 17);
    expect(loud.score, 50);
    expect(NightReport.parse(night(60, (_) => null)).score, 0);
    expect(NightReport.parse(night(60, (_) => 40)).score, 100);
  });

  test('first snore, longest quiet spell and the worst hour', () {
    // Quiet 20 min, snoring 20, quiet 90, loud snoring 40, quiet 10.
    final r = NightReport.parse(night(
        180,
        (m) => m >= 20 && m < 40
            ? 10
            : m >= 130 && m < 170
                ? 28
                : null));
    expect(r.firstSnoreMinute, 20);
    expect(r.longestQuiet.minutes, 90);
    expect(r.longestQuiet.start, 40);
    expect(r.worstHour, isNotNull);
    expect(r.worstHour!.snoring, 40);
    expect(r.worstHour!.start, inInclusiveRange(110, 130));
    final quiet = NightReport.parse(night(180, (_) => null));
    expect(quiet.firstSnoreMinute, isNull);
    expect(quiet.worstHour, isNull);
    expect(quiet.longestQuiet.minutes, 180);
  });

  test('hour loads follow the clock and add up', () {
    final r = NightReport.parse(night(120, (m) => m < 30 ? 20 : null));
    expect(r.hourLoads, [
      {'hour': 23, 'minutes': 60, 'load': 60},
      {'hour': 0, 'minutes': 60, 'load': 0},
    ]);
    final s = r.summaryStats();
    expect(s['score'], r.score);
    expect(s['loud_minutes'], 30);
    expect(s['hours'], r.hourLoads);
    expect(s['possible_pauses'], 0);
  });

  group('possible pauses', () {
    // Steady snoring every 4 s at 12 dB through minutes 0-9.
    double? steady(int m) => m < 10 ? 12 : null;

    Map<int, (int, double)?> silence(int from, int to, {double restart = 20}) =>
        {
          for (var s = from; s < to; s++) s: null,
          to: (1, restart),
        };

    test('snoring stops, then restarts louder: counted', () {
      final r = NightReport.parse(
          night(12, steady, extra: silence(301, 320)));
      expect(r.pauses.length, 1);
      expect(r.pauses.single.elapsed, 300);
      expect(r.pauses.single.seconds, 20);
    });

    test('restarting no louder than before is not counted', () {
      expect(
          NightReport.parse(night(12, steady,
                  extra: silence(301, 320, restart: 12)))
              .pauses,
          isEmpty);
    });

    test('a gap under ten seconds, or over ninety, is not counted', () {
      expect(
          NightReport.parse(night(12, steady, extra: silence(301, 308))).pauses,
          isEmpty);
      expect(
          NightReport.parse(night(12, steady, extra: silence(301, 400))).pauses,
          isEmpty);
    });

    test('a noise during the gap means it was not silence', () {
      final extra = {...silence(301, 320), 310: (0, 14.0)};
      expect(NightReport.parse(night(12, steady, extra: extra)).pauses, isEmpty);
    });

    test('needs steady snoring first', () {
      // Only two snores before the gap.
      final r = NightReport.parse(night(3, (_) => null, extra: {
        60: (1, 12.0),
        64: (1, 12.0),
        84: (1, 25.0),
      }));
      expect(r.pauses, isEmpty);
    });

    test('the sound that ends the silence need not be a snore', () {
      final r = NightReport.parse(night(12, steady, extra: {
        for (var s = 301; s < 320; s++) s: null,
        320: (0, 22.0),
      }));
      expect(r.pauses.length, 1);
      expect(r.pauses.single.restartElapsed, 320);
      expect(r.pauses.single.usualDb, 12);
      expect(r.pauses.single.restartDb, 22);
    });

    test('must be clearly louder: 6 dB or more above the usual snore', () {
      expect(
          NightReport.parse(night(12, steady,
                  extra: silence(301, 320, restart: 17)))
              .pauses,
          isEmpty);
      expect(
          NightReport.parse(night(12, steady,
                  extra: silence(301, 320, restart: 18)))
              .pauses
              .length,
          1);
    });

    test('a slow breather: two missed breaths is not a silence', () {
      // A snore every 8 s; 16 quiet seconds is only two breaths.
      final extra = <int, (int, double)?>{
        for (var s = 0; s <= 592; s++) s: s % 8 == 0 ? (1, 12.0) : null,
        609: (1, 25.0), // 16 quiet seconds after the snore at 592
      };
      expect(NightReport.parse(night(12, (_) => null, extra: extra)).pauses,
          isEmpty);
      // The same sleeper, silent for 24 seconds: three breaths missed.
      final longer = {...extra}
        ..remove(609)
        ..[617] = (1, 25.0);
      expect(
          NightReport.parse(night(12, (_) => null, extra: longer))
              .pauses
              .length,
          1);
    });

    test('a recording of the moment is attached, not listed as a snore clip',
        () {
      // Night starts 23:00:00; the silence ends at second 320 = 23:05:20.
      final r = NightReport.parse(night(12, steady, extra: silence(301, 320)),
          clipPaths: ['/n/gasp_230514.wav', '/n/clip_r001_230200.wav']);
      expect(r.pauses.single.clip?.name, 'gasp_230514.wav');
      expect(r.clips.map((c) => c.name), ['clip_r001_230200.wav']);
    });

    test('soft breathing heard in the silence: he was only not snoring', () {
      // The same silence, but with a soft sound every 4 s through it.
      final extra = {
        ...silence(301, 320),
        for (var s = 304; s < 320; s += 4) s: (0, 4.0),
      };
      expect(NightReport.parse(night(12, steady, extra: extra)).pauses, isEmpty);
      // One stray soft sound does not undo it.
      expect(
          NightReport.parse(
                  night(12, steady, extra: {...silence(301, 320), 310: (0, 4.0)}))
              .pauses
              .length,
          1);
    });

    test('ordinary steady snoring has none', () {
      expect(NightReport.parse(night(30, (_) => 15)).pauses, isEmpty);
    });
  });

  group('a clip with a voice in it', () {
    test('talking, whispering, laughing and a television all count', () {
      for (final name in [
        'speech', 'Conversation', 'whispering', 'shout', 'laughter',
        'singing', 'child_speech_kid_speaking', 'crowd', 'babble',
      ]) {
        expect(speechLikely({name: 0.4, 'snoring': 0.9}), isTrue, reason: name);
      }
    });

    test('snoring, breathing, coughs and silence do not', () {
      expect(
          speechLikely({
            'snoring': 0.95, 'breathing': 0.6, 'cough': 0.5, 'gasp': 0.4,
            'silence': 0.9, 'door': 0.7, 'sigh': 0.5,
          }),
          isFalse);
    });

    test('a faint trace of a voice, under 15%, is not enough beside clear '
        'snoring', () {
      expect(speechLikely({'speech': 0.14, 'snoring': 0.9}), isFalse);
      expect(speechLikely({'speech': 0.15, 'snoring': 0.9}), isTrue);
    });

    test('a faint voice counts when snoring is no surer than it', () {
      // Quiet talking across the room: nothing scores high.
      expect(speechLikely({'speech': 0.1, 'snoring': 0.06}), isTrue);
      expect(speechLikely({'speech': 0.1}), isTrue);
      expect(speechLikely({'speech': 0.1, 'snoring': 0.3}), isFalse);
      expect(speechLikely({'speech': 0.05}), isFalse);
    });
  });
}
