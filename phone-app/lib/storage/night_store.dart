import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

import '../analysis/night_report.dart';
import '../analysis/sound_labels.dart';

/// One recorded night on disk: `night.csv`, `summary.json`, `clip_NN.wav`.
class Night {
  Night(this.dir, this.summary);

  final Directory dir;
  final Map<String, dynamic> summary;

  String get id => dir.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
  File get csvFile => File('${dir.path}/night.csv');
  File get summaryFile => File('${dir.path}/summary.json');

  DateTime? get started => DateTime.tryParse('${summary['started']}');
  DateTime? get ended => DateTime.tryParse('${summary['ended']}');
  bool get inProgress => summary['in_progress'] == true;
  Map<String, dynamic> get stats =>
      (summary['stats'] as Map?)?.cast<String, dynamic>() ?? const {};

  List<File> get clips => dir.existsSync()
      ? (dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.wav'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path)))
      : [];
}

class NightStore {
  static Future<Directory> root() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/nights');
    await dir.create(recursive: true);
    return dir;
  }

  static Future<Directory> createNightDir(DateTime start) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final name = 'night_${start.year}-${two(start.month)}-${two(start.day)}'
        '_${two(start.hour)}${two(start.minute)}${two(start.second)}';
    final dir = Directory('${(await root()).path}/$name');
    await dir.create(recursive: true);
    return dir;
  }

  /// Recordings are kept this long. After that the audio of a night is
  /// removed from the phone; its scores, timeline and summary stay, so the
  /// trend and the calendar lose nothing.
  static const clipDays = 90;

  /// True once a night is old enough for its recordings to have gone.
  static bool clipsExpired(Night night, {DateTime? now}) {
    final s = night.started;
    return s != null &&
        (now ?? DateTime.now()).difference(s).inDays >= clipDays;
  }

  /// Removes the audio of nights older than [clipDays]: every clip and the
  /// index that describes them. Returns how many files went. A night still
  /// being recorded is never touched.
  static int pruneClips(Night night, {DateTime? now}) {
    if (night.inProgress || !clipsExpired(night, now: now)) return 0;
    var gone = 0;
    for (final f in night.clips) {
      try {
        f.deleteSync();
        gone++;
      } catch (_) {}
    }
    try {
      final index = File('${night.dir.path}/clips.json');
      if (index.existsSync()) index.deleteSync();
    } catch (_) {}
    return gone;
  }

  static Future<List<Night>> list() async {
    final nights = <Night>[];
    for (final entry in (await root()).listSync().whereType<Directory>()) {
      final night = load(entry);
      if (night != null) {
        pruneClips(night);
        nights.add(night);
      }
    }
    nights.sort((a, b) => b.id.compareTo(a.id));
    return nights;
  }

  static Night? load(Directory dir) {
    final file = File('${dir.path}/summary.json');
    if (!file.existsSync()) return null;
    try {
      return Night(dir, jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
    } catch (_) {
      return Night(dir, {'in_progress': true});
    }
  }

  static void writeSummary(Directory dir, Map<String, Object?> summary) {
    // Write then rename so a crash never leaves a half-written summary.
    final tmp = File('${dir.path}/summary.json.tmp');
    tmp.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(summary),
        flush: true);
    tmp.renameSync('${dir.path}/summary.json');
  }

  static void writeWav(File file, Int16List samples, int sampleRate) {
    final dataBytes = samples.length * 2;
    final header = ByteData(44);
    void tag(int offset, String s) {
      for (var i = 0; i < 4; i++) {
        header.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    header.setUint32(4, 36 + dataBytes, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little); // PCM
    header.setUint16(22, 1, Endian.little); // mono
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    header.setUint32(40, dataBytes, Endian.little);

    final body = ByteData(dataBytes);
    for (var i = 0; i < samples.length; i++) {
      body.setInt16(i * 2, samples[i], Endian.little);
    }
    final out = BytesBuilder(copy: false)
      ..add(header.buffer.asUint8List())
      ..add(body.buffer.asUint8List());
    file.writeAsBytesSync(out.takeBytes(), flush: true);
  }

  /// CSV, summary and clips of one night as a single zip.
  static Uint8List zip(Night night) {
    final archive = Archive();
    final files = night.dir.listSync().whereType<File>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      if (name.endsWith('.tmp')) continue;
      final bytes = file.readAsBytesSync();
      archive.addFile(ArchiveFile('${night.id}/$name', bytes.length, bytes));
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static String? _read(Night night, String name) {
    final f = File('${night.dir.path}/$name');
    try {
      return f.existsSync() ? f.readAsStringSync() : null;
    } catch (_) {
      return null;
    }
  }

  /// The whole night read back from its files. Null if there is no data.
  static NightReport? readReport(Night night) {
    final csv = _read(night, 'night.csv');
    if (csv == null) return null;
    return NightReport.parse(csv,
        clipPaths: night.clips.map((f) => f.path).toList(),
        clipIndex: _read(night, 'clips.json'),
        labels: readFeedback(night));
  }

  /// The phone's suggestion for each clip, by file name, once worked out.
  /// Null when the clips have not been through the classifier yet.
  static Map<String, Suggestion?>? readSuggestions(Night night) {
    try {
      final text = _read(night, 'suggestions.json');
      if (text == null) return null;
      return (jsonDecode(text) as Map)
          .map((k, v) => MapEntry('$k', Suggestion.fromJson(v)));
    } catch (_) {
      return null;
    }
  }

  static void writeSuggestions(Night night, Map<String, Suggestion?> s) {
    try {
      File('${night.dir.path}/suggestions.json').writeAsStringSync(
          const JsonEncoder.withIndent('  ')
              .convert({for (final e in s.entries) e.key: e.value?.toJson()}),
          flush: true);
    } catch (_) {}
  }

  /// Works the night's score out again from its data and the clips marked
  /// as not snoring, and saves it. Returns the new report, or null if the
  /// night can't be read. If the score changed, the night is no longer
  /// marked as logged, so the corrected score is sent to the log again.
  static NightReport? rescore(Night night) {
    if (night.inProgress) return null;
    final report = readReport(night);
    if (report == null || report.recordedMinutes == 0) return null;
    _apply(night, report);
    try {
      writeSummary(night.dir, night.summary);
    } catch (_) {}
    return report;
  }

  static void _apply(Night night, NightReport report) {
    final before = night.stats['score'];
    final coverageChanged = night.stats['loud_minutes'] != report.loudMinutes ||
        night.stats['very_loud_minutes'] != report.veryLoudMinutes ||
        night.stats['recorded_minutes'] != report.recordedMinutes;
    night.summary['stats'] = Map<String, dynamic>.from(night.stats)
      ..addAll(report.summaryStats());
    night.summary['score_version'] = NightReport.scoreVersion;
    night.summary['pause_version'] = NightReport.pauseVersion;
    if (before != report.score ||
        (coverageChanged && night.summary['logged'] == 'sent')) {
      night.summary.remove('logged');
    }
  }

  /// Brings a night's summary up to the current way of scoring, from its own
  /// per-second data. Returns true if anything changed. A night that changes
  /// is sent to the log again, so the log shows the same score as the app.
  /// Recounts a night's stop-and-restart moments under the current rule.
  /// The score is untouched, so the night is not sent to the log again.
  static bool _upgradePauses(Night night) {
    if (night.summary['pause_version'] == NightReport.pauseVersion) {
      return false;
    }
    if (night.inProgress || !night.csvFile.existsSync()) return false;
    final report = readReport(night);
    if (report == null) return false;
    night.summary['stats'] = Map<String, dynamic>.from(night.stats)
      ..['possible_pauses'] = report.pauses.length;
    night.summary['pause_version'] = NightReport.pauseVersion;
    try {
      writeSummary(night.dir, night.summary);
    } catch (_) {
      return false;
    }
    return true;
  }

  /// A night whose recording stopped without being ended (the phone ran
  /// flat, or the app was closed overnight) is finished here from the data
  /// it did save, so it gets a score and reaches the log like any night.
  /// Left alone while it is the night being recorded. Any other unfinished
  /// night is closed as soon as its data has been still for a minute, so the
  /// morning after never shows a half-finished night (owner, Dec 2026: an
  /// alarm stopped a recording and the night sat unfinished for ten minutes).
  static bool closeAbandoned(Night night, {DateTime? now}) {
    if (!night.inProgress) return false;
    final csv = night.csvFile;
    if (!csv.existsSync()) return false;
    final last = csv.lastModifiedSync();
    if (_beingWritten(night, last, now)) return false;
    final report = readReport(night);
    if (report == null || report.recordedMinutes == 0) return false;
    _apply(night, report);
    night.summary['in_progress'] = false;
    night.summary['ended'] = last.toIso8601String();
    night.summary['cut_short'] = true;
    try {
      writeSummary(night.dir, night.summary);
    } catch (_) {
      return false;
    }
    return true;
  }

  /// The folder of the night the recorder is writing right now, if any. Set
  /// and cleared by the recorder.
  static String? recordingDir;

  /// Whether [night] may still be being written: it is the one the recorder
  /// has open, or its data changed within the last minute.
  static bool _beingWritten(Night night, DateTime lastWrite, [DateTime? now]) =>
      night.dir.path == recordingDir ||
      (now ?? DateTime.now()).difference(lastWrite).inSeconds < 60;

  static bool upgrade(Night night) {
    if (closeAbandoned(night)) return true;
    if (night.summary['score_version'] == NightReport.scoreVersion) {
      return _upgradePauses(night);
    }
    final csv = night.csvFile;
    if (!csv.existsSync()) return false;
    // Leave a night alone while it is still being written.
    if (night.inProgress && _beingWritten(night, csv.lastModifiedSync())) {
      return false;
    }
    final report = readReport(night);
    if (report == null || report.recordedMinutes == 0) return false;
    _apply(night, report);
    try {
      writeSummary(night.dir, night.summary);
    } catch (_) {
      return false;
    }
    return true;
  }

  /// What the user said about each clip after listening: file name -> a
  /// [SoundLabel] key ('cough', 'noise' and so on; the first version saved
  /// 'not_snoring'). Clips left alone are taken as snoring.
  static Map<String, String> readFeedback(Night night) {
    try {
      final text = _read(night, 'feedback.json');
      if (text == null) return {};
      return (jsonDecode(text) as Map)
          .map((k, v) => MapEntry('$k', '$v'));
    } catch (_) {
      return {};
    }
  }

  static void writeFeedback(Night night, Map<String, String> feedback) {
    try {
      File('${night.dir.path}/feedback.json').writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(feedback),
          flush: true);
    } catch (_) {}
  }

  static void delete(Night night) {
    if (night.dir.existsSync()) night.dir.deleteSync(recursive: true);
  }
}
