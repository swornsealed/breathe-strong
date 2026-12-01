import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'analysis/night_analyzer.dart';
import 'night_analysis.dart';
import 'night_calendar.dart';
import 'night_sync.dart';
import 'recorder/night_recorder.dart';
import 'shell.dart';
import 'storage/night_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  NightRecorder.initForegroundService();
  runApp(const BreatheStrongApp());
}

final recorder = NightRecorder();

class BreatheStrongApp extends StatelessWidget {
  const BreatheStrongApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Breathe Strong',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3F6C8C),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const ProgramShell(),
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatClock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

String formatDate(DateTime t) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${t.day} ${months[t.month - 1]} ${t.year}';
}

String formatDuration(int minutes) =>
    minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h ${_two(minutes % 60)} min';

// ---------------------------------------------------------------- Home

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _starting = false;
  bool _batteryExempt = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    var exempt = true;
    if (Platform.isAndroid) {
      exempt = await FlutterForegroundTask.isIgnoringBatteryOptimizations;
    }
    if (!mounted) return;
    setState(() => _batteryExempt = exempt);
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    try {
      await recorder.start();
      if (!mounted) return;
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RecordingScreen()));
    } on StartFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _starting = false);
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Record a night')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SizedBox(
            height: 72,
            child: FilledButton.icon(
              onPressed: _starting ? null : _start,
              icon: const Icon(Icons.bedtime),
              label: Text(_starting ? 'Starting...' : 'Start night',
                  style: const TextStyle(fontSize: 22)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Plug the phone in, tap Start night, then lay it face down near '
            'the bed. Stay quiet for the first 25 seconds while it measures '
            'the room.',
            style: theme.textTheme.bodyMedium,
          ),
          if (!_batteryExempt) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.battery_alert),
                title: const Text('Allow unrestricted battery use'),
                subtitle: const Text(
                    'Stops Android from pausing the recording overnight.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  await FlutterForegroundTask
                      .requestIgnoreBatteryOptimization();
                  _refresh();
                },
              ),
            ),
          ],
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- Nights

/// Every recorded night: a month calendar with each night's score, and the
/// list of that month's nights underneath.
class NightsScreen extends StatefulWidget {
  const NightsScreen({super.key, this.nights});

  /// Already-loaded nights, so the screen can be shown without reading files.
  final List<Night>? nights;

  @override
  State<NightsScreen> createState() => _NightsScreenState();
}

class _NightsScreenState extends State<NightsScreen> {
  List<Night>? _nights;
  DateTime? _month;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final nights = widget.nights ?? await NightStore.list();
    if (!mounted) return;
    setState(() {
      _nights = nights;
      // Open on the month of the most recent night.
      final latest = nights.isEmpty ? null : nights.first.started;
      _month ??= latest == null ? DateTime.now() : nightDay(latest);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nights = _nights;
    final month = _month ?? DateTime.now();
    Future<void> openNight(Night night) async {
      await Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => SummaryScreen(night: night)));
      _refresh();
    }

