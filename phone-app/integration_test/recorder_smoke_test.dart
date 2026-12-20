// Runs on a real or emulated Android device: starts a night the way the app
// does, lets it record with the background service, ends it, and checks the
// files. The microphone and notification permissions must already be granted
// (the build workflow grants them with adb before this runs).
import 'dart:io';

import 'package:breathe_strong_recorder/analysis/night_analyzer.dart';
import 'package:breathe_strong_recorder/recorder/night_recorder.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a short night records to disk with the background service',
      (tester) async {
    NightRecorder.initForegroundService();
    final recorder = NightRecorder();

    await recorder.start();
    expect(recorder.isRunning, isTrue);
    if (Platform.isAndroid) {
      expect(await FlutterForegroundTask.isRunningService, isTrue,
          reason: 'the microphone foreground service should be running');
    }
    final dir = recorder.nightDir!;

    // Long enough to pass the settle and noise-floor steps and for the
    // delayed CSV rows to start arriving.
    await Future<void>.delayed(const Duration(seconds: 75));
    expect(recorder.isRunning, isTrue);

    final night = await recorder.stop();
    expect(night, isNotNull);
    expect(recorder.isRunning, isFalse);
    if (Platform.isAndroid) {
      expect(await FlutterForegroundTask.isRunningService, isFalse);
    }

    final lines = File('${dir.path}/night.csv').readAsLinesSync();
    expect(lines.first, SecondRow.csvHeader);
    // One row a second, give or take start-up.
    expect(lines.length, inInclusiveRange(60, 90));
    expect(night!.inProgress, isFalse);
    expect(night.summary['platform'], Platform.operatingSystem);

    final statuses = <String, int>{};
    final gapAt = <String>[];
    for (final line in lines.skip(1)) {
      final cells = line.split(',');
      final s = cells[2];
      statuses[s] = (statuses[s] ?? 0) + 1;
      if (s == 'gap') gapAt.add(cells[1]);
    }
    // ignore: avoid_print
    print('recorder smoke: ${lines.length - 1} rows, $statuses, '
        'floor ${night.summary['noise_floor_dbfs']}');
    // ignore: avoid_print
    print('recorder smoke: gap rows at seconds $gapAt');
    // The stream delivered audio nearly the whole time. An emulator's
    // microphone may be pure silence, which the app logs as "silenced".
    // The shared build machine's emulator stalls its virtual microphone for
    // a couple of seconds on about four runs in ten (always two "gap" rows),
    // which the app fills in exactly as it would on a phone. A stream that
    // has really died leaves far more than this.
    expect(statuses['gap'] ?? 0, lessThanOrEqualTo(4));
    expect((statuses['ok'] ?? 0) + (statuses['silenced'] ?? 0), greaterThan(30),
        reason: 'most of the night should be measured seconds');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
