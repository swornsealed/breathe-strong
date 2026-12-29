/// Reads a finished night's CSV into the shapes the analysis screen draws:
/// five-minute bins across the night, an hour-by-hour table, snoring
/// stretches, and where each saved clip sits on the timeline.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'clip_pool.dart';
import 'pause_rule.dart';
import 'sound_labels.dart';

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

/// A moment where snoring stopped for a while and came back with a louder
/// sound. A pattern worth mentioning to a doctor if it is frequent; never a
/// measurement of breathing.
class Pause {
  Pause(this.elapsed, this.seconds, {this.usualDb = 0, this.restartDb = 0});

  /// The last sound before the silence, in seconds since Start night.
  final int elapsed;

  /// From that sound to the one that ended the silence.
  final int seconds;

  /// The usual snore before the silence and the sound that ended it, in dB
  /// above the room.
  final double usualDb;
  final double restartDb;

  /// When the silence ended.
  int get restartElapsed => elapsed + seconds;

  /// A recording of the end of the silence and the sound after it, on
  /// nights recorded since these were kept.
  ClipMark? clip;
}

/// How loud a minute's snoring was, in dB above the quiet room.
const lightBelowDb = 15.0;
const loudBelowDb = 25.0;

/// The words for a score. Used on every screen that shows one.
String scoreLabel(int score) => score < 5
    ? 'Quiet night'
    : score < 15
        ? 'Light snoring'
        : score < 30
            ? 'Moderate snoring'
            : 'Heavy snoring';

/// 0 (quiet) to 3 (heavy), for shading.
int scoreBand(int score) =>
    score < 5 ? 0 : score < 15 ? 1 : score < 30 ? 2 : 3;

class NightReport {
  NightReport._(this.start, this.totalSeconds, this.binSeconds);

  /// Which way of scoring this is. Version 2 counts loudness. Version 3
  /// leaves out runs whose clip the user marked as not snoring. Version 4
  /// reads the kind of sound (cough, choking, other noise) from the labels.
  static const scoreVersion = 4;

  /// Sounds in one run of snoring are never more than this far apart (the
  /// detector's longest gap between snores, plus a second for rounding).
  static const runGapSeconds = 11;

  /// Snores left out because the user marked their run's clip as not
  /// snoring (a door, a cough, someone moving about).
  int notSnoringSnores = 0;

  /// Clips the user labelled, by kind. A clip of snoring and coughing
  /// together counts as a cough.
  int coughClips = 0;
  int chokingClips = 0;
  int noiseClips = 0;

  /// Raised when the stop-and-restart rule changes, so the count each night
  /// keeps in its summary is worked out again. It does not touch the score.
  static const pauseVersion = 2;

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

  /// Whether anything was measured in each minute.
  final List<bool> minuteOk = [];

  /// The loudest flagged snore in each minute, dB above the room (0 = none).
  final List<double> minuteSnoreDb = [];

  final List<Pause> pauses = [];

  /// Minutes in which the room was louder than at the start (rain, a fan)
  /// and sounds were judged against that louder background. Snoring was
  /// still picked up, but quieter snoring may have been hidden.
  int get louderRoomMinutes => _louderRoom.length;
  final Set<int> _louderRoom = {};

  /// 0 quiet, 1 light, 2 loud, 3 very loud.
  int levelOf(int minute) {
    final db = minuteSnoreDb[minute];
    return db <= 0 ? 0 : db < lightBelowDb ? 1 : db < loudBelowDb ? 2 : 3;
  }

  int _count(bool Function(int minute) test) {
    var n = 0;
    for (var m = 0; m < minuteOk.length; m++) {
      if (minuteOk[m] && test(m)) n++;
    }
    return n;
  }

  late final int recordedMinutes = _count((_) => true);
  late final int lightMinutes = _count((m) => levelOf(m) == 1);
  late final int loudMinutes = _count((m) => levelOf(m) == 2);
  late final int veryLoudMinutes = _count((m) => levelOf(m) == 3);
  int get snoringMinutes => lightMinutes + loudMinutes + veryLoudMinutes;
  int get quietMinutes => recordedMinutes - snoringMinutes;

