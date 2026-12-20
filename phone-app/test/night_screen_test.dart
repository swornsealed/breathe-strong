import 'dart:io';

import 'package:breathe_strong_recorder/analysis/night_report.dart';
import 'package:breathe_strong_recorder/analysis/sound_labels.dart';
import 'package:breathe_strong_recorder/bs_theme.dart';
import 'package:breathe_strong_recorder/main.dart';
import 'package:breathe_strong_recorder/night_analysis.dart';
import 'package:breathe_strong_recorder/storage/night_store.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Three hours from 23:00: loud snoring in the second hour, with one pause.
String csv({bool snoring = true}) {
  final b = StringBuffer('timestamp,elapsed_s,status,db_fs,db_rel_floor,'
      'peak_db_rel_floor,lf_db_rel_floor,lf_ratio,candidate_events,snores\n');
  final start = DateTime(2026, 12, 1, 23);
  String two(int n) => n.toString().padLeft(2, '0');
  for (var s = 0; s < 180 * 60; s++) {
    final t = start.add(Duration(seconds: s));
    final m = s ~/ 60;
    var snore = snoring && m >= 60 && m < 120 && s % 4 == 0;
    var peak = snore ? 20.0 : 1.0;
    if (snoring && s > 4000 && s < 4020) snore = false; // silence...
    if (snoring && s > 4000 && s < 4020) peak = 1.0;
    if (snoring && s == 4020) {
      snore = true; // ...then back, louder
      peak = 30.0;
    }
    b.writeln('${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)},$s,ok,-50.0,0.5,'
        '$peak,1.0,0.9,${snore ? 1 : 0},${snore ? 1 : 0}');
  }
  return b.toString();
}

