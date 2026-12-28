import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'analysis/night_analyzer.dart';
import 'analysis/trends.dart';
import 'breathing_logo.dart';
import 'bs_theme.dart';
import 'night_activity.dart';
import 'night_analysis.dart';
import 'night_calendar.dart';
import 'night_sync.dart';
import 'paywall.dart';
import 'recorder/mic_alert.dart';
import 'recorder/night_recorder.dart';
import 'shell.dart';
import 'sleep_trend.dart';
import 'storage/night_store.dart';
import 'subscription.dart';
import 'widget_data.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // So the first screen is light or dark as the program was last time.
  await loadRememberedLight().timeout(
    const Duration(seconds: 1),
    onTimeout: () {},
  );
  bsLight.value = startsLight();
  NightRecorder.initForegroundService();
  if (Platform.isIOS) {
    // Reset the marker after process termination, then only refresh when
    // a recording starts or stops, never for every audio tick.
    DateTime? previous;
    widgetLink.recorderChanged(null);
    recorder.addListener(() {
      final start = recorder.startedAt;
      if (start == previous) return;
      previous = start;
      widgetLink.recorderChanged(start);
    });
  }
  // A night the recorder ended by itself (the microphone was taken, by a
  // morning alarm for one) goes to the log and the widgets like any other.
  recorder.onEndedByItself = (_) async {
    await syncNights();
    widgetLink.update();
  };
  subscription.start();
  // The lock screen card follows the recorder from here on.
  NightActivity(recorder).start();
  runApp(const BreatheStrongApp());
}

/// Ten minutes after the room is measured in which nothing is kept: time to
/// talk, say goodnight and settle.
const quietStart = Duration(minutes: 10);

final recorder = NightRecorder(
  config: AnalyzerConfig(quietStartSeconds: quietStart.inSeconds),
);

class BreatheStrongApp extends StatelessWidget {
  const BreatheStrongApp({super.key});

  @override
  Widget build(BuildContext context) {
    // The native screens are light or dark as the program is.
    return ValueListenableBuilder<bool>(
      valueListenable: bsLight,
      builder: (context, _, _) => _app(),
    );
  }

