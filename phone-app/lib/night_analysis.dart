import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'analysis/night_report.dart';
import 'main.dart';
import 'storage/night_store.dart';

/// A finished night laid out over time: when the snoring happened, how loud
/// the room got, and the saved clips as flags you can tap to listen.
class NightAnalysisScreen extends StatefulWidget {
  const NightAnalysisScreen({super.key, required this.night, this.report});

  final Night night;

  /// Already-parsed data, so the screen can be shown without reading files.
  final NightReport? report;

  @override
  State<NightAnalysisScreen> createState() => _NightAnalysisScreenState();
}

class _NightAnalysisScreenState extends State<NightAnalysisScreen> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _doneSub;
  NightReport? _report;
  String? _error;
  int? _selected;
  String? _playing;

  @override
  void initState() {
    super.initState();
    _doneSub = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = null);
    });
    _load();
  }

  @override
  void dispose() {
    _doneSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final report = widget.report ??
          NightReport.parse(await widget.night.csvFile.readAsString(),
              clipPaths: widget.night.clips.map((f) => f.path).toList());
      if (!mounted) return;
      setState(() {
        _report = report;
        // Open on the busiest five minutes so there is something to read.
        if (report.maxBinSnores > 0) {
          _selected = report.bins
              .indexWhere((b) => b.snores == report.maxBinSnores);
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _toggle(ClipMark clip) async {
    try {
      if (_playing == clip.path) {
        await _player.stop();
        if (mounted) setState(() => _playing = null);
        return;
      }
      await _player.stop();
      if (!File(clip.path).existsSync()) throw 'The clip file is missing';
      await _player.play(DeviceFileSource(clip.path));
      if (mounted) {
        setState(() {
          _playing = clip.path;
          _selected = _report!.binIndexAt(clip.elapsed);
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _playing = null);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Couldn’t play the clip: $e')));
    }
  }

  String _clock(int elapsed) => formatClock(_report!.timeAt(elapsed));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final report = _report;
    final started = widget.night.started;
    return Scaffold(
      appBar: AppBar(
        title: Text(started == null
            ? 'Night analysis'
            : 'Night of ${formatDate(started)}'),
      ),
      body: _error != null
          ? Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Couldn’t read this night’s data.\n$_error',
                      textAlign: TextAlign.center)))
          : report == null
              ? const Center(child: CircularProgressIndicator())
              : report.bins.isEmpty
                  ? const Center(child: Text('This night has no data.'))
                  : _body(theme, report),
    );
  }

  Widget _body(ThemeData theme, NightReport report) {
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final longest = report.longestStretch;
    final sel = _selected == null ? null : report.bins[_selected!];
    final selClip = sel == null
        ? null
        : report.nearestClip(sel.startElapsed + report.binSeconds ~/ 2,
            within: report.binSeconds ~/ 2);

    void pick(int index) => setState(() => _selected = index);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          '${_clock(0)} to ${_clock(report.totalSeconds)} · '
          '${report.snores} snores flagged'
          '${longest == null ? '' : ' · longest stretch ${longest.minutes} min from ${_clock(longest.startElapsed)}'}',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Text('Snores every 5 minutes', style: theme.textTheme.titleMedium),
        Text(
          report.clips.isEmpty
              ? 'Tap or drag along the line to see that time.'
              : 'Tap or drag along the line to see that time. Tap a flag to hear the clip saved there.',
          style: muted,
        ),
        const SizedBox(height: 8),
        _Timeline(
          report: report,
          values: [for (final b in report.bins) b.snores.toDouble()],
          maxValue: report.maxBinSnores.toDouble(),
          selected: _selected,
          playingElapsed: report.clips
              .where((c) => c.path == _playing)
              .map((c) => c.elapsed)
              .firstOrNull,
          showFlags: true,
          onBin: pick,
          onClip: _toggle,
          semantics: 'Line chart of snores in each five minutes of the night',
        ),
        const SizedBox(height: 8),
        if (sel != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      '${_clock(sel.startElapsed)} to '
                      '${_clock(math.min(sel.startElapsed + report.binSeconds, report.totalSeconds))}',
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(sel.okSeconds == 0
                      ? 'Nothing measured in this time.'
                      : '${sel.snores} snores in ${sel.snoringMinutes} of these minutes · '
                          '${sel.loudSounds} loud sounds · '
                          'loudest ${sel.peakDb?.toStringAsFixed(0) ?? '-'} dB above the room'),
                  const SizedBox(height: 8),
                  if (selClip != null)
                    FilledButton.tonalIcon(
                      onPressed: () => _toggle(selClip),
                      icon: Icon(_playing == selClip.path
                          ? Icons.stop
                          : Icons.play_arrow),
                      label: Text(_playing == selClip.path
                          ? 'Stop'
                          : 'Play the clip from ${_clock(selClip.elapsed)}'),
                    )
                  else
                    Text('No clip was saved in these five minutes.',
                        style: muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text('Loudest sound every 5 minutes', style: theme.textTheme.titleMedium),
        Text('In dB above the quiet room measured at the start.', style: muted),
        const SizedBox(height: 8),
        _Timeline(
          report: report,
          values: [for (final b in report.bins) math.max(0, b.peakDb ?? 0)],
          maxValue: report.maxPeakDb,
          selected: _selected,
          showFlags: false,
          unit: ' dB',
          onBin: pick,
          semantics: 'Line chart of the loudest sound in each five minutes',
        ),
        const SizedBox(height: 24),
        Text('Hour by hour', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.4)},
          children: [
            TableRow(children: [
              for (final h in ['Hour', 'Snores', 'Minutes snoring'])
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(h, style: muted)),
            ]),
            for (final h in report.hours)
              TableRow(
                decoration: BoxDecoration(
                    border: Border(
                        top: BorderSide(
                            color: theme.colorScheme.outlineVariant))),
                children: [
                  for (final cell in [
                    '${formatClock(h.hourStart)} to '
                        '${formatClock(h.hourStart.add(const Duration(hours: 1)))}',
                    '${h.snores}',
                    '${h.snoringMinutes} of ${(h.okSeconds / 60).ceil()}',
                  ])
                    Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(cell)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text('Clips', style: theme.textTheme.titleMedium),
        if (report.clips.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('No clips were saved this night.', style: muted))
        else ...[
          Text(
              'Ten seconds each, saved when a run of snores was confirmed. '
              'Hold the phone to your ear or use headphones.',
              style: muted),
          for (final c in report.clips)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                  _playing == c.path ? Icons.stop_circle : Icons.play_circle,
                  size: 36,
                  color: theme.colorScheme.primary),
              title: Text(_clock(c.elapsed)),
              subtitle: Text(
                  '${report.bins[report.binIndexAt(c.elapsed)].snores} snores in that five minutes'),
              onTap: () => _toggle(c),
            ),
        ],
      ],
    );
  }
}

