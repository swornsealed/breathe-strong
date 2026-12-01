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
