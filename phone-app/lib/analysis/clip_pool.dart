/// One saved clip and the run of snoring it came from.
class ClipEntry {
  ClipEntry({
    required this.file,
    required this.startMs,
    required this.peakDb,
    required this.runSeconds,
    required this.snores,
  });

  /// File name inside the night's folder.
  final String file;
  final int startMs;

  /// Loudest snore of the run, dB above the room.
  final double peakDb;
  final int runSeconds;
  final int snores;

  Map<String, Object?> toJson({bool worst = false}) => {
        'file': file,
        'start': DateTime.fromMillisecondsSinceEpoch(startMs).toIso8601String(),
        'peak_db_above_floor': double.parse(peakDb.toStringAsFixed(1)),
        'run_seconds': runSeconds,
        'snores': snores,
        'worst': worst,
      };

  static ClipEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final start = DateTime.tryParse('${j['start']}');
    final file = j['file'];
    if (start == null || file is! String) return null;
    return ClipEntry(
      file: file,
      startMs: start.millisecondsSinceEpoch,
      peakDb: (j['peak_db_above_floor'] as num?)?.toDouble() ?? 0,
      runSeconds: (j['run_seconds'] as num?)?.round() ?? 0,
      snores: (j['snores'] as num?)?.round() ?? 0,
    );
  }
}

/// Keeps the clips worth listening to: the loudest runs of snoring and the
/// longest ones, never more than [max] in all. A night can have hundreds of
/// runs; each new one either earns a place or is dropped.
class ClipPool {
  ClipPool(this.max);

  final int max;
  final List<ClipEntry> entries = [];

  /// How many of each kind count as the night's worst.
  static const worstOfEach = 3;

  static List<ClipEntry> _ranked(
          List<ClipEntry> all, num Function(ClipEntry) by) =>
      [...all]..sort((a, b) {
          final c = by(b).compareTo(by(a));
          return c != 0 ? c : a.startMs.compareTo(b.startMs);
        });

  /// Half the places go to the loudest, half to the longest. A clip that is
  /// both frees a place, which goes to the next loudest, then next longest.
  static List<ClipEntry> select(List<ClipEntry> all, int max) {
    if (all.length <= max) return [...all];
    final loud = _ranked(all, (e) => e.peakDb);
    final long = _ranked(all, (e) => e.runSeconds);
    final keep = <ClipEntry>{};
    keep.addAll(loud.take((max + 1) ~/ 2));
    keep.addAll(long.take(max ~/ 2));
    for (var i = 0; keep.length < max && i < all.length; i++) {
      keep.add(loud[i]);
      if (keep.length < max) keep.add(long[i]);
    }
    return all.where(keep.contains).toList();
  }

  /// The few that stand out: the loudest and the longest of those kept.
  static Set<ClipEntry> worst(List<ClipEntry> kept) => {
        ..._ranked(kept, (e) => e.peakDb).take(worstOfEach),
        ..._ranked(kept, (e) => e.runSeconds).take(worstOfEach),
      };

  /// Adds a finished run's clip. Returns the clips that lost their place
  /// (possibly the new one), whose files should be deleted.
  List<ClipEntry> add(ClipEntry entry) {
    entries.add(entry);
    final keep = select(entries, max).toSet();
    final dropped = entries.where((e) => !keep.contains(e)).toList();
    entries.removeWhere(dropped.contains);
    return dropped;
  }

  List<Map<String, Object?>> toJson() {
    final w = worst(entries);
    final sorted = [...entries]..sort((a, b) => a.startMs.compareTo(b.startMs));
    return [for (final e in sorted) e.toJson(worst: w.contains(e))];
  }
}
