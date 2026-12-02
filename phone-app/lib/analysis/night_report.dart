/// Reads a finished night's CSV into the shapes the analysis screen draws:
/// five-minute bins across the night, an hour-by-hour table, snoring
/// stretches, and where each saved clip sits on the timeline.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'clip_pool.dart';

class TimeBin {
  TimeBin(this.startElapsed);

  /// Seconds since Start night at the left edge of the bin.
  final int startElapsed;
  int okSeconds = 0;
  int snores = 0;
  int loudSounds = 0;
  final Set<int> _snoreMinutes = {};

  /// Loudest 50 ms in the bin, dB above the room. Null when nothing was
  /// measured (settling, a muted mic or a gap).
  double? peakDb;

  int get snoringMinutes => _snoreMinutes.length;
}

class HourRow {
  HourRow(this.hourStart);
  final DateTime hourStart;
  int okSeconds = 0;
  int snores = 0;
  final Set<int> _snoreMinutes = {};
  int get snoringMinutes => _snoreMinutes.length;
}

/// A run of minutes that each contained a flagged snore.
class Stretch {
  Stretch(this.startElapsed, this.minutes, this.snores);
  final int startElapsed;
  final int minutes;
  final int snores;
}

class ClipMark {
  ClipMark(this.path, this.name, this.elapsed);
  final String path;
  final String name;

  /// Seconds since Start night at the start of the ten-second clip.
  final int elapsed;

  /// Loudest snore of the run the clip came from, dB above the room.
  double? peakDb;

  /// Length and size of that run, when the night recorded them.
  int? runSeconds;
  int? snores;

  /// Why this is one of the night's worst, if it is: 'loudest', 'longest'.
  final List<String> worstFor = [];
  bool get worst => worstFor.isNotEmpty;
}

class NightReport {
  NightReport._(this.start, this.totalSeconds, this.binSeconds);

  final DateTime start;
  final int totalSeconds;
  final int binSeconds;
  final List<TimeBin> bins = [];
  final List<HourRow> hours = [];
  final List<Stretch> stretches = [];
  final List<ClipMark> clips = [];
  int snores = 0;

  /// Flagged snores in each minute of the night.
  final List<int> minuteSnores = [];

  /// Loudest sound in each minute, dB above the room (0 when unmeasured).
  final List<double> minutePeak = [];

  /// A gentle running average, so a chart shows the shape of the night and
  /// not every jolt. [sigma] is the width of the averaging, in minutes.
  static List<double> smooth(List<num> values, double sigma) {
    if (values.isEmpty || sigma <= 0) return [for (final v in values) v * 1.0];
    final reach = (sigma * 3).ceil();
    final w = [
      for (var k = -reach; k <= reach; k++) math.exp(-k * k / (2 * sigma * sigma))
    ];
    return [
      for (var i = 0; i < values.length; i++)
        () {
          var sum = 0.0, weight = 0.0;
          for (var k = -reach; k <= reach; k++) {
            final j = i + k;
            if (j < 0 || j >= values.length) continue;
            sum += values[j] * w[k + reach];
            weight += w[k + reach];
          }
          return weight == 0 ? 0.0 : sum / weight;
        }()
    ];
  }

  /// Snores per minute through the night, averaged over about ten minutes.
  late final List<double> snoreRate = smooth(minuteSnores, 4);

  /// Loudness through the night, averaged the same way.
  late final List<double> loudness = smooth(minutePeak, 4);

  DateTime timeAt(int elapsed) => start.add(Duration(seconds: elapsed));

  int get maxBinSnores =>
      bins.fold(0, (m, b) => b.snores > m ? b.snores : m);

  double get maxPeakDb =>
      bins.fold(0.0, (m, b) => (b.peakDb ?? 0) > m ? b.peakDb! : m);

  Stretch? get longestStretch => stretches.isEmpty
      ? null
      : stretches.reduce((a, b) => b.minutes > a.minutes ? b : a);

  int binIndexAt(int elapsed) =>
      (elapsed ~/ binSeconds).clamp(0, bins.isEmpty ? 0 : bins.length - 1);

  /// The saved clip closest to [elapsed], if one starts within [within] seconds.
  ClipMark? nearestClip(int elapsed, {int within = 300}) {
    ClipMark? best;
    for (final c in clips) {
      final d = (c.elapsed - elapsed).abs();
      if (d <= within && (best == null || d < (best.elapsed - elapsed).abs())) {
        best = c;
      }
    }
    return best;
  }

