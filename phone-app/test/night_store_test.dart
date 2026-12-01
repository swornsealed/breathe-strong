import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
