import 'package:breathe_strong_recorder/analysis/clip_pool.dart';
import 'package:flutter_test/flutter_test.dart';

ClipEntry clip(int n, double peak, int seconds) => ClipEntry(
    file: 'clip_$n.wav',
    startMs: 1700000000000 + n * 600000,
    peakDb: peak,
    runSeconds: seconds,
    snores: seconds ~/ 4);

void main() {
  test('under the limit everything is kept', () {
    final pool = ClipPool(20);
    for (var i = 0; i < 20; i++) {
      expect(pool.add(clip(i, 10.0 + i, 30)), isEmpty);
    }
    expect(pool.entries.length, 20);
  });

  test('never more than the limit, however long the night', () {
    final pool = ClipPool(20);
    final deleted = <String>[];
    for (var i = 0; i < 400; i++) {
      deleted.addAll(pool
          .add(clip(i, 10 + (i * 37 % 29).toDouble(), 20 + (i * 53 % 600)))
          .map((e) => e.file));
      expect(pool.entries.length, lessThanOrEqualTo(20));
    }
    expect(pool.entries.length, 20);
    expect(deleted.length, 380);
    expect(deleted.toSet().intersection(pool.entries.map((e) => e.file).toSet()),
        isEmpty);
  });

  test('half the places go to the loudest, half to the longest', () {
    final pool = ClipPool(4);
    pool.add(clip(1, 40, 10)); // loud, short
    pool.add(clip(2, 38, 12)); // loud, short
    pool.add(clip(3, 12, 900)); // quiet, very long
    pool.add(clip(4, 11, 800)); // quiet, long
    final dropped = [
      ...pool.add(clip(5, 20, 60)), // middling on both: no place
      ...pool.add(clip(6, 15, 100)),
    ];
    expect(dropped.map((e) => e.file), ['clip_5.wav', 'clip_6.wav']);
    expect(pool.entries.map((e) => e.file).toSet(),
        {'clip_1.wav', 'clip_2.wav', 'clip_3.wav', 'clip_4.wav'});
    // A new loudest pushes out the weaker of the loud pair.
    expect(pool.add(clip(7, 45, 5)).single.file, 'clip_2.wav');
  });

  test('a clip that is both loudest and longest frees a place', () {
    final kept = ClipPool.select([
      clip(1, 40, 900),
      clip(2, 30, 50),
      clip(3, 20, 400),
      clip(4, 10, 20),
    ], 2);
    expect(kept.map((e) => e.file), ['clip_1.wav', 'clip_2.wav']);
  });

  test('the worst are the three loudest and the three longest', () {
    final all = [for (var i = 0; i < 10; i++) clip(i, 10.0 + i, 600 - i * 50)];
    final worst = ClipPool.worst(all).map((e) => e.file).toSet();
    expect(worst, {
      'clip_9.wav', 'clip_8.wav', 'clip_7.wav', // loudest
      'clip_0.wav', 'clip_1.wav', 'clip_2.wav', // longest
    });
  });

  test('the index is in time order, marks the worst and reads back', () {
    final pool = ClipPool(20);
    for (final i in [5, 2, 9, 0, 7]) {
      pool.add(clip(i, 10.0 + i, 100 + i));
    }
    final json = pool.toJson();
    expect(json.map((j) => j['file']),
        ['clip_0.wav', 'clip_2.wav', 'clip_5.wav', 'clip_7.wav', 'clip_9.wav']);
    expect(json.where((j) => j['worst'] == true).length, 3);
    final back = ClipEntry.fromJson(json.last)!;
    expect(back.file, 'clip_9.wav');
    expect(back.peakDb, 19.0);
    expect(back.runSeconds, 109);
    expect(ClipEntry.fromJson({'file': 'x.wav'}), isNull);
  });
}