/// A line across the night, one reading per five minutes, on a clock-time axis. With
/// [showFlags] a row of flags above the bars marks each saved clip.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.report,
    required this.values,
    required this.maxValue,
    required this.selected,
    required this.showFlags,
    required this.onBin,
    required this.semantics,
    this.onClip,
    this.playingElapsed,
    this.unit = '',
  });

  final NightReport report;
  final List<double> values;
  final double maxValue;
  final int? selected;
  final bool showFlags;
  final void Function(int index) onBin;
  final void Function(ClipMark clip)? onClip;
  final int? playingElapsed;
  final String unit;
  final String semantics;

  static const double _flagRow = 30;
  static const double _axisRow = 22;
  static const double _left = 30;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flags = showFlags && report.clips.isNotEmpty;
    final height = 150.0 + (flags ? _flagRow : 0);
    return LayoutBuilder(builder: (context, box) {
      final plotW = box.maxWidth - _left;
      double xOf(int elapsed) =>
          _left + plotW * elapsed / math.max(1, report.totalSeconds);

      void tap(Offset p) {
        if (flags && p.dy <= _flagRow && onClip != null) {
          // Flags are small: take the nearest one within a thumb's width.
          ClipMark? best;
          for (final c in report.clips) {
            final d = (xOf(c.elapsed) - p.dx).abs();
            if (d <= 24 &&
                (best == null || d < (xOf(best.elapsed) - p.dx).abs())) {
              best = c;
            }
          }
          if (best != null) {
            onClip!(best);
            return;
          }
        }
        final t = ((p.dx - _left) / plotW).clamp(0.0, 0.9999);
        onBin((t * report.totalSeconds).floor() ~/ report.binSeconds);
      }

      return Semantics(
        label: semantics,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => tap(d.localPosition),
          onHorizontalDragUpdate: (d) {
            if (d.localPosition.dy > (flags ? _flagRow : 0)) {
              tap(d.localPosition);
            }
          },
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _TimelinePainter(
                report: report,
                values: values,
                maxValue: maxValue,
                selected: selected,
                flags: flags,
                playingElapsed: playingElapsed,
                unit: unit,
                bar: theme.colorScheme.primary,
                barSelected: theme.colorScheme.onSurface,
                surface: theme.colorScheme.surface,
                grid: theme.colorScheme.outlineVariant,
                labelStyle: (theme.textTheme.labelSmall ?? const TextStyle())
                    .copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11),
                flag: theme.colorScheme.onSurface,
                flagPlaying: theme.colorScheme.primary,
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter({
    required this.report,
    required this.values,
    required this.maxValue,
    required this.selected,
    required this.flags,
    required this.playingElapsed,
    required this.unit,
    required this.bar,
    required this.barSelected,
    required this.surface,
    required this.grid,
    required this.labelStyle,
    required this.flag,
    required this.flagPlaying,
  });

  final NightReport report;
  final List<double> values;
  final double maxValue;
  final int? selected;
  final bool flags;
  final int? playingElapsed;
  final String unit;
  final Color bar, barSelected, surface, grid, flag, flagPlaying;
  final TextStyle labelStyle;

  /// A round number at or above [v] for the top of the axis.
  static double niceTop(double v) {
    if (v <= 0) return 1;
    final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 4, 5, 10]) {
      if (v <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  void _label(Canvas canvas, String s, Offset at,
      {bool right = false, bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = right ? at.dx - tp.width : center ? at.dx - tp.width / 2 : at.dx;
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  /// Slopes for a smooth curve through [p] that keeps every peak and dip
  /// exactly where the data puts it (monotone cubic, Fritsch-Carlson).
  static List<double> _monotoneSlopes(List<Offset> p) {
    final n = p.length;
    if (n < 2) return List.filled(n, 0.0);
    final d = [
      for (var i = 0; i + 1 < n; i++)
        (p[i + 1].dy - p[i].dy) / math.max(1e-6, p[i + 1].dx - p[i].dx)
    ];
    final m = List<double>.filled(n, 0.0);
    m[0] = d[0];
    m[n - 1] = d[n - 2];
    for (var i = 1; i < n - 1; i++) {
      m[i] = d[i - 1] * d[i] <= 0 ? 0.0 : (d[i - 1] + d[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (d[i] == 0) {
        m[i] = 0;
        m[i + 1] = 0;
        continue;
      }
      final a = m[i] / d[i], b = m[i + 1] / d[i];
      final h = a * a + b * b;
      if (h > 9) {
        final t = 3 / math.sqrt(h);
        m[i] = t * a * d[i];
        m[i + 1] = t * b * d[i];
      }
    }
    return m;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = _Timeline._left;
    final top = flags ? _Timeline._flagRow : 6.0;
    final bottom = size.height - _Timeline._axisRow;
    final plotW = size.width - left;
    final plotH = bottom - top;
    final yTop = niceTop(maxValue);
    final total = math.max(1, report.totalSeconds);
    double xOf(num elapsed) => left + plotW * elapsed / total;

    // Recessive grid: baseline, a midline and the top value.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final y = bottom - plotH * f;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      final v = yTop * f;
      _label(canvas, v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1),
          Offset(left - 6, y),
          right: true);
    }

    // Clock labels on whole hours, thinned so they never collide.
    final first = report.start;
    var hour = DateTime(first.year, first.month, first.day, first.hour)
        .add(const Duration(hours: 1));
    final hoursShown = total / 3600;
    final step = hoursShown * 34 > plotW ? 2 : 1;
    var k = 0;
    while (hour.difference(first).inSeconds < total) {
      final x = xOf(hour.difference(first).inSeconds);
      canvas.drawLine(Offset(x, bottom), Offset(x, bottom + 4), gridPaint);
      if (k % step == 0 && x > left + 12 && x < size.width - 12) {
        _label(canvas, '${hour.hour.toString().padLeft(2, '0')}:00',
            Offset(x, bottom + 13),
            center: true);
      }
      hour = hour.add(const Duration(hours: 1));
      k++;
    }

    // A smooth line through every five-minute reading, with a soft fill
    // beneath it. The curve passes through each value and never swings
    // above or below the readings either side of it.
    final slot = plotW * report.binSeconds / total;
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
            math.min(size.width, xOf(report.bins[i].startElapsed) + slot / 2),
            bottom - plotH * (values[i] / yTop).clamp(0.0, 1.0)),
    ];
    if (pts.isNotEmpty) {
      final line = Path()..moveTo(left, pts.first.dy);
      line.lineTo(pts.first.dx, pts.first.dy);
      final m = _monotoneSlopes(pts);
      for (var i = 0; i + 1 < pts.length; i++) {
        final dx = (pts[i + 1].dx - pts[i].dx) / 3;
        line.cubicTo(pts[i].dx + dx, pts[i].dy + m[i] * dx, pts[i + 1].dx - dx,
            pts[i + 1].dy - m[i + 1] * dx, pts[i + 1].dx, pts[i + 1].dy);
      }
      line.lineTo(pts.last.dx, pts.last.dy);
      line.lineTo(size.width, pts.last.dy);
      final area = Path.from(line)
        ..lineTo(size.width, bottom)
        ..lineTo(left, bottom)
        ..close();
      canvas.drawPath(area, Paint()..color = bar.withValues(alpha: 0.18));
      canvas.drawPath(
          line,
          Paint()
            ..color = bar
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
    }

    // The selected time: a hairline down the plot and a ringed dot on the line.
    final sel = selected;
    if (sel != null && sel < pts.length) {
      final p = pts[sel];
      canvas.drawLine(Offset(p.dx, top), Offset(p.dx, bottom),
          Paint()
            ..color = barSelected.withValues(alpha: 0.55)
            ..strokeWidth = 1);
      canvas.drawCircle(p, 6.5, Paint()..color = surface);
      canvas.drawCircle(p, 4.5, Paint()..color = barSelected);
    }

    if (flags) {
      for (final c in report.clips) {
        final x = xOf(c.elapsed);
        final on = c.elapsed == playingElapsed;
        final p = Paint()
          ..color = on ? flagPlaying : flag
          ..strokeWidth = 1.5;
        canvas.drawLine(Offset(x, 6), Offset(x, top), p);
        canvas.drawPath(
            Path()
              ..moveTo(x, 6)
              ..lineTo(x + 9, 10.5)
              ..lineTo(x, 15)
              ..close(),
            p..style = PaintingStyle.fill);
      }
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.selected != selected ||
      old.playingElapsed != playingElapsed ||
      old.report != report ||
      old.values != values;
}
