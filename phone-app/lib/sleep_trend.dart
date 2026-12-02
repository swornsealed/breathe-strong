import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'analysis/night_report.dart';
import 'analysis/trends.dart';
import 'bs_theme.dart';

/// How the nights are going: the average of the latest nights, which way it
/// is heading, and a small chart of each night with its running average.
class TrendCard extends StatelessWidget {
  const TrendCard({
    super.key,
    required this.trend,
    this.clipsChecked = 0,
    this.clipsNotSnoring = 0,
  });

  final Trend trend;

  /// Clips the user has marked, across all nights, and how many of those
  /// were not snoring.
  final int clipsChecked;
  final int clipsNotSnoring;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final n = trend.points.length;
    final recent = trend.recent;
    if (recent == null) return const SizedBox.shrink();
    final shown = math.min(n, 7);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const BsLabel('Your trend'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('${recent.round()}',
                    style: theme.textTheme.displayLarge?.copyWith(fontSize: 64)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          n == 1
                              ? 'Your first night'
                              : 'Average of your last $shown nights',
                          style: theme.textTheme.titleMedium),
                      Text(
                          trend.sentence ??
                              (n < 6
                                  ? 'A few more nights will show which way it is heading.'
                                  : scoreLabel(recent.round())),
                          style: muted),
                    ],
                  ),
                ),
              ],
            ),
            if (n >= 3) ...[
              const SizedBox(height: 12),
              Semantics(
                label: 'Chart of your snore score each night, with its '
                    'running average',
                child: SizedBox(
                  height: 96,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _TrendPainter(
                      trend: trend,
                      line: BS.data,
                      dot: theme.colorScheme.onSurfaceVariant,
                      grid: theme.colorScheme.outlineVariant,
                      labelStyle: (theme.textTheme.labelSmall ??
                              const TextStyle())
                          .copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // A legend that wraps, so large text never runs off the card.
              Wrap(
                spacing: 14,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                            color: theme.colorScheme.onSurfaceVariant,
                            shape: BoxShape.circle)),
                    const SizedBox(width: 5),
                    Flexible(child: Text('Each night', style: muted)),
                  ]),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 16, height: 2.5, color: BS.data),
                    const SizedBox(width: 5),
                    Flexible(child: Text('7-night average', style: muted)),
                  ]),
                ],
              ),
            ],
            if (n >= 3 && trend.best != null && trend.worst != null) ...[
              const SizedBox(height: 8),
              Text(
                  'Best night ${trend.best!.score}, worst ${trend.worst!.score}.',
                  style: muted),
            ],
            if (clipsChecked > 0) ...[
              const SizedBox(height: 4),
              Text(
                  clipsNotSnoring == 0
                      ? 'You haven’t marked any clip as not snoring.'
                      : 'You marked $clipsNotSnoring of $clipsChecked clips as '
                          'not snoring.',
                  style: muted),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.trend,
    required this.line,
    required this.dot,
    required this.grid,
    required this.labelStyle,
  });

  final Trend trend;
  final Color line, dot, grid;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    // The latest 30 nights, evenly spaced.
    final pts = trend.points.length > 30
        ? trend.points.sublist(trend.points.length - 30)
        : trend.points;
    final avg = trend.average.sublist(trend.average.length - pts.length);
    const left = 26.0;
    final maxScore =
        pts.fold(0, (m, p) => p.score > m ? p.score : m).toDouble();
    final top = maxScore <= 20
        ? 20.0
        : maxScore <= 50
            ? 50.0
            : 100.0;
    double x(int i) => pts.length == 1
        ? (left + size.width) / 2
        : left + 6 + (size.width - left - 12) * i / (pts.length - 1);
    double y(num v) => size.height - 4 - (size.height - 12) * v / top;

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final v in [0.0, top]) {
      canvas.drawLine(Offset(left, y(v)), Offset(size.width, y(v)), gridPaint);
      final tp = TextPainter(
        text: TextSpan(text: v.toStringAsFixed(0), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(left - 6 - tp.width, y(v) - tp.height / 2));
    }
    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(
          Offset(x(i), y(pts[i].score)), 3.5, Paint()..color = dot);
    }
    final path = Path()..moveTo(x(0), y(avg[0]));
    for (var i = 1; i < avg.length; i++) {
      path.lineTo(x(i), y(avg[i]));
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.trend != trend;
}

/// Which hours of the night are usually worst, across recent nights: one
/// cell an hour, the stronger the green the more snoring.
class UsualNight extends StatelessWidget {
  const UsualNight({super.key, required this.trend});

  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final hours = trend.usualHourOrder;
    if (hours.isEmpty) return const SizedBox.shrink();
    final peak = trend.usualHours.values.fold(0.0, math.max);
    final worst = trend.usualWorstHour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const BsLabel('Your usual night'),
        Text(
            worst == null
                ? 'No hour stands out: your nights are mostly quiet.'
                : 'Usually worst around ${hourName(worst)}.',
            style: theme.textTheme.bodyLarge),
        const SizedBox(height: 10),
        Semantics(
          label: [
            for (final h in hours)
              '${hourName(h)} ${(trend.usualHours[h]! * 100).round()} percent'
          ].join(', '),
          excludeSemantics: true,
          child: Row(
            children: [
              for (final h in hours)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        height: 34,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: Color.alphaBlend(
                              BS.data.withValues(
                                  alpha: peak <= 0
                                      ? 0
                                      : 0.08 +
                                          0.92 *
                                              (trend.usualHours[h]! / peak)),
                              BS.card2),
                          borderRadius: BorderRadius.circular(5),
                          border: h == worst
                              ? Border.all(color: BS.ink, width: 1.5)
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('$h', style: muted?.copyWith(fontSize: 14)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text('Hour of the night. Stronger green means more snoring.',
            style: muted),
      ],
    );
  }
}

/// Raised on the Sleep screen when the stop-and-restart pattern keeps coming
/// back. A prompt to talk to a doctor: never a score, never a diagnosis.
class AttentionCard extends StatelessWidget {
  const AttentionCard({super.key, required this.trend});

  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: BS.amb, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2, right: 10),
                child: Icon(Icons.warning_amber_rounded,
                    color: BS.amb, size: 34, semanticLabel: 'Attention'),
              ),
              Expanded(
                child: Text('Worth telling your GP',
                    style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          for (final line in [
            'On ${trend.pauseNights} of your last ${trend.pauseWindow} '
                'nights, snoring stopped in silence and restarted loudly.',
            'A phone cannot tell whether breathing stopped. A sleep study '
                'can.',
          ])
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: muted),
                  Expanded(child: Text(line, style: muted)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