    // Nights with no readable start date are listed under every month so
    // they can still be opened.
    final inMonth = (nights ?? const <Night>[]).where((n) {
      final s = n.started;
      if (s == null) return true;
      final d = nightDay(s);
      return d.year == month.year && d.month == month.month;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Sleep')),
      body: nights == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SizedBox(
                  height: 64,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => recorder.isRunning
                              ? const RecordingScreen()
                              : const HomeScreen()));
                      _refresh();
                    },
                    icon: const Icon(Icons.bedtime),
                    label: Text(
                        recorder.isRunning
                            ? 'Recording now: open'
                            : 'Record tonight',
                        style: const TextStyle(fontSize: 20)),
                  ),
                ),
                const SizedBox(height: 20),
                if (nights.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('No nights recorded yet.',
                        style: theme.textTheme.bodyMedium),
                  ),
                NightCalendar(
                  nights: nights,
                  month: month,
                  onMonth: (m) => setState(() => _month = m),
                  onOpen: openNight,
                ),
                const SizedBox(height: 16),
                for (final night in inMonth)
                  Card(
                    child: ListTile(
                      title: Text(night.started == null
                          ? night.id
                          : '${formatDate(nightDay(night.started!))}, '
                              'from ${formatClock(night.started!)}'),
                      subtitle: Text(night.inProgress
                          ? 'Ended unexpectedly - partial data'
                          : '${night.stats['label'] ?? ''} - '
                              '${formatDuration((night.stats['recorded_minutes'] ?? 0) as int)}'),
                      trailing: Text('${night.stats['score'] ?? '-'}',
                          style: theme.textTheme.headlineSmall),
                      onTap: () => openNight(night),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ----------------------------------------------------------- Recording

class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key});

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> {
  bool _stopping = false;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    recorder.addListener(_onChange);
    // Keeps the countdown and live level moving while the screen is on.
    _refresh = Timer.periodic(const Duration(seconds: 1), (_) => _onChange());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    recorder.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  Future<void> _stop() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End the night?'),
        content: const Text('Recording stops and your results are shown.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep recording')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('End night')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _stopping = true);
    final night = await recorder.stop();
    // A real night goes into the log by itself; a short test does not.
    await syncNights();
    if (!mounted) return;
    if (night == null) {
      Navigator.of(context).pop();
    } else {
      // Read it back so the results show whether it reached the log.
      final shown = NightStore.load(night.dir) ?? night;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => SummaryScreen(night: shown)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final analyzer = recorder.analyzer;
    final started = recorder.startedAt;
    final theme = Theme.of(context);
    final dim = theme.textTheme.bodyLarge?.copyWith(color: Colors.white60);

    String headline;
    String detail;
    if (analyzer == null) {
      headline = 'Stopped';
      detail = '';
    } else if (recorder.micInterrupted) {
      headline = 'Microphone paused';
      detail = 'Another app or a call is using it. Recording picks up '
          'again by itself.';
    } else if (analyzer.phase == AnalyzerPhase.settling) {
      headline = 'Put the phone face down';
      detail = 'Measuring starts in ${analyzer.secondsUntilRecording} s.';
    } else if (analyzer.phase == AnalyzerPhase.calibrating) {
      headline = 'Measuring the room';
      detail = 'Stay quiet for ${analyzer.secondsUntilRecording} s.';
    } else {
      headline = 'Recording';
      final level = analyzer.lastDbRel;
      detail = '${analyzer.stats.candidateEvents} loud sounds, '
          '${analyzer.stats.snoreEvents} snores flagged'
          '${level == null ? '' : ' - now ${level.toStringAsFixed(0)} dB above the room'}';
    }

    // The system back gesture must not leave a night running unseen.
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Text(headline,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(color: Colors.white70)),
                const SizedBox(height: 12),
                Text(detail, textAlign: TextAlign.center, style: dim),
                const SizedBox(height: 12),
                if (started != null)
                  Text('Started ${formatClock(started)}',
                      textAlign: TextAlign.center, style: dim),
                const Spacer(),
                Text(
                  'You can lock the screen. Keep the phone plugged in and '
                  'do not swipe the app away.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.white38),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 60,
                  child: OutlinedButton(
                    onPressed: _stopping || analyzer == null ? null : _stop,
                    child: Text(_stopping ? 'Saving...' : 'End night',
                        style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- Summary

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({super.key, required this.night});

  final Night night;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  bool _busy = false;

  Night get night => widget.night;

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _export({required bool share}) async {
    setState(() => _busy = true);
    // iPads anchor the share sheet to a rectangle on screen.
    final box = context.findRenderObject() as RenderBox?;
    final origin =
        box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final bytes = NightStore.zip(night);
      final name = '${night.id}.zip';
      if (share) {
        final tmp = File('${(await getTemporaryDirectory()).path}/$name');
        await tmp.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(ShareParams(
          files: [XFile(tmp.path, mimeType: 'application/zip')],
          subject: name,
          sharePositionOrigin: origin,
        ));
      } else {
        final saved = await FilePicker.saveFile(
          fileName: name,
          bytes: bytes,
          mimeType: 'application/zip',
        );
        if (saved != null) _say('Saved $name');
      }
    } catch (e) {
      _say('Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addToLog() async {
    final started = night.started;
    final score = night.stats['score'];
    if (started == null || score is! int) return;
    setState(() => _busy = true);
    final how = await logNight(night);
    if (mounted) setState(() => _busy = false);
    _say(how != null
        ? 'Added to your Breathe Strong log for the night of '
            '${formatDate(nightDay(started))}'
        : 'Couldn’t reach your log just now. It will be added by itself '
            'next time the program is open, or enter $score in Log.');
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this night?'),
        content: const Text('The CSV and clips are removed from the phone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    NightStore.delete(night);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = night.stats;
    final score = stats['score'];
    final minutes = (stats['recorded_minutes'] ?? 0) as int;
    final clips = night.clips;
    final lost = ((stats['silenced_seconds'] ?? 0) as int) +
        ((stats['gap_seconds'] ?? 0) as int);

    Widget line(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
              Text(value, style: theme.textTheme.titleMedium),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(night.started == null
            ? 'Night'
            : 'Night of ${formatDate(night.started!)}'),
        actions: [
          IconButton(
              onPressed: _delete,
              tooltip: 'Delete night',
              icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Text('${score ?? '-'}',
                style: theme.textTheme.displayLarge
                    ?.copyWith(fontWeight: FontWeight.w600)),
          ),
          Center(
            child: Text(
              night.inProgress
                  ? 'Recording ended unexpectedly'
                  : '${stats['label'] ?? 'No data'}',
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              'Snore score: percent of minutes with snoring',
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 24),
          line('Recorded', formatDuration(minutes)),
          line('Minutes with snoring', '${stats['snoring_minutes'] ?? 0}'),
          // Sounds that were loud and long enough; a snore needs three in rhythm.
          line('Loud sounds heard', '${stats['candidate_events'] ?? 0}'),
          line('Snores flagged', '${stats['snore_events'] ?? 0}'),
          line('Snores per hour', '${stats['snores_per_hour'] ?? 0}'),
          line('Loudest sound',
              '${stats['loudest_db_above_floor'] ?? 0} dB above room'),
          line('Room noise floor',
              '${night.summary['noise_floor_dbfs'] ?? '-'} dBFS'),
          line('Clips saved', '${clips.length}'),
          if (lost > 0)
            line('Microphone unavailable', formatDuration((lost / 60).ceil())),
          const SizedBox(height: 24),
          if (minutes > 0) ...[
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => NightAnalysisScreen(night: night))),
              icon: const Icon(Icons.insights),
              label: const Text('See the night in detail'),
            ),
            const SizedBox(height: 10),
          ],
          if (!night.inProgress && minutes > 0) ...[
            if (night.summary['logged'] == 'sent')
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.check_circle_outline),
                title: Text('In your Breathe Strong log'),
              )
            else ...[
              if (night.summary['logged'] == 'kept')
                Text(
                    'Your log already had a score from another source for '
                    'this night, so it was left as it was.',
                    style: theme.textTheme.bodySmall)
              else if (minutes < autoLogMinMinutes)
                Text(
                    'Short recordings are treated as tests and are not added '
                    'to your log by themselves.',
                    style: theme.textTheme.bodySmall),
              const SizedBox(height: 6),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : _addToLog,
                icon: const Icon(Icons.playlist_add_check),
                label: Text(night.summary['logged'] == 'kept'
                    ? 'Replace it with this score'
                    : 'Add score to my Breathe Strong log'),
              ),
            ],
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(share: false),
            icon: const Icon(Icons.save_alt),
            label: const Text('Save ZIP to phone storage'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _export(share: true),
            icon: const Icon(Icons.ios_share),
            label: const Text('Share ZIP'),
          ),
          const SizedBox(height: 10),
          Text(
            'The ZIP holds night.csv (one line per second), summary.json and '
            'the clips. Possible snores are flagged by sound pattern only; '
            'this is a test tool, not a medical device.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