  /// 0 to 100. A minute of light snoring counts once, loud twice and very
  /// loud three times, against a whole night of very loud snoring as 100.
  late final int score = recordedMinutes == 0
      ? 0
      : (100 *
              (lightMinutes + 2 * loudMinutes + 3 * veryLoudMinutes) /
              (3 * recordedMinutes))
          .round();

  /// Minutes from the start of measuring to the first snoring; null if none.
  late final int? firstSnoreMinute = () {
    final first = minuteOk.indexOf(true);
    for (var m = math.max(0, first); m < minuteOk.length; m++) {
      if (minuteOk[m] && levelOf(m) > 0) return m - first;
    }
    return null;
  }();

  /// The longest spell with no snoring: (start minute, length in minutes).
  late final ({int start, int minutes}) longestQuiet = () {
    var bestStart = 0, best = 0, runStart = 0, run = 0;
    for (var m = 0; m < minuteOk.length; m++) {
      if (minuteOk[m] && levelOf(m) == 0) {
        if (run == 0) runStart = m;
        run++;
        if (run > best) {
          best = run;
          bestStart = runStart;
        }
      } else {
        run = 0;
      }
    }
    return (start: bestStart, minutes: best);
  }();

  /// The hour of the night that carried the most snoring, loudness counted:
  /// (start minute, minutes of snoring in it). Null on a quiet or short night.
  late final ({int start, int snoring})? worstHour = () {
    const span = 60;
    if (minuteOk.length < span + 30 || snoringMinutes < 5) return null;
    var load = 0, snoring = 0, best = -1, bestStart = 0, bestSnoring = 0;
    for (var m = 0; m < minuteOk.length; m++) {
      load += levelOf(m);
      if (levelOf(m) > 0) snoring++;
      if (m >= span) {
        load -= levelOf(m - span);
        if (levelOf(m - span) > 0) snoring--;
      }
      if (m >= span - 1 && load > best) {
        best = load;
        bestStart = m - span + 1;
        bestSnoring = snoring;
      }
    }
    return best <= 0 ? null : (start: bestStart, snoring: bestSnoring);
  }();

  /// Snoring by clock hour, for the pattern across nights: the hour, minutes
  /// measured in it, and its load (each minute 0 to 3 by loudness).
  late final List<Map<String, int>> hourLoads = () {
    final byHour = <int, List<int>>{};
    for (var m = 0; m < minuteOk.length; m++) {
      if (!minuteOk[m]) continue;
      final e = byHour.putIfAbsent(timeAt(m * 60).hour, () => [0, 0]);
      e[0]++;
      e[1] += levelOf(m);
    }
    return [
      for (final e in byHour.entries)
        {'hour': e.key, 'minutes': e.value[0], 'load': e.value[1]}
    ];
  }();

  /// The figures kept in a night's summary, so lists and trends never have
  /// to re-read the whole night.
  Map<String, Object?> summaryStats() => {
        'score': score,
        'label': scoreLabel(score),
        'recorded_minutes': recordedMinutes,
        'snoring_minutes': snoringMinutes,
        'light_minutes': lightMinutes,
        'loud_minutes': loudMinutes,
        'very_loud_minutes': veryLoudMinutes,
        'quiet_minutes': quietMinutes,
        'first_snore_minute': firstSnoreMinute,
        'longest_quiet_minutes': longestQuiet.minutes,
        'possible_pauses': pauses.length,
        'louder_room_minutes': louderRoomMinutes,
        'snores_marked_not_snoring': notSnoringSnores,
        'cough_clips': coughClips,
        'choking_clips': chokingClips,
        'noise_clips': noiseClips,
        'hours': hourLoads,
      };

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

