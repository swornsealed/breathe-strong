import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'analysis/night_report.dart';
import 'bs_theme.dart';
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
  bool _stretched = true;
  final ScrollController _scrollA = ScrollController();
  final ScrollController _scrollB = ScrollController();

  @override
  void initState() {
    super.initState();
    _link(_scrollA, _scrollB);
    _link(_scrollB, _scrollA);
    _doneSub = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playing = null);
    });
    _load();
  }

  @override
  void dispose() {
    _doneSub?.cancel();
    _scrollA.dispose();
    _scrollB.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<String?> _readClipIndex() async {
    final f = File('${widget.night.dir.path}/clips.json');
    try {
      return await f.exists() ? await f.readAsString() : null;
    } catch (_) {
      return null;
    }
  }

  /// The two charts share one time axis, so they scroll as one.
  void _link(ScrollController from, ScrollController to) {
    from.addListener(() {
      if (!to.hasClients || (to.offset - from.offset).abs() < 0.5) return;
      to.jumpTo(from.offset.clamp(0.0, to.position.maxScrollExtent));
    });
  }

  Future<void> _load() async {
    try {
      final report = widget.report ??
          NightReport.parse(await widget.night.csvFile.readAsString(),
              clipPaths: widget.night.clips.map((f) => f.path).toList(),
              clipIndex: await _readClipIndex());
      if (!mounted) return;
      setState(() {
        _report = report;
        // Open on the loudest of the night's worst clips, so there is
        // something to read and to play; failing that, the busiest time.
        final worst = report.clips.where((c) => c.worst).toList()
          ..sort((a, b) => (b.peakDb ?? 0).compareTo(a.peakDb ?? 0));
        if (worst.isNotEmpty) {
          _selected = report.binIndexAt(worst.first.elapsed);
        } else if (report.maxBinSnores > 0) {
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
        title: BsCaps(started == null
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
    final playingElapsed = report.clips
        .where((c) => c.path == _playing)
        .map((c) => c.elapsed)
        .firstOrNull;
    final anyWorst = report.clips.any((c) => c.worst);

    void pick(int index) => setState(() => _selected = index);

    String describe(ClipMark c) {
      final parts = <String>[
        if (c.peakDb != null && c.peakDb! > 0)
          'loudest ${c.peakDb!.toStringAsFixed(0)} dB above the room',
        if (c.runSeconds != null)
          'a run of ${c.runSeconds! < 90 ? '${c.runSeconds} s' : '${(c.runSeconds! / 60).round()} min'}'
              '${c.snores == null ? '' : ', ${c.snores} snores'}',
      ];
      final s = parts.join(' · ');
      return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          '${_clock(0)} to ${_clock(report.totalSeconds)} · '
          '${report.snores} snores flagged'
          '${longest == null ? '' : ' · longest stretch ${longest.minutes} min from ${_clock(longest.startElapsed)}'}',
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final (on, label) in [(true, 'Stretched'), (false, 'Whole night')])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _stretched == on,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _stretched = on),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const BsLabel('Snoring through the night'),
        Text(
          'Snores a minute, averaged over about ten minutes so the line '
          'follows the night. Tap it to see a time.'
          '${report.clips.isEmpty ? '' : ' Tap a flag to listen.'}'
          '${anyWorst ? ' Red flags are the worst of the night.' : ''}',
          style: muted,
        ),
        const SizedBox(height: 8),
        _Timeline(
          report: report,
          values: report.snoreRate,
          selected: _selected,
          playingElapsed: playingElapsed,
          showFlags: true,
          zoom: _stretched ? 2 : 1,
          controller: _scrollA,
          onBin: pick,
          onClip: _toggle,
          semantics: 'Line chart of snores a minute through the night',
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
                      style: BS.quiet,
                      onPressed: () => _toggle(selClip),
                      icon: Icon(_playing == selClip.path
                          ? Icons.stop
                          : Icons.play_arrow),
                      label: Text(_playing == selClip.path
                          ? 'Stop'
                          : 'Play the clip from ${_clock(selClip.elapsed)}'),
                    )
                  else
                    Text('No clip was kept from these five minutes.',
                        style: muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        const BsLabel('Loudness through the night'),
        Text(
            'The loudest sound each minute, in dB above the quiet room '
            'measured at the start, averaged the same way.',
            style: muted),
        const SizedBox(height: 8),
        _Timeline(
          report: report,
          values: report.loudness,
          selected: _selected,
          showFlags: false,
          zoom: _stretched ? 2 : 1,
          controller: _scrollB,
          onBin: pick,
          semantics: 'Line chart of loudness through the night',
        ),
        const SizedBox(height: 24),
        const BsLabel('Hour by hour'),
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
        const BsLabel('Clips'),
        if (report.clips.isEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('No clips were kept this night.', style: muted))
        else ...[
          Text(
              'Ten seconds each, from the loudest and the longest runs of '
              'snoring. Hold the phone to your ear or use headphones.',
              style: muted),
          for (final c in report.clips)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                  _playing == c.path ? Icons.stop_circle : Icons.play_circle,
                  size: 36,
                  color: theme.colorScheme.primary),
              title: Row(
                children: [
                  Text(_clock(c.elapsed)),
                  if (c.worst) ...[
                    const SizedBox(width: 10),
                    const Icon(Icons.flag, size: 18, color: BS.worst),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                          'Among the ${c.worstFor.join(' and ')}',
                          overflow: TextOverflow.ellipsis,
                          style: muted),
                    ),
                  ],
                ],
              ),
              subtitle: Text(describe(c).isEmpty
                  ? '${report.bins[report.binIndexAt(c.elapsed)].snores} snores in that five minutes'
                  : describe(c)),
              onTap: () => _toggle(c),
            ),
        ],
      ],
    );
  }
}

