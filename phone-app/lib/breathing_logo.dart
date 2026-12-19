import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'bs_theme.dart';

/// The Breathe Strong mark, breathing: a gold disc with navy lungs whose two
/// lobes swell a little and settle, one breath every two seconds. Shown while
/// something is loading. It keeps still when the phone is set to reduce
/// motion.
class BreathingLogo extends StatefulWidget {
  const BreathingLogo({super.key, this.size = 132, this.label, this.labelColor});

  final double size;

  /// A line under the mark, such as "Loading...".
  final String? label;

  /// The label's colour; the default suits the dark page.
  final Color? labelColor;

  @override
  State<BreathingLogo> createState() => _BreathingLogoState();
}

class _BreathingLogoState extends State<BreathingLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 2));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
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
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _LungsPainter(breath(_c.value)),
            ),
          ),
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
