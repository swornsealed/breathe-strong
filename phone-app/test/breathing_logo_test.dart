import 'dart:io';
import 'dart:ui' as ui;

import 'package:breathe_strong_recorder/breathing_logo.dart';
import 'package:breathe_strong_recorder/bs_theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host({bool still = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: const Scaffold(
          backgroundColor: BS.bg,
          body: Center(
            child: RepaintBoundary(
                key: Key('shot'), child: BreathingLogo(label: 'Loading...')),
          ),
        ),
      ),
    );

Future<List<int>> _pixels(WidgetTester tester) async {
  final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  late List<int> out;
  await tester.runAsync(() async {
    final img = await b.toImage();
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    out = data!.buffer.asUint8List().toList();
    final dir = Platform.environment['LOGO_SHOTS'];
    if (dir != null) {
      File('$dir/logo_${DateTime.now().microsecondsSinceEpoch}.png')
          .writeAsBytesSync(out);
    }
  });
  return out;
}

void main() {
  test('the breath rises from rest to full and back', () {
    expect(BreathingLogoBreath.at(0), closeTo(0, 1e-9));
    expect(BreathingLogoBreath.at(0.5), closeTo(1, 1e-9));
    expect(BreathingLogoBreath.at(1), closeTo(0, 1e-9));
    expect(BreathingLogoBreath.at(0.25), closeTo(0.5, 1e-9));
  });

  testWidgets('the lungs change shape through the breath', (tester) async {
    await tester.pumpWidget(_host());
    final rest = await _pixels(tester);
    await tester.pump(const Duration(seconds: 3));
    final full = await _pixels(tester);
    expect(full, isNot(equals(rest)));
    expect(find.text('Loading...'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it keeps still when the phone reduces motion', (tester) async {
    await tester.pumpWidget(_host(still: true));
    final a = await _pixels(tester);
    await tester.pump(const Duration(seconds: 3));
    final b = await _pixels(tester);
    expect(b, equals(a));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
