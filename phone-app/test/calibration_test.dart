import 'package:breathe_strong_recorder/analysis/calibration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a steady level averages to itself', () {
    expect(Calibration.levelDbFs(List.filled(200, -40.0)), closeTo(-40, 1e-9));
    expect(Calibration.spreadDb(List.filled(200, -40.0)), 0);
  });

  test('levels are averaged as energy, the way a meter does', () {
    // Half the frames 10 dB louder: energy mean is 5.5x the quiet level.
    final frames = [...List.filled(100, -50.0), ...List.filled(100, -40.0)];
    expect(Calibration.levelDbFs(frames), closeTo(-42.6, 0.05));
    expect(Calibration.spreadDb(frames), 10);
  });

  test('round-trips and converts a night to real decibels', () {
    final c = Calibration(
        offsetDb: 95.04, meterDb: 55, measured: DateTime(2026, 12, 4, 21));
    final back = Calibration.fromJson(c.toJson())!;
    expect(back.offsetDb, 95.0);
    expect(back.meterDb, 55);
    expect(Calibration.fromJson({'offset_db': 'x'}), isNull);

    final real = RealDb.of(-62, back.offsetDb)!;
    expect(real.room, 33);
    expect(real.at(8), 41); // where a snore starts to count
    expect(RealDb.of(null, 95), isNull);
    expect(RealDb.of(-62, null), isNull);
  });
}
