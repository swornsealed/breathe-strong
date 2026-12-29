import 'dart:io';

import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:flutter_test/flutter_test.dart';

/// A synthetic night starting 23:50: 25 s of settling, then an hour of data
/// with snoring in minutes 5-7 and 30, and a 60 s gap.
String sampleCsv() {
  final b = StringBuffer('timestamp,elapsed_s,status,db_fs,db_rel_floor,'
      'peak_db_rel_floor,lf_db_rel_floor,lf_ratio,candidate_events,snores\n');
  final start = DateTime(2026, 12, 1, 23, 50);
  String two(int n) => n.toString().padLeft(2, '0');
  for (var s = 0; s < 3600; s++) {
    final t = start.add(Duration(seconds: s));
    final stamp = '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    if (s < 25) {
      b.writeln('$stamp,$s,${s < 15 ? 'settle' : 'calibrating'},-50.0,,,,,0,0');
      continue;
    }
    if (s >= 1200 && s < 1260) {
      b.writeln('$stamp,$s,gap,,,,,,0,0');
      continue;
    }
    final minute = s ~/ 60;
    final snore = ((minute >= 5 && minute <= 7) || minute == 30) && s % 4 == 0;
    b.writeln('$stamp,$s,ok,-50.0,${snore ? 12.0 : 0.5},'
        '${snore ? 20.0 : 2.0},1.0,0.9,${snore ? 1 : 0},${snore ? 1 : 0}');
  }
  return b.toString();
}

