import 'dart:math' as math;
import 'dart:typed_data';

import 'package:breathe_strong_recorder/analysis/night_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

const sr = 16000;

/// Builds a synthetic night and feeds it in 100 ms chunks in "real time".
class Sim {
  Sim({AnalyzerConfig config = const AnalyzerConfig()}) {
    analyzer = NightAnalyzer(
      startMs: nowMs,
      config: config,
      onRow: rows.add,
      onClip: clips.add,
      onRun: runs.add,
      onPauseClip: pauseClips.add,
    );
  }

  /// Wraps an analyzer the test built itself.
  Sim.around(this.analyzer);

  late final NightAnalyzer analyzer;

  /// How loud the room is (the size of the background noise).
  double noise = 60;
  final rows = <SecondRow>[];
  final clips = <AudioClip>[];
  final runs = <SnoreRun>[];
  final pauseClips = <AudioClip>[];

  /// Loudness of the snore tone; 2000 is about 32 dB above the room.
  double amp = 2000;
  final _rng = math.Random(7);
  int nowMs = 1700000000000;
  double _phase = 0;

  /// Bedclothes being moved: loud, but spread across every pitch.
  void rustles(int count, {double length = 1.0, double period = 4.0}) {
    final room = noise;
    for (var i = 0; i < count; i++) {
      noise = amp;
      feed(length);
      noise = room;
      feed(period - length);
    }
  }

  /// Quiet room: low-level noise. [burst] adds a 150 Hz "snore" tone.
  void feed(double seconds, {bool burst = false, bool zero = false}) {
    var remaining = (seconds * sr).round();
    while (remaining > 0) {
      final n = math.min(remaining, sr ~/ 10);
      final chunk = Int16List(n);
      for (var i = 0; i < n; i++) {
        if (zero) continue;
        var v = (_rng.nextDouble() * 2 - 1) * noise;
        if (burst) {
          _phase += 2 * math.pi * 150 / sr;
          v += amp * math.sin(_phase);
        }
        chunk[i] = v.round();
      }
      nowMs += n * 1000 ~/ sr;
      analyzer.addSamples(chunk, nowMs);
      remaining -= n;
    }
  }

  void skip(int ms) => nowMs += ms;

  void warmUp() => feed(25); // 15 s settle + 10 s calibration

  void snores(int count,
      {double length = 1.0, double period = 4.0, double? loudness}) {
    if (loudness != null) amp = loudness;
    for (var i = 0; i < count; i++) {
      feed(length, burst: true);
      feed(period - length);
    }
  }
}

