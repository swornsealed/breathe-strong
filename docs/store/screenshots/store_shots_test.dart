// Renders the recorder's own screens for the store listing at iPhone 6.9-inch size (1320 x 2868).
// Copy into phone-app/test/, then:  NIGHT=<a recorded night's folder> OUT=<folder> flutter test test/store_shots_test.dart --update-goldens
// The night folder is a real recording and is not kept in the repository.
import 'dart:convert';
import 'dart:io';

import 'package:breathe_strong_recorder/analysis/clip_pool.dart';
import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:breathe_strong_recorder/bs_theme.dart';
import 'package:breathe_strong_recorder/main.dart';
import 'package:breathe_strong_recorder/night_analysis.dart';
import 'dart:math' as math;
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> fonts() async {
  Future<void> fam(String name, List<String> files) async {
    final l = FontLoader(name);
    for (final f in files) {
      l.addFont(Future.value(ByteData.view(File(f).readAsBytesSync().buffer)));
    }
    await l.load();
  }
  await fam('Barlow', ['Regular', 'Medium', 'SemiBold', 'Bold'].map((w) => 'assets/fonts/Barlow-$w.ttf').toList());
  await fam('Barlow Condensed', ['SemiBold', 'ExtraBold'].map((w) => 'assets/fonts/BarlowCondensed-$w.ttf').toList());
  await fam('MaterialIcons', ['/opt/tc/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
}

void main() {
  final out = Platform.environment['OUT']!;
  final real = NightStore.load(Directory(Platform.environment['NIGHT']!))!;
  final csv = real.csvFile.readAsStringSync();

  // What the new rule would have kept from this night: rebuild the runs of
  // snoring from the per-second log (snores no more than 10 s apart).
  final pool = ClipPool(20);
  final lines = csv.split('\n').skip(1).where((l) => l.trim().isNotEmpty).map((l) => l.split(',')).toList();
  final start = DateTime.parse(lines.first[0].replaceFirst(' ', 'T'));
  int? runStart; var last = 0, snores = 0; var peak = 0.0; var id = 0;
  void close() {
    if (runStart == null) return;
    id++;
    final t = start.add(Duration(seconds: last - 8));
    String two(int n) => n.toString().padLeft(2, '0');
    pool.add(ClipEntry(file: 'clip_r${id.toString().padLeft(3, '0')}_${two(t.hour)}${two(t.minute)}${two(t.second)}.wav', startMs: t.millisecondsSinceEpoch, peakDb: peak, runSeconds: last - runStart! + 1, snores: snores));
    runStart = null; snores = 0; peak = 0;
  }
  for (final f in lines) {
    final e = int.parse(f[1]); final s = int.tryParse(f[9]) ?? 0;
    if (s == 0) { if (runStart != null && e - last > 10) close(); continue; }
    runStart ??= e; last = e; snores += s; final p = double.tryParse(f[5]) ?? 0; if (p > peak) peak = p;
  }
  close();
  final index = jsonEncode({'clips': pool.toJson()});
  // ignore: avoid_print
  print('runs $id, kept ${pool.entries.length}, worst ${pool.toJson().where((j) => j['worst'] == true).map((j) => '${(j['start'] as String).substring(11, 16)} ${j['peak_db_above_floor']}dB ${j['run_seconds']}s').toList()}');

  NightReport newStyle() => NightReport.parse(csv, clipIndex: index, clipPaths: pool.entries.map((e) => '/n/${e.file}').toList());
  final realStats = newStyle().summaryStats();
  // Sixteen nights drifting down, each with an hour pattern shaped like the real one.
  final rnd = math.Random(4);
  Night n(int day, int score) {
    final d = DateTime(2026, 11, 15).add(Duration(days: day)); // 15 to 30 November: one full month on the calendar
    final hours = [for (final h in (realStats['hours'] as List).cast<Map<String, int>>()) {'hour': h['hour']!, 'minutes': h['minutes']!, 'load': (h['load']! * score / 25 * (0.7 + rnd.nextDouble() * 0.6)).round()}];
    return Night(Directory('/none/$day'), {'started': DateTime(d.year, d.month, d.day, 23, 10).toIso8601String(), 'in_progress': false, 'score_version': 2, 'stats': {'score': score, 'recorded_minutes': 420, 'label': scoreLabel(score), 'hours': hours}});
  }
  final scores = [38, 41, 35, 33, 36, 30, 34, 29, 31, 27, 30, 26, 24, 28, 23, 25];
  final nights = [for (var i = 0; i < scores.length; i++) n(i, scores[i])].reversed.toList();
  Future<void> open(WidgetTester t, Widget home, double h) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    for (final c in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(c), (c) async => null);
    }
    await fonts();
    t.view.physicalSize = Size(440 * 3, h * 3); t.view.devicePixelRatio = 3; // iPhone 6.9-inch: 1320 x 2868
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: BS.theme(), home: home));
    await t.pump(); await t.pump(const Duration(milliseconds: 300));
  }
  Future<void> snap(String name) => expectLater(find.byType(MaterialApp), matchesGoldenFile('$out/$name.png'));
  testWidgets('night', (t) async {
    await open(t, NightScreen(night: real, report: newStyle()), 956); await snap('night');
  });
  testWidgets('hub', (t) async {
    await open(t, NightsScreen(nights: nights), 956); await snap('trend');
  });
}
