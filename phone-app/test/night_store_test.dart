import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'night_report_test.dart' show sampleCsv;

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('night_2026-01-01_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('writes a valid 16 kHz mono 16-bit WAV', () {
    final file = File('${dir.path}/clip_01.wav');
    NightStore.writeWav(file, Int16List.fromList([0, 1, -1, 32767, -32768]), 16000);
    final bytes = file.readAsBytesSync();
    final data = ByteData.sublistView(bytes);
    expect(bytes.length, 44 + 10);
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 16)), 'WAVEfmt ');
    expect(data.getUint32(4, Endian.little), bytes.length - 8);
    expect(data.getUint16(22, Endian.little), 1);
    expect(data.getUint32(24, Endian.little), 16000);
    expect(data.getUint16(34, Endian.little), 16);
    expect(data.getUint32(40, Endian.little), 10);
    expect(data.getInt16(44 + 8, Endian.little), -32768);
  });

  test('summary round-trips and the zip holds csv, summary and clips', () {
    File('${dir.path}/night.csv').writeAsStringSync('timestamp\n');
    NightStore.writeWav(File('${dir.path}/clip_01.wav'), Int16List(16), 16000);
    NightStore.writeSummary(dir, {
      'started': '2026-01-01T23:00:00.000',
      'in_progress': false,
      'stats': {'score': 12, 'recorded_minutes': 420},
    });

    final night = NightStore.load(dir)!;
    expect(night.inProgress, isFalse);
    expect(night.stats['score'], 12);
    expect(night.started, DateTime(2026, 1, 1, 23));
    expect(night.clips.length, 1);

    final names = ZipDecoder()
        .decodeBytes(NightStore.zip(night))
        .files
        .map((f) => f.name.split('/').last)
        .toList();
    expect(names, ['clip_01.wav', 'night.csv', 'summary.json']);
  });

  test('rescoring with a clip marked not snoring lowers the saved score', () {
    File('${dir.path}/night.csv').writeAsStringSync(sampleCsv());
    NightStore.writeWav(
        File('${dir.path}/clip_01_235530.wav'), Int16List(16), 16000);
    NightStore.writeSummary(dir, {
      'started': '2026-12-01T23:50:00.000',
      'in_progress': false,
      'stats': {'score': 0},
    });
    var night = NightStore.load(dir)!;
    final full = NightStore.rescore(night)!.score;
    night.summary['logged'] = 'sent';
    NightStore.writeSummary(dir, night.summary);

    NightStore.writeFeedback(night, {'clip_01_235530.wav': 'not_snoring'});
    night = NightStore.load(dir)!;
    final lower = NightStore.rescore(night)!;
    expect(lower.score, lessThan(full));
    night = NightStore.load(dir)!;
    expect(night.stats['score'], lower.score);
    expect(night.stats['snores_marked_not_snoring'], 45);
    expect(night.summary['score_version'], NightReport.scoreVersion);
    // The log has the old score, so the night is due to be sent again.
    expect(night.summary['logged'], isNull);

    // Undoing the mark brings the score back.
    NightStore.writeFeedback(night, {});
    expect(NightStore.rescore(NightStore.load(dir)!)!.score, full);
  });

  test('a night that stopped without being ended is finished and scored', () {
    File('${dir.path}/night.csv').writeAsStringSync(sampleCsv());
    NightStore.writeSummary(dir, {
      'started': '2026-12-09T23:00:00.000',
      'ended': null,
      'in_progress': true,
      'stats': {},
    });
    var night = NightStore.load(dir)!;
    // Its data was written a moment ago: it may still be recording.
    expect(NightStore.closeAbandoned(night), isFalse);
    expect(NightStore.load(dir)!.inProgress, isTrue);

    // The night the recorder has open is never closed, however still.
    NightStore.recordingDir = dir.path;
    expect(
      NightStore.closeAbandoned(
        night,
        now: DateTime.now().add(const Duration(hours: 1)),
      ),
      isFalse,
    );
    NightStore.recordingDir = null;

    // Two minutes of nothing and no recorder: closed, no ten-minute wait.
    final later = DateTime.now().add(const Duration(minutes: 2));
    expect(NightStore.closeAbandoned(night, now: later), isTrue);
    night = NightStore.load(dir)!;
    expect(night.inProgress, isFalse);
    expect(night.summary['cut_short'], isTrue);
    expect(night.ended, isNotNull);
    expect(night.stats['score'], isA<int>());
    expect(night.summary['logged'], isNull);
    // Asking again changes nothing.
    expect(NightStore.closeAbandoned(night, now: later), isFalse);
  });

  group('recordings are kept for 90 days', () {

    late Directory dir;
    Night make(DateTime started, {bool inProgress = false}) {
      dir = Directory.systemTemp.createTempSync('bs_prune_');
      for (final name in [
        'clip_r001_231500.wav',
        'clip_r002_010203.wav',
        'gasp_040410.wav',
        'clips.json',
        'night.csv',
        'feedback.json',
      ]) {
        File('${dir.path}/$name').writeAsStringSync('x');
      }
      final summary = {
        'started': started.toIso8601String(),
        'in_progress': inProgress,
        'stats': {'score': 25, 'recorded_minutes': 420},
      };
      NightStore.writeSummary(dir, summary);
      return NightStore.load(dir)!;
    }

    List<String> left() =>
        dir.listSync().map((f) => f.uri.pathSegments.last).toList()..sort();
    final now = DateTime(2027, 3, 31, 9);
    tearDown(() => dir.deleteSync(recursive: true));

    test('a night under 90 days old keeps its recordings', () {
      final night = make(now.subtract(const Duration(days: 89)));
      expect(NightStore.clipsExpired(night, now: now), isFalse);
      expect(NightStore.pruneClips(night, now: now), 0);
      expect(night.clips.length, 3);
    });

    test('at 90 days the audio goes and the scores stay', () {
      final night = make(now.subtract(const Duration(days: 90)));
      expect(NightStore.clipsExpired(night, now: now), isTrue);
      expect(NightStore.pruneClips(night, now: now), 3);
      expect(left(), ['feedback.json', 'night.csv', 'summary.json']);
      expect(NightStore.load(dir)!.stats['score'], 25);
      // Asking again changes nothing.
      expect(NightStore.pruneClips(night, now: now), 0);
    });

    test('a night still being recorded is never touched', () {
      final night =
          make(now.subtract(const Duration(days: 200)), inProgress: true);
      expect(NightStore.pruneClips(night, now: now), 0);
      expect(night.clips.length, 3);
    });
  });
}
