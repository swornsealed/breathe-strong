import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';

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

  static Future<List<Night>> list() async {
    final nights = <Night>[];
    for (final entry in (await root()).listSync().whereType<Directory>()) {
      final night = load(entry);
      if (night != null) nights.add(night);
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

  static void delete(Night night) {
    if (night.dir.existsSync()) night.dir.deleteSync(recursive: true);
  }
}