void main() {
  test('calibrates a noise floor after the settle delay', () {
    final sim = Sim()..feed(14.5);
    expect(sim.analyzer.phase, AnalyzerPhase.settling);
    sim.feed(1);
    expect(sim.analyzer.phase, AnalyzerPhase.calibrating);
    sim.feed(10);
    expect(sim.analyzer.phase, AnalyzerPhase.recording);
    // Uniform noise of +/-60 has RMS ~34.6 -> about -59.5 dBFS.
    expect(sim.analyzer.noiseFloorDbFs, closeTo(-59.5, 1.0));
  });

  test('flags a rhythmic run of snores and logs one row per second', () {
    final sim = Sim()
      ..warmUp()
      ..snores(5)
      ..feed(20);
    sim.analyzer.finish();

    final stats = sim.analyzer.stats;
    expect(stats.candidateEvents, 5);
    expect(stats.snoreEvents, 5);
    expect(stats.snoreRuns, 1);
    expect(sim.rows.length, 65);
    expect(sim.rows.map((r) => r.elapsedSeconds).toList(),
        List.generate(65, (i) => i));
    expect(sim.rows.where((r) => r.status == 'settle').length, 15);
    expect(sim.rows.where((r) => r.status == 'calibrating').length, 10);

    final flagged = sim.rows.where((r) => r.snores > 0).toList();
    expect(flagged.map((r) => r.elapsedSeconds), [25, 29, 33, 37, 41]);
    // A 2000-amplitude tone is ~32 dB above the floor and all low frequency.
    expect(flagged.first.dbRel, greaterThan(25));
    expect(flagged.first.lowFreqRatio, greaterThan(0.95));
    final quiet = sim.rows.firstWhere((r) => r.elapsedSeconds == 50);
    expect(quiet.dbRel, closeTo(0, 1.5));
    expect(quiet.lowFreqRatio, lessThan(0.3));
    expect(stats.recordedMinutes, 2);
    expect(stats.snoringMinutes, 1);
    expect(stats.score, 50);
  });

  test('saves a ten second clip that contains the snore', () {
    final sim = Sim()
      ..warmUp()
      ..snores(4)
      ..feed(5);
    expect(sim.clips.length, 1);
    final clip = sim.clips.single;
    expect(clip.samples.length, 10 * sr);
    expect(clip.runId, 1);
    expect(clip.peakDb, closeTo(32, 3));
    final peak = clip.samples.map((s) => s.abs()).reduce(math.max);
    expect(peak, greaterThan(1500));
  });

  test('a run of snoring is reported when its rhythm breaks', () {
    final sim = Sim()
      ..warmUp()
      ..snores(6) // starts at 25 s, one every 4 s
      ..feed(20);
    expect(sim.runs, isEmpty); // still open: nothing has broken the rhythm
    sim
      ..snores(4)
      ..feed(3);
    expect(sim.runs.length, 1);
    final run = sim.runs.single;
    expect(run.id, 1);
    expect(run.snores, 6);
    expect(run.seconds, 21); // first snore to the start of the sixth, plus one
    expect(run.peakDb, closeTo(32, 3));
    expect(run.startMs - 1700000000000, closeTo(25000, 1500));
    sim.analyzer.finish();
    expect(sim.runs.length, 2);
    expect(sim.runs.last.snores, 4);
  });

  test('one clip per run, replaced only by a clearly louder snore', () {
    final sim = Sim()..warmUp();
    sim.snores(30); // a long, even run
    expect(sim.clips.length, 1, reason: 'same loudness: no new clip');
    sim.snores(3, loudness: 2400); // +1.6 dB: not enough
    expect(sim.clips.length, 1);
    sim.snores(3, loudness: 6000); // +9.5 dB over the first
    expect(sim.clips.length, 2);
    expect(sim.clips.map((c) => c.runId), [1, 1]);
    expect(sim.clips.last.peakDb, greaterThan(sim.clips.first.peakDb + 6));
    sim.feed(20);
    sim.analyzer.finish();
    expect(sim.runs.single.snores, 36);
    expect(sim.runs.single.peakDb, closeTo(sim.clips.last.peakDb, 0.5));
  });

  test('each run gets its own clip', () {
    final sim = Sim()..warmUp();
    for (var i = 0; i < 4; i++) {
      sim
        ..snores(4)
        ..feed(20);
    }
    sim.analyzer.finish();
    expect(sim.runs.map((r) => r.id), [1, 2, 3, 4]);
    expect(sim.clips.map((c) => c.runId), [1, 2, 3, 4]);
  });

  test('a run cut short by a hole in the stream still ends', () {
    final sim = Sim()
      ..warmUp()
      ..snores(4)
      ..skip(8000)
      ..feed(5);
    expect(sim.runs.single.snores, 4);
  });

  test('steady snoring, a silence, then a much louder sound: recorded', () {
    final sim = Sim()..warmUp();
    sim.snores(8, loudness: 300); // steady, quiet snoring
    sim.feed(20); // silence
    sim.amp = 4000;
    sim.feed(1, burst: true); // a loud sound ends it
    sim.feed(6);
    expect(sim.pauseClips.length, 1);
    final c = sim.pauseClips.single;
    expect(c.samples.length, 10 * sr);
    expect(c.peakDb, greaterThan(6)); // how much louder than the snoring
    // The clip holds the end of the silence and the sound: its last few
    // seconds are much louder than its first few.
    double rms(int from, int to) {
      var e = 0.0;
      for (var i = from * sr; i < to * sr; i++) {
        e += c.samples[i] * c.samples[i];
      }
      return math.sqrt(e / ((to - from) * sr));
    }

    expect(rms(0, 4), lessThan(100));
    expect(rms(5, 9), greaterThan(500));
  });

  test('a silence that ends no louder than the snoring is not recorded', () {
    final sim = Sim()..warmUp();
    sim.snores(8, loudness: 300);
    sim.feed(20);
    sim.feed(1, burst: true);
    sim.feed(6);
    expect(sim.pauseClips, isEmpty);
  });

  test('ordinary steady snoring records no silences', () {
    final sim = Sim()..warmUp();
    sim.snores(40);
    sim.feed(40);
    expect(sim.pauseClips, isEmpty);
  });

  group('quiet start', () {
    // A short one for the test: 25 s set-up, 60 s of quiet start, 10 s more
    // room check, then recording.
    const cfg = AnalyzerConfig(quietStartSeconds: 60);

    test('the chime moment comes once, when the room has been measured', () {
      var chimes = 0;
      final a = NightAnalyzer(
          startMs: 1700000000000, config: cfg, onCalibrated: () => chimes++);
      final sim = Sim.around(a);
      sim.feed(24);
      expect(chimes, 0);
      expect(a.secondsUntilChime, greaterThan(0));
      sim.feed(2);
      expect(chimes, 1);
      expect(a.phase, AnalyzerPhase.waiting);
      expect(a.quietSecondsLeft, inInclusiveRange(58, 60));
      sim.feed(200);
      expect(chimes, 1);
      expect(a.phase, AnalyzerPhase.recording);
    });

    test('nothing said in the quiet start is logged, counted or clipped', () {
      final sim = Sim(config: cfg);
      sim.feed(25); // settle and room check
      // Loud, rhythmic sound right through the quiet start: exactly what
      // would be flagged as snoring at any other time.
      sim.snores(14); // 56 s
      sim.feed(4);
      sim.feed(10); // second room check
      sim.feed(40); // recording, in silence
      sim.analyzer.finish();
      final wait = sim.rows.where((r) => r.status == 'wait').toList();
      expect(wait.length, inInclusiveRange(59, 61));
      expect(wait.every((r) => r.dbFs == null && r.peakDbRel == null), isTrue);
      expect(wait.every((r) => r.snores == 0 && r.candidateEvents == 0), isTrue);
      expect(sim.analyzer.stats.snoreEvents, 0);
      expect(sim.analyzer.stats.candidateEvents, 0);
      expect(sim.clips, isEmpty);
      expect(sim.pauseClips, isEmpty);
      expect(sim.rows.where((r) => r.status == 'ok').length,
          inInclusiveRange(38, 41));
    });

    test('snoring after the quiet start is recorded as usual, and its clip '
        'holds nothing from before', () {
      final sim = Sim(config: cfg);
      sim.feed(25);
      sim.amp = 6000; // loud talk through the quiet start
      for (var i = 0; i < 60; i++) {
        sim.feed(1, burst: true);
      }
      sim.feed(10); // second room check
      sim.amp = 2000;
      sim.snores(6);
      sim.feed(15);
      sim.analyzer.finish();
      expect(sim.analyzer.stats.snoreEvents, 6);
      expect(sim.clips, isNotEmpty);
      // Nothing in any clip is as loud as the talk was.
      final loudest = sim.clips
          .expand((c) => c.samples)
          .fold<int>(0, (m, v) => v.abs() > m ? v.abs() : m);
      expect(loudest, lessThan(3000));
    });

    test('the quieter of the two room readings is used', () {
      // The room is noisy at the first check (a TV), quiet by the second.
      final sim = Sim(config: cfg);
      sim.noise = 600;
      sim.feed(25);
      final first = sim.analyzer.noiseFloorDbFs!;
      sim.noise = 60;
      sim.feed(60 + 10 + 2);
      expect(sim.analyzer.noiseFloorDbFs!, lessThan(first - 10));
      // And the other way round: a voice at the second check changes nothing.
      final other = Sim(config: cfg);
      other.feed(25);
      final quiet = other.analyzer.noiseFloorDbFs!;
      other.noise = 600;
      other.feed(60 + 10 + 2);
      expect(other.analyzer.noiseFloorDbFs!, quiet);
    });
  });

  test('ignores two isolated sounds', () {
    final sim = Sim()
      ..warmUp()
      ..snores(2)
      ..feed(30);
    sim.analyzer.finish();
    expect(sim.analyzer.stats.candidateEvents, 2);
    expect(sim.analyzer.stats.snoreEvents, 0);
    expect(sim.clips, isEmpty);
  });

  test('ignores sounds that are too long, too short or too far apart', () {
    final sim = Sim()..warmUp();
    sim.snores(4, length: 5, period: 8); // longer than 3 s
    sim.snores(4, length: 0.15, period: 4); // shorter than 0.3 s
    sim.snores(4, length: 1, period: 12); // more than 10 s apart
    sim.snores(4, length: 0.5, period: 1.5); // less than 2 s apart
    sim.analyzer.finish();
    expect(sim.analyzer.stats.candidateEvents, 8);
    expect(sim.analyzer.stats.snoreEvents, 0);
  });

  test('quiet sounds under 8 dB are not events', () {
    final sim = Sim()..warmUp();
    for (var i = 0; i < 5; i++) {
      // Double the noise amplitude: +6 dB.
      final chunk = Int16List(sr);
      final rng = math.Random(i);
      for (var k = 0; k < sr; k++) {
        chunk[k] = ((rng.nextDouble() * 2 - 1) * 120).round();
      }
      sim.nowMs += 1000;
      sim.analyzer.addSamples(chunk, sim.nowMs);
      sim.feed(3);
    }
    expect(sim.analyzer.stats.candidateEvents, 0);
  });

  test('marks a muted microphone and does not count it', () {
    final sim = Sim()
      ..warmUp()
      ..feed(5)
      ..feed(60, zero: true)
      ..snores(4)
      ..feed(5);
    sim.analyzer.finish();
    expect(sim.rows.where((r) => r.status == 'silenced').length, 60);
    expect(sim.analyzer.stats.silencedSeconds, 60);
    expect(sim.analyzer.stats.snoreEvents, 4);
  });

  test('a hole in the stream becomes gap rows with correct timestamps', () {
    final sim = Sim()
      ..warmUp()
      ..feed(5)
      ..skip(90000)
      ..feed(10);
    sim.analyzer.finish();
    final gaps = sim.rows.where((r) => r.status == 'gap').length;
    expect(gaps, inInclusiveRange(89, 90));
    expect(sim.analyzer.stats.gapSeconds, gaps);
    final last = sim.rows.last;
    expect((sim.nowMs - last.timestampMs).abs(), lessThan(2500));
    for (var i = 1; i < sim.rows.length; i++) {
      expect(sim.rows[i].timestampMs, greaterThan(sim.rows[i - 1].timestampMs));
    }
  });

  test('a snore run cannot bridge a gap', () {
    final sim = Sim()
      ..warmUp()
      ..snores(2)
      ..skip(5000)
      ..snores(2)
      ..feed(5);
    sim.analyzer.finish();
    expect(sim.analyzer.stats.snoreEvents, 0);
  });

  test('raw bytes split across chunks decode the same as samples', () {
    final a = Sim()
      ..warmUp()
      ..snores(4)
      ..feed(3);
    a.analyzer.finish();

    final rows = <SecondRow>[];
    var now = 1700000000000;
    final b = NightAnalyzer(startMs: now, onRow: rows.add);
    final src = Sim();
    final all = <int>[];
    final rng = math.Random(7);
    var phase = 0.0;
    void gen(double seconds, bool burst) {
      for (var i = 0; i < (seconds * sr).round(); i++) {
        var v = (rng.nextDouble() * 2 - 1) * 60;
        if (burst) {
          phase += 2 * math.pi * 150 / sr;
          v += 2000 * math.sin(phase);
        }
        final s = v.round() & 0xFFFF;
        all
          ..add(s & 0xFF)
          ..add(s >> 8);
      }
    }

    gen(25, false);
    for (var i = 0; i < 4; i++) {
      gen(1, true);
      gen(3, false);
    }
    gen(3, false);
    // 3333-byte chunks: an odd size, so samples straddle chunk borders.
    for (var off = 0; off < all.length; off += 3333) {
      final end = math.min(off + 3333, all.length);
      now = 1700000000000 + end * 1000 ~/ (2 * sr);
      b.addPcm16(Uint8List.fromList(all.sublist(off, end)), now);
    }
    b.finish();
    expect(src.rows, isEmpty);
    expect(b.stats.snoreEvents, a.analyzer.stats.snoreEvents);
    expect(rows.length, a.rows.length);
  });

  group('a room that gets louder in the night', () {
    AnalyzerConfig off() => const AnalyzerConfig(backgroundWindowSeconds: 0);
    int louder(Sim s) => s.rows.where((r) => r.floorShiftDb > 0).length;

    test('an ordinary night is detected exactly as before', () {
      for (final config in [const AnalyzerConfig(), off()]) {
        final sim = Sim(config: config)
          ..warmUp()
          ..snores(150);
        sim.analyzer.finish();
        expect(sim.analyzer.stats.snoreEvents, 150);
        expect(louder(sim), 0);
      }
    });

    test('heavy in-and-out snoring is not mistaken for a louder room', () {
      final sim = Sim()
        ..warmUp()
        ..snores(200, length: 2.0, period: 3.0);
      sim.analyzer.finish();
      expect(sim.analyzer.stats.snoreEvents, 200);
      expect(louder(sim), 0);
    });

    test('snoring under rain is picked up once the rain has been heard', () {
      int flagged(AnalyzerConfig config) {
        final sim = Sim(config: config)
          ..warmUp()
          ..snores(45)
          ..noise = 360 // about 15 dB louder: rain on the roof
          ..snores(150);
        sim.analyzer.finish();
        return sim.analyzer.stats.snoreEvents;
      }

      // Without it every snore under the rain is lost.
      expect(flagged(off()), lessThanOrEqualTo(46));
      // With it, all but the two minutes it takes to hear the rain.
      expect(flagged(const AnalyzerConfig()), greaterThan(45 + 110));
    });

    test('goes back to the room as it was when the rain stops', () {
      final sim = Sim()
        ..warmUp()
        ..noise = 360
        ..feed(300)
        ..noise = 60
        ..feed(300);
      sim.analyzer.finish();
      expect(sim.analyzer.floorShiftDb, 0);
      expect(sim.rows.last.floorShiftDb, 0);
      expect(louder(sim), greaterThan(150));
    });

    test('steady rain by itself is not snoring', () {
      final sim = Sim()
        ..warmUp()
        ..feed(120)
        ..noise = 360
        ..feed(600);
      sim.analyzer.finish();
      expect(sim.analyzer.stats.snoreEvents, 0);
    });
  });

  group('what counts as a snore', () {
    test('bedclothes moving in a steady rhythm are not snoring', () {
      final sim = Sim()
        ..warmUp()
        ..rustles(12)
        ..feed(5);
      sim.analyzer.finish();
      expect(sim.analyzer.stats.snoreEvents, 0);
      expect(sim.clips, isEmpty);
      // The old rule (any loud sound, three in a row) took all twelve.
      final old = Sim(
          config: const AnalyzerConfig(minLowFreqShare: 0, minEventsInRun: 3))
        ..warmUp()
        ..rustles(12)
        ..feed(5);
      old.analyzer.finish();
      expect(old.analyzer.stats.snoreEvents, 12);
    });

    test('three low sounds in a row are not enough; four are', () {
      final three = Sim()
        ..warmUp()
        ..snores(3)
        ..feed(15);
      three.analyzer.finish();
      expect(three.analyzer.stats.snoreEvents, 0);
      final four = Sim()
        ..warmUp()
        ..snores(4)
        ..feed(15);
      four.analyzer.finish();
      expect(four.analyzer.stats.snoreEvents, 4);
    });

    test('a rustle in the middle of snoring is left out, the snoring kept',
        () {
      final sim = Sim()
        ..warmUp()
        ..snores(5)
        ..rustles(1)
        ..snores(5)
        ..feed(5);
      sim.analyzer.finish();
      expect(sim.analyzer.stats.snoreEvents, 10);
    });
  });

  test('csv line has the documented columns', () {
    final sim = Sim()
      ..warmUp()
      ..snores(4)
      ..feed(2);
    sim.analyzer.finish();
    final header = SecondRow.csvHeader.split(',');
    final line = sim.rows.firstWhere((r) => r.snores > 0).toCsv().split(',');
    expect(line.length, header.length);
    expect(line[2], 'ok');
    expect(line[header.indexOf('snores')], '1');
    expect(line.last, '0.0');
    expect(RegExp(r'^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d$').hasMatch(line[0]),
        isTrue);
  });
}
