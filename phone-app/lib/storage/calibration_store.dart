import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../analysis/calibration.dart';

/// Where the phone's calibration is kept, and the copy in memory.
class CalibrationStore {
  static Calibration? current;

  static Future<File> _file() async =>
      File('${(await getApplicationDocumentsDirectory()).path}/calibration.json');

  static Future<Calibration?> load() async {
    try {
      final f = await _file();
      current = f.existsSync()
          ? Calibration.fromJson(jsonDecode(f.readAsStringSync()))
          : null;
    } catch (_) {
      current = null;
    }
    return current;
  }

  static Future<void> save(Calibration? c) async {
    current = c;
    try {
      final f = await _file();
      if (c == null) {
        if (f.existsSync()) f.deleteSync();
      } else {
        f.writeAsStringSync(jsonEncode(c.toJson()), flush: true);
      }
    } catch (_) {}
  }
}
