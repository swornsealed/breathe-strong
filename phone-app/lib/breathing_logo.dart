import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;

import 'package:material_ui/material_ui.dart';

import 'bs_theme.dart';

/// The Breathe Strong mark, breathing: a gold disc with navy lungs whose two
/// lobes swell a little and settle, one breath every two seconds. Shown while
/// something is loading. It keeps still when the phone is set to reduce
/// motion.
///
/// The bloke stands beside the disc, puts a hand out and leans on it (owner,
/// Dec 2026). His film is 48 frames of 300 px, eight to a row, played once
/// over four seconds; he then stays leaning. If the film can't be read, the
/// mark shows on its own as before.
class BreathingLogo extends StatefulWidget {
  const BreathingLogo({super.key, this.size = 132, this.label, this.labelColor});

  final double size;

  /// A line under the mark, such as "Loading...".
  final String? label;

  /// The label's colour; the default suits the dark page.
  final Color? labelColor;

  /// Completes once the bloke is leaning; see the state's note.
  static Future<void> get leanDone => _BreathingLogoState.leanDone;

  @override
  State<BreathingLogo> createState() => _BreathingLogoState();
}

class _BreathingLogoState extends State<BreathingLogo>
    with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 2));

  /// The lean, played once.
  late final AnimationController _lean = AnimationController(
      vsync: this, duration: const Duration(seconds: 4));

  static ui.Image? _film;

  /// When the lean first began, so a second loading screen carries on from
  /// where the first one got to instead of starting him again.
  static DateTime? _leanAt;
  static final Completer<void> _leanEnd = Completer<void>();

  /// Completes once he is leaning (or straight away if there is no film or
  /// the phone reduces motion), so a caller can keep the loading screen up
  /// until the film has played through.
  static Future<void> get leanDone => _leanEnd.future;

  static void _ended() {
    if (!_leanEnd.isCompleted) _leanEnd.complete();
  }

  static Future<ui.Image?>? _filmLoad;
  bool _still = false;

  static Future<ui.Image?> _loadFilm() async {
    try {
      final data = await rootBundle.load('assets/images/bloke_lean.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      final img = frame.image;
      if (img.width != 2400 || img.height != 1800) return null;
      return _film = img;
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    (_filmLoad ??= _loadFilm()).then((img) {
      if (img == null) return _ended();
      if (!mounted) return;
      setState(() {});
      if (_still) {
        _lean.value = 1;
        _ended();
      } else {
        final at = _leanAt ??= DateTime.now();
        final gone = DateTime.now().difference(at).inMilliseconds / 4000;
        _lean.forward(from: gone.clamp(0.0, 1.0)).whenComplete(() {
          if (_lean.value >= 1) _ended();
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_still) {
      _c.stop();
      _lean.stop();
      if (_film != null) {
        _lean.value = 1;
        _ended();
      }
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _lean.dispose();
    super.dispose();
  }

  /// How full the breath is at point [t] of the cycle (0 to 1): a smooth
  /// rise, a short hold, a smooth fall.
  static double breath(double t) =>
      (0.5 - 0.5 * math.cos(2 * math.pi * t)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: widget.label ?? 'Loading',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Builder(builder: (context) {
            final s = widget.size;
            final logo = AnimatedBuilder(
              animation: _c,
              builder: (context, _) => CustomPaint(
                size: Size.square(s),
                painter: _LungsPainter(breath(_c.value)),
              ),
            );
            final film = _film;
            if (film == null) return logo;
            // In the film the disc he leans on is 89.3 px in radius with its
            // centre at (259.1, 201.0) of each 300 px frame.
            final k = (s * 240 / 512) / 89.3;
            return SizedBox(
              width: 259.1 * k + s / 2,
              height: 300 * k,
              child: Stack(
                children: [
                  Positioned(
                      left: 259.1 * k - s / 2, top: 201.0 * k - s / 2, child: logo),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: AnimatedBuilder(
                      animation: _lean,
                      builder: (context, _) => CustomPaint(
                        size: Size.square(300 * k),
                        painter: _BlokePainter(
                            film, (_lean.value * 48).floor().clamp(0, 47)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (widget.label != null) ...[
            const SizedBox(height: 16),
            Text(widget.label!,
                style: theme.textTheme.bodyLarge?.copyWith(color: widget.labelColor ?? BS.mut)),
          ],
        ],
      ),
    );
  }
}

/// One frame of the bloke's film.
class _BlokePainter extends CustomPainter {
  _BlokePainter(this.film, this.frame);

  final ui.Image film;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
        film,
        Rect.fromLTWH((frame % 8) * 300.0, (frame ~/ 8) * 300.0, 300, 300),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_BlokePainter old) => old.frame != frame || old.film != film;
}

/// Drawn from the same shapes as the app icon, on a 512 grid.
class _LungsPainter extends CustomPainter {
  _LungsPainter(this.breath);

  /// 0 at rest, 1 at the top of the breath.
  final double breath;

  /// How much the lobes grow at the top of the breath.
  static const swell = 0.07;

  static Path _left() => Path()
    ..moveTo(210, 140)
    ..cubicTo(184, 134, 160, 160, 143, 204)
    ..cubicTo(124, 252, 104, 308, 102, 350)
    ..cubicTo(101, 374, 110, 388, 128, 388)
    ..cubicTo(160, 380, 196, 378, 222, 382)
    ..cubicTo(230, 380, 232, 370, 232, 358)
    ..cubicTo(232, 320, 232, 282, 232, 246)
    ..cubicTo(232, 196, 229, 144, 210, 140)
    ..close();

  static Path _right() => Path()
    ..moveTo(302, 140)
    ..cubicTo(328, 134, 352, 160, 369, 204)
    ..cubicTo(388, 252, 408, 308, 410, 350)
    ..cubicTo(411, 374, 402, 388, 384, 388)
    ..cubicTo(352, 380, 316, 378, 290, 382)
    ..cubicTo(282, 380, 280, 370, 280, 358)
    ..cubicTo(280, 320, 280, 282, 280, 246)
    ..cubicTo(280, 196, 283, 144, 302, 140)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 512;
    canvas.scale(k);
    canvas.drawCircle(const Offset(256, 256), 240, Paint()..color = BS.logo);
    // White lungs on the blue disc, the same as the program's logo, so the mark
    // reads on the light page and the dark one.
    final navy = Paint()..color = const Color(0xFFFFFFFF);
    // The lungs sit a touch smaller than the grid, centred on the disc.
    canvas.translate(256, 256);
    canvas.scale(0.92);
    canvas.translate(-256, -247);

    // Each lobe swells outward and downward from its top inner corner, so
    // the windpipe and the gap between the lobes never change.
    final s = 1 + swell * breath;
    void lobe(Path path, Offset corner) {
      canvas.save();
      canvas.translate(corner.dx, corner.dy);
      canvas.scale(s);
      canvas.translate(-corner.dx, -corner.dy);
      canvas.drawPath(path, navy);
      canvas.restore();
    }

    lobe(_left(), const Offset(232, 139));
    lobe(_right(), const Offset(280, 139));

    // The windpipe and its two branches stay still.
    canvas.drawRRect(
        RRect.fromLTRBAndCorners(239, 104, 273, 206,
            topLeft: const Radius.circular(17),
            topRight: const Radius.circular(17)),
        navy);
    final branch = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 26
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(256, 198), const Offset(288, 240), branch);
    canvas.drawLine(const Offset(256, 198), const Offset(224, 240), branch);
  }

  @override
  bool shouldRepaint(_LungsPainter old) => old.breath != breath;
}

/// The breath curve on its own, so it can be checked.
abstract final class BreathingLogoBreath {
  static double at(double t) => _BreathingLogoState.breath(t);
}