  /// Steady snoring, then a real silence, then a sound clearly louder than
  /// the snoring before it. See [PauseRule].
  static List<Pause> _findPauses(
      List<bool> snore, List<double> peak, List<bool> ok) {
    final out = <Pause>[];
    final at = [for (var t = 0; t < snore.length; t++) if (snore[t]) t];
    var quiet = 0;
    for (var t = 0; t < peak.length; t++) {
      if (!ok[t]) {
        quiet = -1; // a hole in the recording is not a silence
        continue;
      }
      if (peak[t] < PauseRule.quietBelowDb) {
        if (quiet >= 0) quiet++;
        continue;
      }
      final q = quiet;
      quiet = 0;
      if (q < PauseRule.minQuiet) continue;
      final a = t - q - 1;
      if (a < 0 || !ok[a]) continue;
      final before = [
        for (final x in at)
          if (x <= a && a - x <= PauseRule.lookBack) x
      ];
      final restart =
          math.max(peak[t], t + 1 < peak.length && ok[t + 1] ? peak[t + 1] : 0.0);
      final usual = PauseRule.usualIfCounted(
          quiet: q,
          snoreSecs: before,
          snorePeaks: [for (final x in before) peak[x]],
          restartDb: restart,
          quietPeaks: peak.sublist(a + 1, t));
      if (usual != null) {
        out.add(Pause(a, t - a, usualDb: usual, restartDb: restart));
      }
    }
    return out;
  }