void main() {
  final report = NightReport.parse(sampleCsv(), clipPaths: [
    '/n/clip_02_000105.wav',
    '/n/clip_01_235530.wav',
    '/n/notes.txt',
  ]);

  test('minutes with a louder room are counted; older nights have none', () {
    expect(report.louderRoomMinutes, 0);
    expect(report.summaryStats()['louder_room_minutes'], 0);
    // The same night with the newer column: louder in minutes 10 to 14.
    final lines = sampleCsv().trimRight().split('\n');
    final withShift = [
      '${lines.first},floor_shift_db',
      for (var i = 1; i < lines.length; i++)
        '${lines[i]},${(i - 1) ~/ 60 >= 10 && (i - 1) ~/ 60 < 15 ? '12.5' : '0.0'}',
    ].join('\n');
    final louder = NightReport.parse(withShift);
    expect(louder.louderRoomMinutes, 5);
    expect(louder.score, report.score);
    expect(louder.snores, report.snores);
  });

  test('start time, length and five-minute bins', () {
    expect(report.start, DateTime(2026, 12, 1, 23, 50));
    expect(report.totalSeconds, 3600);
    expect(report.bins.length, 12);
    expect(report.snores, 60); // four minutes at 15 a minute
    expect(report.bins[1].snores, 45);
    expect(report.bins[1].snoringMinutes, 3);
    expect(report.bins[1].peakDb, 20.0);
    expect(report.bins[6].snores, 15);
    expect(report.bins[0].snores, 0);
    expect(report.bins[0].okSeconds, 275); // settling is not counted
    expect(report.bins[4].okSeconds, 240); // the gap is not counted
    expect(report.maxBinSnores, 45);
  });

  test('hours follow the clock across midnight', () {
    expect(report.hours.map((h) => h.hourStart.hour), [23, 0]);
    expect(report.hours[0].snores, 45);
    expect(report.hours[0].snoringMinutes, 3);
    expect(report.hours[1].snores, 15);
    expect(report.hours[1].okSeconds, 3000 - 60);
  });

  test('snoring stretches', () {
    expect(report.stretches.length, 2);
    expect(report.longestStretch!.minutes, 3);
    expect(report.longestStretch!.startElapsed, 300);
    expect(report.timeAt(report.longestStretch!.startElapsed),
        DateTime(2026, 12, 1, 23, 55));
  });

  test('clips are placed on the timeline, including after midnight', () {
    expect(report.clips.map((c) => c.name),
        ['clip_01_235530.wav', 'clip_02_000105.wav']);
    expect(report.clips[0].elapsed, 330);
    expect(report.clips[1].elapsed, 665);
    expect(report.nearestClip(400)!.name, 'clip_01_235530.wav');
    expect(report.nearestClip(3000), isNull);
    expect(report.binIndexAt(665), 2);
  });

  test('per-minute series, and a smoothed line that keeps the total', () {
    expect(report.minuteSnores.length, 60);
    expect(report.minuteSnores[5], 15);
    expect(report.minuteSnores[10], 0);
    expect(report.minutePeak[5], 20.0);
    expect(report.snoreRate.length, 60);
    // Smoothing spreads a peak out: lower at the top, wider at the sides.
    expect(report.snoreRate[6], lessThan(15));
    expect(report.snoreRate[6], greaterThan(report.snoreRate[15]));
    expect(report.snoreRate[10], greaterThan(0));
    final raw = report.minuteSnores.reduce((a, b) => a + b);
    expect(report.snoreRate.reduce((a, b) => a + b), closeTo(raw, raw * 0.08));
    expect(NightReport.smooth([4, 4, 4, 4], 2), everyElement(closeTo(4, 1e-9)));
    expect(NightReport.smooth([], 4), isEmpty);
  });

  test('older nights: clip loudness is read from the csv, three marked', () {
    expect(report.clips[0].peakDb, 20.0); // inside the snoring at minute 5
    expect(report.clips[1].peakDb, 2.0); // a quiet stretch
    expect(report.clips.any((c) => c.worst), isFalse); // only two clips
    final many = NightReport.parse(sampleCsv(), clipPaths: [
      for (final t in ['235510', '235610', '235710', '000010', '002010', '002040'])
        '/n/clip_01_$t.wav'
    ]);
    expect(many.clips.where((c) => c.worst).length, 3);
    expect(many.clips.where((c) => c.worst).every((c) => c.peakDb == 20.0), isTrue);
    expect(many.clips.first.worstFor, ['loudest']);
    expect(many.clips.first.runSeconds, isNull);
  });

  test('newer nights: the clip index says what each clip is', () {
    final index = '''{"clips":[
      {"file":"clip_r001_235530.wav","start":"2026-12-01T23:55:30","peak_db_above_floor":31.5,"run_seconds":40,"snores":9},
      {"file":"clip_r002_000105.wav","start":"2026-12-02T00:01:05","peak_db_above_floor":18.0,"run_seconds":600,"snores":140},
      {"file":"clip_r003_000505.wav","start":"2026-12-02T00:05:05","peak_db_above_floor":12.0,"run_seconds":30,"snores":7},
      {"file":"clip_r004_001005.wav","start":"2026-12-02T00:10:05","peak_db_above_floor":11.0,"run_seconds":25,"snores":6},
      {"file":"clip_r005_001505.wav","start":"2026-12-02T00:15:05","peak_db_above_floor":10.0,"run_seconds":20,"snores":5}
    ]}''';
    final r = NightReport.parse(sampleCsv(), clipIndex: index, clipPaths: [
      for (final n in ['r001_235530', 'r002_000105', 'r003_000505', 'r004_001005', 'r005_001505'])
        '/n/clip_$n.wav'
    ]);
    expect(r.clips.map((c) => c.peakDb), [31.5, 18.0, 12.0, 11.0, 10.0]);
    expect(r.clips[1].runSeconds, 600);
    expect(r.clips[1].snores, 140);
    expect(r.clips[0].worstFor, ['loudest', 'longest']);
    expect(r.clips[1].worstFor, ['loudest', 'longest']);
    expect(r.clips[2].worstFor, ['loudest', 'longest']);
    expect(r.clips[3].worst, isFalse);
    expect(r.clips[4].worst, isFalse);
    // A broken index falls back to the csv.
    expect(NightReport.parse(sampleCsv(), clipIndex: 'not json', clipPaths: ['/n/clip_01_235530.wav']).clips.single.peakDb, 20.0);
  });

  test('a clip marked not snoring takes its whole run out of the score', () {
    final paths = ['/n/clip_02_000105.wav', '/n/clip_01_235530.wav'];
    final all = NightReport.parse(sampleCsv(), clipPaths: paths);
    final marked = NightReport.parse(sampleCsv(),
        clipPaths: paths, labels: {'clip_01_235530.wav': 'not_snoring'});
    // The clip at 23:55:30 sits in the run of minutes 5-7: all 45 go.
    expect(marked.notSnoringSnores, 45);
    expect(marked.snores, 15);
    expect(marked.bins[1].snores, 0);
    expect(marked.bins[6].snores, 15); // minute 30 is another run
    expect(marked.snoringMinutes, 1);
    expect(marked.score, lessThan(all.score));
    expect(marked.summaryStats()['snores_marked_not_snoring'], 45);
    // A clip with no snoring inside it takes nothing out.
    final none = NightReport.parse(sampleCsv(),
        clipPaths: paths, labels: {'clip_02_000105.wav': 'cough'});
    expect(none.snores, 60);
    expect(none.score, all.score);
    expect(none.coughClips, 1);
    expect(marked.noiseClips, 1); // 'not_snoring' from the first version
  });

  test('an empty or broken file gives an empty report', () {
    expect(NightReport.parse('').bins, isEmpty);
    expect(NightReport.parse('nonsense\n1,2,3\n').totalSeconds, 0);
  });

  test('a real night from the app', () {
    final file = File('test/fixtures/night_2026-12-01.csv');
    if (!file.existsSync()) return;
    final r = NightReport.parse(file.readAsStringSync());
    expect(r.snores, 1216);
    expect(r.bins.fold<int>(0, (a, b) => a + b.okSeconds), 25104);
    expect(r.hours.length, 8);
  });
}