  Widget _app() {
    return MaterialApp(
      title: 'Breathe Strong',
      debugShowCheckedModeBanner: false,
      theme: BS.theme(),
      // In a build with the paywall on, the program opens once the phone
      // confirms a subscription or its free trial.
      home: ListenableBuilder(
        listenable: subscription,
        builder: (context, _) => switch (subscription.access) {
          Access.open => const ProgramShell(),
          // Light or dark as the program was last time.
          Access.checking => Scaffold(
            backgroundColor: shellBackground(startsLight()),
            body: const Center(child: BreathingLogo()),
          ),
          Access.closed => PaywallScreen(subscription: subscription),
        },
      ),
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatClock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

String formatDate(DateTime t) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${t.day} ${months[t.month - 1]} ${t.year}';
}

String formatDuration(int minutes) => minutes < 60
    ? '$minutes min'
    : '${minutes ~/ 60} h ${_two(minutes % 60)} min';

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
      // So the phone can say so if the night loses the microphone.
      await MicAlert.allow();
      await recorder.start();
      if (!mounted) return;
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const RecordingScreen()));
    } on StartFailure catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _starting = false);
      _refresh();
    }
  }

  Widget _step(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BsTile(icon, size: 38),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              text,
              style: const TextStyle(fontSize: 18, height: 1.3),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 17, color: BS.mut, height: 1.3);
    return Scaffold(
      appBar: const BsHeader('Record tonight'),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              children: [
                BsCard(
                  color: BS.logo,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(
                            Icons.bedtime_outlined,
                            color: Colors.white,
                            size: 36,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Ready for bed?',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Use the same spot by your bed each night.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const BsLabel('Before you start'),
                BsCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      _step(
                        Icons.power_outlined,
                        'Plug your phone in and tap Start night.',
                      ),
                      Divider(height: 1, color: BS.line),
                      _step(
                        Icons.phone_iphone,
                        'Lay it face down an arm’s length away, with the '
                        'bottom edge towards you.',
                      ),
                      Divider(height: 1, color: BS.line),
                      _step(
                        Icons.schedule,
                        'Stay quiet for 25 seconds until the phone buzzes.',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'You’ll then have ${quietStart.inMinutes} minutes before '
                    'recording begins. Talk freely: nothing is kept.',
                    style: muted,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'A phone call pauses the recording; it picks up again '
                    'by itself afterwards. If you would rather not be '
                    'rung at all, switch on Sleep Focus or Do Not Disturb. '
                    'That is up to you.',
                    style: muted,
                  ),
                ),
                if (!_batteryExempt) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.battery_alert),
                      title: const Text('Allow unrestricted battery use'),
                      subtitle: const Text(
                        'Stops Android from pausing the recording overnight.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await FlutterForegroundTask.requestIgnoreBatteryOptimization();
                        _refresh();
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  SizedBox(
                    height: 60,
                    child: FilledButton.icon(
                      onPressed: _starting ? null : _start,
                      icon: const Icon(Icons.bedtime_outlined),
                      label: Text(_starting ? 'Starting...' : 'Start night'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text('Clips with talking are deleted.', style: muted),
                ],
              ),
            ),
          ),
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
  Trend _trend = Trend([]);
  int _clipsChecked = 0;
  int _clipsNotSnoring = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final nights = widget.nights ?? await NightStore.list();
    var clips = 0, wrong = 0;
    if (widget.nights == null) {
      for (final n in nights) {
        // Older nights are rescored once, so every night is on one scale.
        NightStore.upgrade(n);
        final marked = NightStore.readFeedback(n);
        if (marked.isNotEmpty) {
          clips += n.clips
              .where((f) => !f.uri.pathSegments.last.startsWith('gasp_'))
              .length;
          wrong += marked.values.where((v) => v == 'not_snoring').length;
        }
      }
    }
    // One point per evening: the calendar's choice of the longest recording.
    final byDay = <DateTime, Night>{};
    for (final n in nights) {
      final s = n.started;
      if (s == null || n.inProgress || n.stats['score'] is! int) continue;
      if (((n.stats['recorded_minutes'] ?? 0) as int) < autoLogMinMinutes) {
        continue;
      }
      final day = nightDay(s);
      final has = byDay[day];
      if (has == null ||
          ((n.stats['recorded_minutes'] ?? 0) as int) >
              ((has.stats['recorded_minutes'] ?? 0) as int)) {
        byDay[day] = n;
      }
    }
    final days = byDay.keys.toList()..sort();
    final trend = Trend([
      for (final d in days)
        NightPoint(d, byDay[d]!.stats['score'] as int, [
          for (final h in (byDay[d]!.stats['hours'] as List?) ?? const [])
            if (h is Map) h.cast<String, dynamic>(),
        ], pauses: (byDay[d]!.stats['possible_pauses'] as num?)?.toInt() ?? 0),
    ]);
    if (!mounted) return;
    setState(() {
      _trend = trend;
      _clipsChecked = clips;
      _clipsNotSnoring = wrong;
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
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => NightScreen(night: night)));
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
      appBar: const BsHeader('My nights'),
      body: nights == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (nights.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'No nights recorded yet.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                if (_trend.attention) ...[
                  AttentionCard(trend: _trend),
                  const SizedBox(height: 14),
                ],
                if (_trend.points.isNotEmpty) ...[
                  TrendCard(
                    trend: _trend,
                    clipsChecked: _clipsChecked,
                    clipsNotSnoring: _clipsNotSnoring,
                  ),
                  const SizedBox(height: 18),
                ],
                NightCalendar(
                  nights: nights,
                  month: month,
                  onMonth: (m) => setState(() => _month = m),
                  onOpen: openNight,
                ),
                const SizedBox(height: 22),
                if (_trend.usualHours.isNotEmpty) ...[
                  UsualNight(trend: _trend),
                  const SizedBox(height: 22),
                ],
                if (inMonth.isNotEmpty) ...[
                  BsLabel(
                    '${_monthNames[month.month - 1]} ${month.year}',
                    trailing: 'Score',
                  ),
                  BsCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(
                      children: [
                        for (final (i, night) in inMonth.indexed) ...[
                          if (i > 0) Divider(height: 1, color: BS.line),
                          _NightRow(
                            night: night,
                            onTap: () => openNight(night),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                SizedBox(
                  height: 60,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => recorder.isRunning
                              ? const RecordingScreen()
                              : const HomeScreen(),
                        ),
                      );
                      _refresh();
                    },
                    icon: const Icon(Icons.bedtime_outlined),
                    label: Text(
                      recorder.isRunning
                          ? 'Recording now: open'
                          : 'Record tonight',
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Wed 16 Dec": the evening a night began.
String formatNightDay(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} ${_monthNames[d.month - 1].substring(0, 3)}';

/// One night in the list: the evening it began, how long and how it went,
/// and its score.
class _NightRow extends StatelessWidget {
  const _NightRow({required this.night, required this.onTap});
  final Night night;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final started = night.started;
    final minutes = (night.stats['recorded_minutes'] ?? 0) as int;
    final label = '${night.stats['label'] ?? ''}';
    final detail = night.inProgress
        ? 'Ended unexpectedly · partial data'
        : [
            formatDuration(minutes),
            if (label.isNotEmpty) label,
            if (night.summary['cut_short'] == true) 'stopped early',
          ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            const BsTile(Icons.bedtime_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    started == null
                        ? night.id
                        : '${formatNightDay(nightDay(started))}, '
                              'from ${formatClock(started)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(detail, style: TextStyle(fontSize: 16, color: BS.mut)),
                ],
              ),
            ),
            if (((night.stats['possible_pauses'] ?? 0) as num) > 0)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: BS.amb,
                  size: 26,
                  semanticLabel: 'Snoring stopped and restarted loudly',
                ),
              ),
            Text(
              '${night.inProgress || stoppedEarly(night) ? '-' : night.stats['score'] ?? '-'}',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: BS.acct,
              ),
            ),
            Icon(Icons.chevron_right, color: BS.acct),
          ],
        ),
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
    // "Stop and see my night" on the lock screen card asks the same
    // question as the button here.
    stopAsked.addListener(_stopAsked);
    WidgetsBinding.instance.addPostFrameCallback((_) => _stopAsked());
    // Keeps the countdown and live level moving while the screen is on.
    _refresh = Timer.periodic(const Duration(seconds: 1), (_) => _onChange());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    stopAsked.removeListener(_stopAsked);
    recorder.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  void _stopAsked() {
    if (!stopAsked.value || !mounted) return;
    stopAsked.value = false;
    if (_stopping || _asking || !recorder.isRunning) return;
    _stop();
  }

  bool _asking = false;

  Future<void> _stop() async {
    if (_asking) return;
    _asking = true;
    final bool? confirmed;
    try {
      confirmed = await _confirmStop();
    } finally {
      _asking = false;
    }
    if (confirmed != true || !mounted) return;
    setState(() => _stopping = true);
    return _finish();
  }

  Future<bool?> _confirmStop() => showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('End the night?'),
      content: const Text('Recording stops and your results are shown.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep recording'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const BsCaps('End night'),
        ),
      ],
    ),
  );

  Future<void> _finish() async {
    final night = await recorder.stop();
    // A real night goes into the log by itself; a short test does not.
    await syncNights();
    // The widgets show the new night's score.
    widgetLink.update();
    if (!mounted) return;
    if (night == null) {
      Navigator.of(context).pop();
    } else {
      // Read it back so the results show whether it reached the log.
      final shown = NightStore.load(night.dir) ?? night;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => NightScreen(night: shown)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final analyzer = recorder.analyzer;
    final started = recorder.startedAt;
    const dim = TextStyle(color: Color(0xFFAEB8C9), fontSize: 19, height: 1.4);

    // The countdown of the quiet start, drawn large; null at other stages.
    String? countdown;
    String headline;
    String detail;
    if (analyzer == null) {
      headline = 'Stopped';
      detail = '';
    } else if (recorder.micInterrupted) {
      headline = 'Microphone paused';
      detail =
          'Another app or a call is using it. Recording picks up '
          'again by itself.';
    } else if (!analyzer.calibrated) {
      // The phone is face down by now, so there is nothing to count down
      // on screen: the buzz is what tells him.
      headline = 'Put the phone face down';
      detail = 'Stay quiet until the phone buzzes.';
    } else if (analyzer.phase == AnalyzerPhase.waiting) {
      final left = analyzer.quietSecondsLeft;
      headline = 'Say goodnight';
      countdown = '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}';
      detail = 'Nothing is being recorded yet.';
    } else if (analyzer.phase == AnalyzerPhase.calibrating) {
      headline = 'Starting';
      detail = 'Recording starts in ${analyzer.secondsUntilRecording} s.';
    } else {
      headline = 'Recording';
      final level = analyzer.lastDbRel;
      detail =
          '${analyzer.stats.candidateEvents} loud sounds, '
          '${analyzer.stats.snoreEvents} snores flagged'
          '${level == null ? '' : ' - now ${level.toStringAsFixed(0)} dB above the room'}';
    }

    // The system back gesture must not leave a night running unseen.
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: BS.night,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(flex: 2),
                Center(
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: const BoxDecoration(
                      color: Color(0xFF1C2340),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      recorder.micInterrupted
                          ? Icons.mic_off_outlined
                          : Icons.bedtime_outlined,
                      color: const Color(0xFF8FBBFF),
                      size: 48,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFDDE5F5),
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (countdown != null) ...[
                  const SizedBox(height: 6),
                  const Text(
                    'Recording starts in',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFFAEB8C9), fontSize: 22),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    countdown,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 80,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(detail, textAlign: TextAlign.center, style: dim),
                if (started != null && countdown == null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Started ${formatClock(started)}',
                    textAlign: TextAlign.center,
                    style: dim,
                  ),
                ],
                const Spacer(flex: 2),
                const Text(
                  'You can lock your screen. Leave the app open and keep '
                  'your phone plugged in.',
                  textAlign: TextAlign.center,
                  style: dim,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 60,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0xFF141A2E),
                      side: const BorderSide(color: Color(0xFF39425E)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: _stopping || analyzer == null ? null : _stop,
                    child: Text(
                      _stopping ? 'Saving...' : 'End night',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