  static DateTime? _parseStamp(String s) {
    // "2026-12-01 23:19:11", local time.
    final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d):(\d\d)$').firstMatch(s);
    if (m == null) return null;
    final n = [for (var i = 1; i <= 6; i++) int.parse(m.group(i)!)];
    return DateTime(n[0], n[1], n[2], n[3], n[4], n[5]);
  }

  /// Seconds since [start] at which a clip named `..._HHMMSS.wav` begins.
  static int? _clipElapsed(String name, DateTime start) {
    final m = RegExp(r'_(\d\d)(\d\d)(\d\d)\.wav$').firstMatch(name);
    if (m == null) return null;
    final s = start;
    var t = DateTime(s.year, s.month, s.day, int.parse(m.group(1)!),
        int.parse(m.group(2)!), int.parse(m.group(3)!));
    // A clock time earlier than the start belongs to the next morning.
    if (t.isBefore(s.subtract(const Duration(minutes: 1)))) {
      t = t.add(const Duration(days: 1));
    }
    return t.difference(s).inSeconds;
  }

  /// The seconds of each run whose clip is in [notSnoring]: the snores
  /// inside the clip, and every snore joined to them by gaps no longer than
  /// [runGapSeconds].
  static List<bool> _runsOf(Iterable<String> notSnoring, DateTime start,
      List<bool> snoreAt, int clipSeconds) {
    final out = List<bool>.filled(snoreAt.length, false);
    void spread(int from, int step) {
      var last = from;
      for (var t = from + step;
          t >= 0 && t < snoreAt.length && (t - last).abs() <= runGapSeconds;
          t += step) {
        if (snoreAt[t]) {
          out[t] = true;
          last = t;
        }
      }
    }

    for (final name in notSnoring) {
      final e = _clipElapsed(name, start);
      if (e == null) continue;
      for (var t = math.max(0, e);
          t < math.min(snoreAt.length, e + clipSeconds);
          t++) {
        if (!snoreAt[t] || out[t]) continue;
        out[t] = true;
        spread(t, -1);
        spread(t, 1);
      }
    }
    return out;
  }

  /// [csv] is the text of night.csv. [clipPaths] are the clip files of the
  /// same night, named `clip_NN_HHMMSS.wav` after the clip's start time.
  /// [labels] says what the user heard in each clip (file name -> a
  /// [SoundLabel] key). The run of sounds behind any clip that isn't plain
  /// snoring is left out of every count and of the score. A stop-and-restart
  /// whose sound was other noise (a door) is not counted.
  static NightReport parse(String csv,
      {List<String> clipPaths = const [],
      String? clipIndex,
      Map<String, String> labels = const {},
      int binSeconds = 300}) {
    final kinds = {
      for (final e in labels.entries)
        if (SoundLabel.of(e.value) != null) e.key: SoundLabel.of(e.value)!
    };
    final notSnoring = {
      for (final e in kinds.entries)
        if (!e.value.countsAsSnoring && !e.key.startsWith('gasp_')) e.key
    };
    final lines = csv.split('\n');
    final header = lines.isEmpty ? <String>[] : lines.first.trim().split(',');
    int col(String name) => header.indexOf(name);
    final iTime = col('timestamp'),
        iElapsed = col('elapsed_s'),
        iStatus = col('status'),
        iPeak = col('peak_db_rel_floor'),
        iLoud = col('candidate_events'),
        iSnores = col('snores'),
        iShift = col('floor_shift_db');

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
    report.minuteOk.addAll(List.filled(minutes, false));
    report.minuteSnoreDb.addAll(List.filled(minutes, 0.0));
    final secondSnore = List<bool>.filled(total, false);
    report.minutePeak.addAll(List.filled(minutes, 0.0));
    final secondPeak = List<double>.filled(total, 0.0);
    final secondOk = List<bool>.filled(total, false);
    final snoresByMinute = <int, int>{};

    int rowSnores(List<String> f) =>
        iSnores >= 0 ? int.tryParse(f[iSnores]) ?? 0 : 0;
    bool rowOk(List<String> f) => iStatus < 0 || f[iStatus] == 'ok';
    var dropped = List<bool>.filled(total, false);
    if (notSnoring.isNotEmpty) {
      final snoreAt = List<bool>.filled(total, false);
      for (final f in rows) {
        if (rowOk(f) && rowSnores(f) > 0) snoreAt[int.parse(f[iElapsed])] = true;
      }
      dropped = _runsOf(notSnoring, report.start, snoreAt, 10);
    }

    for (final f in rows) {
      final elapsed = int.parse(f[iElapsed]);
      if (!rowOk(f)) continue;
      secondOk[elapsed] = true;
      if (iShift >= 0 && (double.tryParse(f[iShift]) ?? 0) > 0) {
        report._louderRoom.add(elapsed ~/ 60);
      }
      final bin = report.bins[elapsed ~/ binSeconds];
      var snores = rowSnores(f);
      if (dropped[elapsed]) {
        report.notSnoringSnores += snores;
        snores = 0;
      }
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
      report.minuteOk[elapsed ~/ 60] = true;
      if (snores > 0) {
        secondSnore[elapsed] = true;
        final db = math.max(peak ?? 0.0, 0.1);
        if (db > report.minuteSnoreDb[elapsed ~/ 60]) {
          report.minuteSnoreDb[elapsed ~/ 60] = db;
        }
      }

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

    final pauseClips = <ClipMark>[];
    for (final path in clipPaths) {
      final name = path.split('/').last;
      final at = _clipElapsed(name, report.start);
      if (at == null) continue;
      final mark = ClipMark(path, name, at);
      // Recordings of a silence ending are kept apart from the snoring clips.
      (name.startsWith('gasp_') ? pauseClips : report.clips).add(mark);
    }
    report.clips.sort((a, b) => a.elapsed.compareTo(b.elapsed));
    report.pauses.addAll(_findPauses(secondSnore, secondPeak, secondOk));
    for (final p in report.pauses) {
      for (final c in pauseClips) {
        // The ten seconds must contain the sound that ended the silence.
        if (c.elapsed <= p.restartElapsed && p.restartElapsed < c.elapsed + 10) {
          p.clip = c;
          break;
        }
      }
    }
    // A door, not him: the silence didn't end with a sound he made.
    report.pauses.removeWhere(
        (p) => p.clip != null && kinds[p.clip!.name] == SoundLabel.noise);
    final present = {
      for (final c in [...report.clips, ...pauseClips]) c.name
    };
    for (final e in kinds.entries) {
      if (!present.contains(e.key)) continue;
      switch (e.value) {
        case SoundLabel.cough || SoundLabel.mixed:
          report.coughClips++;
        case SoundLabel.choking:
          report.chokingClips++;
        case SoundLabel.noise:
          report.noiseClips++;
        case SoundLabel.snoring:
          break;
      }
    }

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
    // A clip marked as not snoring is never one of the worst snores.
    final snoring =
        report.clips.where((c) => !notSnoring.contains(c.name)).toList();
    List<ClipMark> top(num Function(ClipMark) by) =>
        ([...snoring]..sort((a, b) => by(b).compareTo(by(a))))
            .take(ClipPool.worstOfEach)
            .toList();
    // With only a handful of clips there is no "worst" to single out.
    if (snoring.length > ClipPool.worstOfEach) {
      for (final c in top((c) => c.peakDb ?? 0)) {
        c.worstFor.add('loudest');
      }
      if (snoring.every((c) => c.runSeconds != null)) {
        for (final c in top((c) => c.runSeconds!)) {
          c.worstFor.add('longest');
        }
      }
    }
    return report;
  }
}
