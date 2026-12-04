/// Turning the microphone's own levels into approximate real decibels.
///
/// The recorder measures loudness against the room (dB above the quiet
/// room), which needs no calibration. A phone's microphone gives levels in
/// its own units (dB full scale), so to say "about 45 dB" the app needs one
/// steady sound measured both by a sound level meter and by this phone. The
/// difference is the offset: real dB = microphone dB + offset.
library;

import 'dart:math' as math;

class Calibration {
  const Calibration(
      {required this.offsetDb, required this.meterDb, required this.measured});

  /// Real dB = microphone dBFS + [offsetDb].
  final double offsetDb;

  /// What the sound meter read, and when the phone measured the same sound.
  final double meterDb;
  final DateTime measured;

  Map<String, Object?> toJson() => {
        'offset_db': double.parse(offsetDb.toStringAsFixed(1)),
        'meter_db': meterDb,
        'measured': measured.toIso8601String(),
      };

  static Calibration? fromJson(Object? j) {
    if (j is! Map) return null;
    final o = j['offset_db'], m = j['meter_db'];
    final t = DateTime.tryParse('${j['measured']}');
    if (o is! num || m is! num || t == null) return null;
    return Calibration(
        offsetDb: o.toDouble(), meterDb: m.toDouble(), measured: t);
  }

  /// A sound meter reading the app accepts: a steady sound loud enough to
  /// stand clear of a quiet room, and not painfully loud.
  static const meterMin = 45.0, meterMax = 90.0;

  /// Frames must stay within this spread (dB) for the sound to be steady.
  static const steadySpreadDb = 4.0;

  /// The level of a run of short frames, each given in dBFS, as one figure:
  /// the average of their energy, the way a sound meter averages.
  static double levelDbFs(List<double> frameDb) {
    if (frameDb.isEmpty) return double.negativeInfinity;
    final mean = frameDb
            .map((d) => math.pow(10, d / 10).toDouble())
            .reduce((a, b) => a + b) /
        frameDb.length;
    return 10 * math.log(mean) / math.ln10;
  }

  /// How unsteady the sound was: the spread between the quieter and the
  /// louder tenth of frames, in dB.
  static double spreadDb(List<double> frameDb) {
    if (frameDb.length < 10) return double.infinity;
    final s = [...frameDb]..sort();
    return s[(s.length * 0.9).floor()] - s[(s.length * 0.1).floor()];
  }
}

/// A night's levels in real decibels, when the phone is calibrated.
/// [floorDbFs] is the night's quiet room in microphone units.
class RealDb {
  const RealDb(this.room);

  /// The quiet room, in approximate real dB.
  final double room;

  static RealDb? of(double? floorDbFs, double? offsetDb) =>
      floorDbFs == null || offsetDb == null
          ? null
          : RealDb(floorDbFs + offsetDb);

  /// A level given as dB above the room, in approximate real dB.
  double at(double aboveRoom) => room + aboveRoom;
}