  static DateTime? _parseStamp(String s) {
    // "2026-12-01 23:19:11", local time.
    final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)$').firstMatch(s);
    if (m == null) return null;
    final n = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
    return DateTime(n[0], n[1], n[2], n[3], n[4], n[5]);
  }

  /// [csv] is the text of night.csv. [clipPaths] are the clip files of the
  /// same night, named `clip_NN_HHMMSS.wav` after the clip's start time.
  static NightReport parse(String csv,
      {List<String> clipPaths = const [],
      String? clipIndex,
      int binSeconds = 300}) {
    final lines = csv.split('\n');
    final header = lines.isEmpty ? <String>[] : lines.first.trim().split(',');
    int col(String name) => header.indexOf(name);
    final iTime = col('timestamp'),
        iElapsed = col('elapsed_s'),
        iStatus = col('status'),
        iPeak = col('peak_db_rel_floor'),
        iLoud = col('candidate_events'),
        iSnores = col('snores');

    DateTime? start;
    var total = 0;
    final rows = <List<String>>[];
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final f = line.split(',');
      if (f.length < header.length || iElapsed < 0) continue;
      final elapsed = int.tryParse(f[iElapsed]);
      if (elapsed == null) continue;
      start ??= _parseStamp(f[iTime])?.subtract(Duration(seconds: elapsed));
      if (elapsed + 1 > total) total = elapsed + 1;
      rows.add(f);
    }

    final report = NightReport._(start ?? DateTime(2000), total, binSeconds);
    if (total == 0) return report;
    for (var s = 0; s < total; s += binSeconds) {
      report.bins.add(TimeBin(s));
    }
    final hourByKey = <int, HourRow>{};
    final minutes = (total / 60).ceil();
    report.minuteSnores.addAll(List.filled(minutes, 0));
    report.minutePeak.addAll(List.filled(minutes, 0.0));
    final secondPeak = List<double>.filled(total, 0.0);
    final snoresByMinute = <int, int>{};

    for (final f in rows) {
      final elapsed = int.parse(f[iElapsed]);
      if (iStatus >= 0 && f[iStatus] != 'ok') continue;
      final bin = report.bins[elapsed ~/ binSeconds];
      final snores = iSnores >= 0 ? int.tryParse(f[iSnores]) ?? 0 : 0;
      final peak = iPeak >= 0 ? double.tryParse(f[iPeak]) : null;
      bin.okSeconds++;
      bin.snores += snores;
      bin.loudSounds += iLoud >= 0 ? int.tryParse(f[iLoud]) ?? 0 : 0;
      if (peak != null && (bin.peakDb == null || peak > bin.peakDb!)) {
        bin.peakDb = peak;
      }
      if (peak != null && peak > 0) {
        secondPeak[elapsed] = peak;
        if (peak > report.minutePeak[elapsed ~/ 60]) {
          report.minutePeak[elapsed ~/ 60] = peak;
        }
      }
      report.minuteSnores[elapsed ~/ 60] += snores;

      final t = report.timeAt(elapsed);
      final hourStart = DateTime(t.year, t.month, t.day, t.hour);
      final hour = hourByKey.putIfAbsent(
          hourStart.millisecondsSinceEpoch, () => HourRow(hourStart));
      hour.okSeconds++;
      hour.snores += snores;
      if (snores > 0) {
        final minute = elapsed ~/ 60;
        bin._snoreMinutes.add(minute);
        hour._snoreMinutes.add(minute);
        snoresByMinute[minute] = (snoresByMinute[minute] ?? 0) + snores;
        report.snores += snores;
      }
    }
    report.hours.addAll(hourByKey.values.toList()
      ..sort((a, b) => a.hourStart.compareTo(b.hourStart)));

    // Stretches: consecutive minutes with snoring, allowing one quiet minute.
    final snoreMins = snoresByMinute.keys.toList()..sort();
    var i = 0;
    while (i < snoreMins.length) {
      var j = i;
      var count = snoresByMinute[snoreMins[i]]!;
      while (j + 1 < snoreMins.length && snoreMins[j + 1] - snoreMins[j] <= 2) {
        j++;
        count += snoresByMinute[snoreMins[j]]!;
      }
      report.stretches.add(
          Stretch(snoreMins[i] * 60, snoreMins[j] - snoreMins[i] + 1, count));
      i = j + 1;
    }

    for (final path in clipPaths) {
      final name = path.split('/').last;
      final m = RegExp(r'_(\d\d)(\d\d)(\d\d)\.wav$').firstMatch(name);
      if (m == null) continue;
      final s = report.start;
      var t = DateTime(s.year, s.month, s.day, int.parse(m.group(1)!),
          int.parse(m.group(2)!), int.parse(m.group(3)!));
      // A clock time earlier than the start belongs to the next morning.
      if (t.isBefore(s.subtract(const Duration(minutes: 1)))) {
        t = t.add(const Duration(days: 1));
      }
      report.clips.add(ClipMark(path, name, t.difference(s).inSeconds));
    }
    report.clips.sort((a, b) => a.elapsed.compareTo(b.elapsed));

    // What each clip is. Newer nights carry an index written as they were
    // recorded; for older ones the loudness is read back from the CSV.
    final indexed = <String, ClipEntry>{};
    if (clipIndex != null) {
      try {
        final list = (jsonDecode(clipIndex) as Map)['clips'] as List;
        for (final j in list) {
          final e = ClipEntry.fromJson(j);
          if (e != null) indexed[e.file] = e;
        }
      } catch (_) {}
    }
    for (final c in report.clips) {
      final e = indexed[c.name];
      if (e != null) {
        c.peakDb = e.peakDb;
        c.runSeconds = e.runSeconds;
        c.snores = e.snores;
      } else {
        var peak = 0.0;
        for (var t = math.max(0, c.elapsed);
            t < math.min(total, c.elapsed + 10);
            t++) {
          if (secondPeak[t] > peak) peak = secondPeak[t];
        }
        c.peakDb = peak;
      }
    }
    List<ClipMark> top(num Function(ClipMark) by) =>
        ([...report.clips]..sort((a, b) => by(b).compareTo(by(a))))
            .take(ClipPool.worstOfEach)
            .toList();
    // With only a handful of clips there is no "worst" to single out.
    if (report.clips.length > ClipPool.worstOfEach) {
      for (final c in top((c) => c.peakDb ?? 0)) {
        c.worstFor.add('loudest');
      }
      if (report.clips.every((c) => c.runSeconds != null)) {
        for (final c in top((c) => c.runSeconds!)) {
          c.worstFor.add('longest');
        }
      }
    }
    return report;
  }
}