/// A line across the night on a clock-time axis. The scale on the left stays
/// put while the line scrolls sideways when [zoom] is above 1. With
/// [showFlags] a row of flags above the line marks each kept clip.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.report,
    required this.values,
    required this.selected,
    required this.showFlags,
    required this.zoom,
    required this.controller,
    required this.onBin,
    required this.semantics,
    this.onClip,
    this.playingElapsed,
  });

  final NightReport report;

  /// One value a minute.
  final List<double> values;
  final int? selected;
  final bool showFlags;
  final double zoom;
  final ScrollController controller;
  final void Function(int index) onBin;
  final void Function(ClipMark clip)? onClip;
  final int? playingElapsed;
  final String semantics;

  static const double flagRow = 32;
  static const double axisRow = 22;
  static const double scaleWidth = 30;
  static const double plotHeight = 150;

  /// A round number at or above [v] for the top of the scale.
  static double niceTop(double v) {
    if (v <= 0) return 1;
    final mag = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in [1, 2, 4, 5, 10]) {
      if (v <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flags = showFlags && report.clips.isNotEmpty;
    final top = flags ? flagRow : 8.0;
    final height = top + plotHeight + axisRow;
    final yTop = niceTop(values.fold(0.0, math.max));
    final labelStyle = (theme.textTheme.labelSmall ?? const TextStyle())
        .copyWith(color: theme.colorScheme.onSurfaceVariant, fontSize: 11);

    return Semantics(
      label: semantics,
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: scaleWidth,
              child: CustomPaint(
                painter:
                    _ScalePainter(yTop: yTop, top: top, labelStyle: labelStyle),
              ),
            ),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final width = box.maxWidth * zoom;
                double xOf(int elapsed) =>
                    width * elapsed / math.max(1, report.totalSeconds);

                void tap(Offset p) {
                  if (flags && p.dy <= flagRow && onClip != null) {
                    // Flags are small: take the nearest within a thumb's
                    // width, preferring a red one when two are as close.
                    ClipMark? best;
                    var bestD = 26.0;
                    for (final c in report.clips) {
                      final d = (xOf(c.elapsed) - p.dx).abs();
                      if (d < bestD || (d == bestD && c.worst)) {
                        best = c;
                        bestD = d;
                      }
                    }
                    if (best != null) return onClip!(best);
                  }
                  final t = (p.dx / width).clamp(0.0, 0.9999);
                  onBin((t * report.totalSeconds).floor() ~/ report.binSeconds);
                }

                return SingleChildScrollView(
                  controller: controller,
                  scrollDirection: Axis.horizontal,
                  physics: zoom > 1
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => tap(d.localPosition),
                    child: SizedBox(
                      width: width,
                      height: height,
                      child: CustomPaint(
                        painter: _PlotPainter(
                          report: report,
                          values: values,
                          yTop: yTop,
                          top: top,
                          selected: selected,
                          flags: flags,
                          playingElapsed: playingElapsed,
                          labelStyle: labelStyle,
                          // Amber is the program's colour for snore scores.
                          line: BS.amb,
                          marker: theme.colorScheme.onSurface,
                          surface: theme.colorScheme.surface,
                          grid: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// The value scale, drawn apart from the line so it stays in view.
class _ScalePainter extends CustomPainter {
  _ScalePainter({required this.yTop, required this.top, required this.labelStyle});

  final double yTop;
  final double top;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final bottom = size.height - _Timeline.axisRow;
    for (final f in [0.0, 0.5, 1.0]) {
      final v = yTop * f;
      final tp = TextPainter(
        text: TextSpan(
            text: v == v.roundToDouble()
                ? v.toStringAsFixed(0)
                : v.toStringAsFixed(1),
            style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final y = bottom - (bottom - top) * f;
      tp.paint(canvas, Offset(size.width - 6 - tp.width, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_ScalePainter old) => old.yTop != yTop || old.top != top;
}

class _PlotPainter extends CustomPainter {
  _PlotPainter({
    required this.report,
    required this.values,
    required this.yTop,
    required this.top,
    required this.selected,
    required this.flags,
    required this.playingElapsed,
    required this.labelStyle,
    required this.line,
    required this.marker,
    required this.surface,
    required this.grid,
  });

  final NightReport report;
  final List<double> values;
  final double yTop;
  final double top;
  final int? selected;
  final bool flags;
  final int? playingElapsed;
  final TextStyle labelStyle;
  final Color line, marker, surface, grid;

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
    final bottom = size.height - _Timeline.axisRow;
    final plotH = bottom - top;
    final total = math.max(1, report.totalSeconds);
    double xOf(num elapsed) => size.width * elapsed / total;

    // Recessive grid: baseline, a midline and the top value.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in [0.0, 0.5, 1.0]) {
      final y = bottom - plotH * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Clock labels on whole hours, thinned so they never collide.
    final first = report.start;
    var hour = DateTime(first.year, first.month, first.day, first.hour)
        .add(const Duration(hours: 1));
    final step = (total / 3600) * 40 > size.width ? 2 : 1;
    var k = 0;
    while (hour.difference(first).inSeconds < total) {
      final x = xOf(hour.difference(first).inSeconds);
      canvas.drawLine(Offset(x, bottom), Offset(x, bottom + 4), gridPaint);
      if (k % step == 0 && x > 16 && x < size.width - 16) {
        final tp = TextPainter(
          text: TextSpan(
              text: '${hour.hour.toString().padLeft(2, '0')}:00',
              style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, bottom + 13 - tp.height / 2));
      }
      hour = hour.add(const Duration(hours: 1));
      k++;
    }

    // The line: one point a minute, already averaged, joined smoothly.
    final pts = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(math.min(size.width, xOf((i + 0.5) * 60)),
            bottom - plotH * (values[i] / yTop).clamp(0.0, 1.0)),
    ];
    if (pts.isNotEmpty) {
      final path = Path()..moveTo(0, pts.first.dy);
      path.lineTo(pts.first.dx, pts.first.dy);
      final m = _monotoneSlopes(pts);
      for (var i = 0; i + 1 < pts.length; i++) {
        final dx = (pts[i + 1].dx - pts[i].dx) / 3;
        path.cubicTo(pts[i].dx + dx, pts[i].dy + m[i] * dx, pts[i + 1].dx - dx,
            pts[i + 1].dy - m[i + 1] * dx, pts[i + 1].dx, pts[i + 1].dy);
      }
      path.lineTo(size.width, pts.last.dy);
      final area = Path.from(path)
        ..lineTo(size.width, bottom)
        ..lineTo(0, bottom)
        ..close();
      canvas.drawPath(area, Paint()..color = line.withValues(alpha: 0.18));
      canvas.drawPath(
          path,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
    }

    // The selected five minutes: a soft band, and a ringed dot on the line.
    final sel = selected;
    if (sel != null && sel < report.bins.length && pts.isNotEmpty) {
      final start = report.bins[sel].startElapsed;
      final end = math.min(start + report.binSeconds, total);
      canvas.drawRect(Rect.fromLTRB(xOf(start), top, xOf(end), bottom),
          Paint()..color = marker.withValues(alpha: 0.10));
      final p = pts[(((start + end) / 2) ~/ 60).clamp(0, pts.length - 1)];
      canvas.drawCircle(p, 6.5, Paint()..color = surface);
      canvas.drawCircle(p, 4.5, Paint()..color = marker);
    }

    if (flags) {
      // Ordinary flags first, so a red one is never hidden behind them.
      final ordered = [...report.clips]
        ..sort((a, b) => (a.worst ? 1 : 0).compareTo(b.worst ? 1 : 0));
      for (final c in ordered) {
        final x = xOf(c.elapsed);
        final colour = c.worst ? BS.worst : marker.withValues(alpha: 0.8);
        final h = c.worst ? 12.0 : 9.0;
        final p = Paint()
          ..color = colour
          ..strokeWidth = c.worst ? 2 : 1.5;
        canvas.drawLine(Offset(x, 4), Offset(x, top), p);
        canvas.drawPath(
            Path()
              ..moveTo(x, 4)
              ..lineTo(x + h, 4 + h / 2)
              ..lineTo(x, 4 + h)
              ..close(),
            Paint()..color = colour);
        if (c.elapsed == playingElapsed) {
          canvas.drawCircle(
              Offset(x + h / 2, 4 + h / 2),
              h,
              Paint()
                ..color = marker
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PlotPainter old) =>
      old.selected != selected ||
      old.playingElapsed != playingElapsed ||
      old.report != report ||
      old.values != values ||
      old.yTop != yTop;
}