void main() {
  final night = Night(Directory('/none/night'), {
    'started': '2026-12-01T23:00:00',
    'in_progress': false,
    'logged': 'sent',
    'stats': {'score': 22, 'recorded_minutes': 180},
  });

  Future<void> open(WidgetTester t, Widget home) async {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    for (final c in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global']) {
      binding.defaultBinaryMessenger
          .setMockMethodCallHandler(MethodChannel(c), (c) async => null);
    }
    t.view.physicalSize = const Size(390 * 2, 3200 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: BS.theme(), home: home));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    // The audio plugin has no implementation off a phone; any other
    // exception (a layout overflow, say) is a real failure.
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      if (e is! MissingPluginException) throw e;
    }
  }

  testWidgets('a night reads as a story, with detail folded away', (t) async {
    final report = NightReport.parse(csv(), clipPaths: [
      for (final c in ['000510', '001500', '002500', '003500', '004500'])
        '/none/night/clip_01_$c.wav'
    ]);
    await open(t, NightScreen(night: night, report: report));

    expect(find.text('${report.score}'), findsOneWidget);
    expect(find.text('Moderate snoring'), findsOneWidget);
    expect(find.text('Snoring detected in 60 of 180 recorded minutes.'), findsOneWidget);
    expect(find.textContaining('Worst between 00:0'), findsOneWidget);
    expect(find.textContaining('Longest quiet spell: 1 h'), findsOneWidget);
    expect(find.text('How loud'), findsOneWidget);
    expect(find.text('Quiet'), findsOneWidget);
    expect(find.text('Very loud'), findsOneWidget);
    expect(find.text('Through the night'), findsOneWidget);
    expect(find.text('Once, snoring stopped and restarted loudly'),
        findsOneWidget);
    expect(find.textContaining('A phone cannot tell whether breathing'),
        findsOneWidget);
    expect(find.textContaining('dB louder'),
        findsOneWidget);
    expect(find.text('Your quiet room'), findsNothing); // folded away
    expect(find.text('In your Breathe Strong log'), findsOneWidget);

    // Only the worst clips at first; the rest on request.
    expect(find.text('Saved clips: the worst of the night'), findsOneWidget);
    expect(find.text('Not snoring?'), findsNWidgets(3));
    await t.tap(find.text('Show all 5 clips'));
    await t.pump();
    expect(find.text('Not snoring?'), findsNWidgets(5));

    // Say one wasn't snoring, pick what it was, save, and take it back.
    await t.tap(find.text('Not snoring?').first);
    await t.pump();
    expect(find.text('Other noise (door, movement)'), findsWidgets);
    expect(find.text('Labels changed, not saved yet.'), findsOneWidget);
    await t.tap(find.byType(DropdownButton<SoundLabel>));
    await t.pumpAndSettle();
    await t.tap(find.text('Snoring and coughing').last);
    await t.pumpAndSettle();
    expect(
        t.widget<DropdownButton<SoundLabel>>(
                find.byType(DropdownButton<SoundLabel>))
            .value,
        SoundLabel.mixed);
    await t.tap(find.text('Save and update score'));
    await t.pump();
    expect(find.text('Labels changed, not saved yet.'), findsNothing);
    expect(find.text('1 of 5 clips marked as not snoring.'), findsOneWidget);
    await t.tap(find.text('Snoring after all'));
    await t.pump();
    expect(find.text('Not snoring?'), findsNWidgets(5));
    expect(find.text('Labels changed, not saved yet.'), findsOneWidget);

    // The table and export are folded away until asked for.
    expect(find.text('Hour by hour'), findsNothing);
    expect(find.text('Share the data'), findsNothing);
    await t.tap(find.text('More detail'));
    await t.pumpAndSettle();
    expect(find.text('Hour by hour'), findsOneWidget);
    expect(find.text('Share the data'), findsOneWidget);
  });

  testWidgets('a quiet night says so and shows nothing alarming', (t) async {
    await open(t,
        NightScreen(night: night, report: NightReport.parse(csv(snoring: false))));
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Quiet night'), findsOneWidget);
    expect(find.text('No snoring flagged in 3 h.'), findsOneWidget);
    expect(find.textContaining('possible pause'), findsNothing);
    expect(find.textContaining('Saved clips'), findsNothing);
  });

  testWidgets('the Sleep screen shows a trend once there are nights', (t) async {
    Night n(int day, int score) => Night(Directory('/none/$day'), {
          'started': DateTime(2026, 12, day, 23).toIso8601String(),
          'in_progress': false,
          'stats': {
            'score': score,
            'recorded_minutes': 420,
            'possible_pauses': day <= 3 ? 2 : 0,
            'label': scoreLabel(score),
            'hours': [
              {'hour': 23, 'minutes': 60, 'load': 20},
              {'hour': 0, 'minutes': 60, 'load': 30},
              {'hour': 3, 'minutes': 60, 'load': 120},
            ],
          },
        });
    await open(
        t,
        NightsScreen(
            nights: [for (var d = 8; d >= 1; d--) n(d, 20 + d * 2)]));
    expect(find.text('Your trend'), findsOneWidget);
    // Days 1 to 3 had the stop-and-restart pattern, but only day 2 and 3 are
    // among the last seven nights: no warning yet.
    expect(find.text('Worth telling your GP'), findsNothing);
    expect(find.byIcon(Icons.warning_amber_rounded), findsNWidgets(3));
    expect(find.text('Your last 8 nights'), findsOneWidget);
    expect(find.text('Building your baseline: 8 of 10 nights.'),
        findsOneWidget);
    expect(find.text('Your usual night'), findsOneWidget);
    expect(find.text('Usually worst around 3 am.'), findsOneWidget);

  });

  testWidgets('with no nights the Sleep screen stays simple', (t) async {
    await open(t, const NightsScreen(nights: []));
    expect(find.text('Your trend'), findsNothing);
    expect(find.text('Your usual night'), findsNothing);
    expect(find.text('No nights recorded yet.'), findsOneWidget);
  });

  testWidgets('a playing clip shows how far through it is', (t) async {
    final player = AudioPlayer();
    await t.pumpWidget(MaterialApp(
        theme: BS.theme(),
        home: Scaffold(body: ClipPlayBar(player: player))));
    t.takeException(); // no audio plugin off a phone
    // Before the player reports anything: the start of a ten-second clip.
    expect(find.text('0:00 / 0:10'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
        t.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
            .value,
        0);
  });

  testWidgets('the playing bar has a switch between speaker and earpiece',
      (t) async {
    final player = AudioPlayer();
    var speaker = true, taps = 0;
    Future<void> show() => t.pumpWidget(MaterialApp(
        theme: BS.theme(),
        home: Scaffold(
            body: ClipPlayBar(
                player: player,
                speakerOn: speaker,
                onSwitch: () {
                  speaker = !speaker;
                  taps++;
                }))));
    await show();
    t.takeException(); // no audio plugin off a phone
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    expect(find.byTooltip('Playing through the speaker. Tap for the earpiece'),
        findsOneWidget);
    await t.tap(find.byIcon(Icons.volume_up));
    expect(taps, 1);
    await show();
    expect(find.byIcon(Icons.phone_in_talk), findsOneWidget);
    expect(find.byTooltip('Playing through the earpiece. Tap for the speaker'),
        findsOneWidget);
  });
}
