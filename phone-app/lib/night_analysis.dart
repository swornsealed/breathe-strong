import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'analysis/night_report.dart';
import 'analysis/sound_labels.dart';
import 'bs_theme.dart';
import 'main.dart';
import 'night_calendar.dart';
import 'night_sync.dart';
import 'sound_classifier.dart';
import 'storage/night_store.dart';

String _span(int minutes) => minutes < 60
    ? '$minutes min'
    : '${minutes ~/ 60} h ${minutes % 60 == 0 ? '' : '${minutes % 60} min'}'
          .trim();

/// One finished night, read top to bottom: what happened in a sentence, how
/// loud it was, when it happened, what it sounded like, and the detail
/// behind it for anyone who wants it.
class NightScreen extends StatefulWidget {
  const NightScreen({super.key, required this.night, this.report});

  final Night night;

  /// Already-parsed data, so the screen can be shown without reading files.
  final NightReport? report;

  @override
  State<NightScreen> createState() => _NightScreenState();
}

class _NightScreenState extends State<NightScreen> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _doneSub;
  NightReport? _report;
  String? _error;
  int? _selected;
  String? _playing;
  bool _busy = false;
  bool _allClips = false;

  /// Labels as saved, and as being changed before Save.
  Map<String, String> _feedback = {};
  Map<String, String> _draft = {};

  /// The phone's guess for each clip, when it has a classifier.
  Map<String, Suggestion?> _suggest = {};

  Night get night => widget.night;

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
    // Playing a clip sets the phone's audio up as for a call; hand it back
    // once the player has let go, unless a night is being recorded.
    final running = recorder.isRunning;
    _player.dispose().whenComplete(() {
      if (!running) SoundClassifier.handBack();
    });
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final report = widget.report ?? NightStore.readReport(night);
      if (report == null) throw 'There is no data for this night';
      final feedback = widget.report == null
          ? NightStore.readFeedback(night)
          : <String, String>{};
      if (!mounted) return;
      setState(() {
        _report = report;
        _feedback = feedback;
        _draft = Map.of(feedback);
        _suggest = widget.report == null
            ? NightStore.readSuggestions(night) ?? {}
            : {};
      });
      if (widget.report == null && NightStore.readSuggestions(night) == null) {
        _classify();
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Asks the phone what each clip sounds like. Runs once per night.
  Future<void> _classify() async {
    final found = await SoundClassifier.suggest(
      night.clips.map((f) => f.path).toList(),
    );
    if (found == null || !mounted) return;
    NightStore.writeSuggestions(night, found);
    setState(() => _suggest = found);
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Where clips play: the loudspeaker, or the earpiece held to the ear for
  /// someone who would rather the room did not hear his snoring. The choice
  /// is kept while the app is open. The loudspeaker is the default.
  static bool speakerOn = true;

  /// Sends playback to the loudspeaker or the earpiece. Recording leaves an
  /// iPhone's audio set up as for a call, which plays through the earpiece
  /// unless it is told otherwise, so the route is stated outright each time.
  /// Headphones, when connected, take the sound either way. Never changed
  /// while a night is being recorded, which needs the microphone set-up.
  Future<void> _applyRoute() async {
    if (recorder.isRunning) return;
    try {
      final context = AudioContextConfig(
        route: speakerOn
            ? AudioContextConfigRoute.speaker
            : AudioContextConfigRoute.earpiece,
      ).build();
      await AudioPlayer.global.setAudioContext(context);
      await _player.setAudioContext(context);
    } catch (_) {
      // Better to play through whatever the phone picks than not to play.
    }
  }

  Future<void> _switchRoute() async {
    setState(() => speakerOn = !speakerOn);
    await _applyRoute();
    _say(
      speakerOn
          ? 'Playing through the speaker'
          : 'Playing through the earpiece',
    );
  }

  Widget _bar() => ClipPlayBar(
    player: _player,
    speakerOn: speakerOn,
    onSwitch: _switchRoute,
  );

  Future<void> _toggle(ClipMark clip) async {
    try {
      if (_playing == clip.path) {
        await _player.stop();
        if (mounted) setState(() => _playing = null);
        return;
      }
      await _player.stop();
      if (!File(clip.path).existsSync()) throw 'The clip file is missing';
      await _applyRoute();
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
      _say('Couldn’t play the clip: $e');
    }
  }

  /// Changes a clip's label. Nothing is rescored until Save.
  void _label(String clip, SoundLabel? label) {
    setState(() {
      if (label == null || label == SoundLabel.snoring) {
        _draft.remove(clip);
      } else {
        _draft[clip] = label.key;
      }
    });
  }

  bool get _unsaved =>
      _draft.length != _feedback.length ||
      _draft.entries.any((e) => _feedback[e.key] != e.value);

  /// Saves the labels and works the night out again from them: every run
  /// that wasn't plain snoring leaves the score. If the night was in the
  /// log, the new score replaces it.
  Future<void> _save() async {
    setState(() => _feedback = Map.of(_draft));
    NightStore.writeFeedback(night, _feedback);
    // A screen given its data up front (a preview) has nothing to rescore.
    if (widget.report != null) return;
    final wasLogged = night.summary['logged'] == 'sent';
    final before = night.stats['score'];
    final report = NightStore.rescore(night);
    if (report == null || !mounted) return;
    setState(() => _report = report);
    if (report.score == before) {
      // Relabelling may change the minute counts without changing a rounded score.
      if (wasLogged && night.summary['logged'] == null) {
        await logNight(night, auto: true);
        if (!mounted) return;
        setState(() {});
      }
      _say('Labels saved. The score stays at ${report.score}.');
      return;
    }
    if (wasLogged) {
      final how = await logNight(night, auto: true);
      if (mounted) setState(() {});
      _say(
        how == 'sent'
            ? 'Labels saved. Score is now ${report.score}, in your log too.'
            : 'Labels saved. Score is now ${report.score}. Your log will be '
                  'updated next time the program is open.',
      );
    } else {
      _say('Labels saved. Score is now ${report.score}.');
    }
  }

  Future<void> _export({required bool share}) async {
    setState(() => _busy = true);
    // iPads anchor the share sheet to a rectangle on screen.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final bytes = NightStore.zip(night);
      final name = '${night.id}.zip';
      if (share) {
        final tmp = File('${(await getTemporaryDirectory()).path}/$name');
        await tmp.writeAsBytes(bytes, flush: true);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(tmp.path, mimeType: 'application/zip')],
            subject: name,
            sharePositionOrigin: origin,
          ),
        );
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
    _say(
      how != null
          ? 'Added to your Breathe Strong log for the night of '
                '${formatDate(nightDay(started))}'
          : 'Couldn’t reach your log just now. It will be added by itself '
                'next time the program is open, or enter $score in Log.',
    );
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const BsCaps('Delete this night?'),
        content: const Text('Its data and clips are removed from the phone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const BsCaps('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    NightStore.delete(night);
    if (mounted) Navigator.of(context).pop();
  }

  String _clock(int elapsed) => formatClock(_report!.timeAt(elapsed));

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final started = night.started;
    return Scaffold(
      appBar: BsHeader(
        // "Last night" for the night just gone, the plain word otherwise.
        started != null &&
                DateTime.now().difference(started) < const Duration(hours: 36)
            ? 'Last night'
            : 'Night',
        actions: [
          IconButton(
            onPressed: _delete,
            tooltip: 'Delete night',
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Couldn’t read this night’s data.\n$_error',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : report == null
          ? const Center(child: CircularProgressIndicator())
          : report.recordedMinutes == 0
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'This recording ended before anything was '
                  'measured.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : _body(Theme.of(context), report),
    );
  }

  /// Whole minutes the microphone was lost to a call or another app and
  /// then came back.
  static int _lostMinutes(Night n) {
    final s = n.summary['mic_lost_seconds'];
    return s is num ? (s / 60).round() : 0;
  }

  /// The night in up to three plain sentences.
  List<String> _story(NightReport r) {
    if (r.snoringMinutes == 0) {
      return ['No snoring flagged in ${_span(r.recordedMinutes)}.'];
    }
    final out = [
      'Snoring detected in ${r.snoringMinutes} of ${r.recordedMinutes} recorded minutes.',
    ];
    final worst = r.worstHour;
    if (worst != null) {
      out.add(
        'Worst between ${_clock(worst.start * 60)} and '
        '${_clock((worst.start + 60) * 60)}.',
      );
    }
    final quiet = r.longestQuiet;
    if (quiet.minutes >= 20) {
      out.add(
        'Longest quiet spell: ${_span(quiet.minutes)}, '
        'from ${_clock(quiet.start * 60)}.',
      );
    }
    return out;
  }

  Widget _body(ThemeData theme, NightReport report) {
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final sel = _selected == null ? null : report.bins[_selected!];
    final selClip = sel == null
        ? null
        : report.nearestClip(
            sel.startElapsed + report.binSeconds ~/ 2,
            within: report.binSeconds ~/ 2,
          );
    final playingElapsed = report.clips
        .where((c) => c.path == _playing)
        .map((c) => c.elapsed)
        .firstOrNull;
    final anyWorst = report.clips.any((c) => c.worst);
    final worstClips = report.clips.where((c) => c.worst).toList();
    final shownClips = _allClips || worstClips.isEmpty
        ? report.clips
        : worstClips;
    final checkedWrong = report.clips
        .where(
          (c) =>
              SoundLabel.of(_feedback[c.name]) != null &&
              SoundLabel.of(_feedback[c.name]) != SoundLabel.snoring,
        )
        .length;
    // Clips the phone thinks aren't snoring that nobody has labelled yet.
    final toCheck = [
      for (final c in report.clips)
        if (!_feedback.containsKey(c.name) &&
            (_suggest[c.name]?.label ?? SoundLabel.snoring) !=
                SoundLabel.snoring)
          c,
    ];
    final minutes = report.recordedMinutes;
    final lost =
        ((night.stats['silenced_seconds'] ?? 0) as int) +
        ((night.stats['gap_seconds'] ?? 0) as int);

    void pick(int index) => setState(() => _selected = index);

    String describe(ClipMark c) {
      final parts = <String>[
        if (c.peakDb != null && c.peakDb! > 0)
          'loudest ${c.peakDb!.toStringAsFixed(0)} dB above the room',
        if (c.runSeconds != null)
          'a run of ${c.runSeconds! < 90 ? '${c.runSeconds} s' : '${(c.runSeconds! / 60).round()} min'}',
      ];
      final s = parts.join(' · ');
      return s.isEmpty ? '' : s[0].toUpperCase() + s.substring(1);
    }

    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label, style: muted)),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        // 1. What happened.
        if (night.started != null)
          BsLabel(
            formatNightDay(nightDay(night.started!)),
            trailing: formatDuration(report.recordedMinutes),
          ),
        if (stoppedEarly(night))
          // Too little of the night to score: say so instead of showing a
          // low number that would read as a quiet night.
          BsCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recording stopped early',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  'The phone listened from ${_clock(0)} to '
                  '${_clock(report.totalSeconds)} and then lost the '
                  'microphone, most often to a call, an alarm or another '
                  'app. That is too little of the night to score.',
                  style: const TextStyle(fontSize: 18, height: 1.3),
                ),
              ],
            ),
          )
        else
        BsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Snore score',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Semantics(
                    label: 'Snore score ${report.score}',
                    excludeSemantics: true,
                    child: Text(
                      '${report.score}',
                      style: TextStyle(
                        fontSize: 60,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1,
                        color: BS.acct,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      scoreLabel(report.score),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              ScoreScale(score: report.score),
              Text(
                '${_clock(0)} to ${_clock(report.totalSeconds)} · '
                'score from 0 to 100',
                style: muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        if (_lostMinutes(night) > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 2),
            child: Text(
              'The microphone was in use elsewhere for about '
              '${_lostMinutes(night)} min. Nothing was recorded then.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
        if (report.louderRoomMinutes > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 2),
            child: Text(
              'The room was louder than at the start for about '
              '${_span(report.louderRoomMinutes)} (rain or a fan, for '
              'example). Snoring was still picked up then, but quieter '
              'snoring may have been hidden.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
        for (final line in _story(report))
          Padding(
            padding: const EdgeInsets.only(bottom: 3, left: 2),
            child: Text(line, style: theme.textTheme.bodyLarge),
          ),
        if (toCheck.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: BS.amb),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(14),
            child: Text(
              'Check last night’s sounds: the phone thinks '
              '${toCheck.length == 1 ? 'one clip isn’t' : '${toCheck.length} clips aren’t'} '
              'snoring. Listen under Saved clips, then save.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
        const SizedBox(height: 22),

        // 2. How loud.
        const BsLabel('How loud'),
        _LoudnessBar(report: report),
        const SizedBox(height: 24),

        // 3. When.
        const BsLabel('Through the night'),
        Text(
          'Tap the line to see a time.'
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
          onBin: pick,
          onClip: _toggle,
          semantics: 'Line chart of snores a minute through the night',
        ),
        if (sel != null) ...[
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_clock(sel.startElapsed)} to '
                    '${_clock(math.min(sel.startElapsed + report.binSeconds, report.totalSeconds))}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sel.okSeconds == 0
                        ? 'Nothing measured in this time.'
                        : sel.snores == 0
                        ? 'No snoring.'
                        : '${sel.snores} snores · loudest '
                              '${sel.peakDb?.toStringAsFixed(0) ?? '-'} dB above the room',
                  ),
                  if (selClip != null) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      style: BS.quiet,
                      onPressed: () => _toggle(selClip),
                      icon: Icon(
                        _playing == selClip.path
                            ? Icons.stop
                            : Icons.play_arrow,
                      ),
                      label: Text(
                        _playing == selClip.path
                            ? 'Stop'
                            : 'Play the clip from ${_clock(selClip.elapsed)}',
                      ),
                    ),
                    if (_playing == selClip.path) _bar(),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),

        // 4. What it sounded like.
        if (report.clips.isEmpty && NightStore.clipsExpired(night)) ...[
          Text(
            'Recordings are removed after ${NightStore.clipDays} days. '
            'The scores for this night are kept.',
            style: muted,
          ),
          const SizedBox(height: 24),
        ],
        if (report.clips.isNotEmpty) ...[
          BsLabel(
            _allClips || worstClips.isEmpty
                ? 'Saved clips'
                : 'Saved clips: the worst of the night',
            trailing:
                '${report.clips.length} ${report.clips.length == 1 ? 'clip' : 'clips'}',
          ),
          Text(
            'Ten seconds each. If one isn’t just snoring, tap Not '
            'snoring? and say what it was. When you save, those runs of '
            'sound are taken out of the score.',
            style: muted,
          ),
          const SizedBox(height: 6),
          BsCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final (i, c) in shownClips.indexed) ...[
                  if (i > 0) Divider(height: 1, color: BS.line),
                  _ClipRow(
                    time: _clock(c.elapsed),
                    detail: describe(c),
                    worst: c.worst
                        ? 'Among the ${c.worstFor.join(' and ')}'
                        : null,
                    playing: _playing == c.path,
                    label: SoundLabel.of(_draft[c.name]),
                    suggestion: _suggest[c.name],
                    onPlay: () => _toggle(c),
                    onLabel: (l) => _label(c.name, l),
                    bar: _playing == c.path ? _bar() : null,
                  ),
                ],
              ],
            ),
          ),
          if (!_allClips &&
              worstClips.isNotEmpty &&
              report.clips.length > worstClips.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _allClips = true),
                child: Text('Show all ${report.clips.length} clips'),
              ),
            ),
          if (((night.summary['clips_withheld_voice'] ?? 0) as num) > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${night.summary['clips_withheld_voice']} '
                '${night.summary['clips_withheld_voice'] == 1 ? 'recording was' : 'recordings were'} '
                'deleted because the phone heard a voice.',
                style: muted,
              ),
            ),
          if (checkedWrong > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$checkedWrong of ${report.clips.length} clips marked as not '
                'snoring.${report.notSnoringSnores == 0 ? '' : ' '
                          '${report.notSnoringSnores} '
                          '${report.notSnoringSnores == 1 ? 'sound' : 'sounds'} '
                          'from those runs left out of the score.'}',
                style: muted,
              ),
            ),
          if (_unsaved)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              // The program's buttons are full width, so the button sits
              // under the note, not beside it.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Labels changed, not saved yet.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _save,
                    child: const BsCaps('Save and update score'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),
        ],

        // 5. Only when there is something to say.
        if (report.chokingClips > 0) ...[
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: BS.amb),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(14),
            child: Text(
              '${report.chokingClips == 1 ? 'One sound' : '${report.chokingClips} sounds'} '
              'labelled as choking or gasping. A phone can’t tell what '
              'caused them. If it happens often, or someone has seen you '
              'choke or stop breathing in your sleep, tell your GP.',
              style: theme.textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (report.pauses.isNotEmpty) ...[
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outline),
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 10),
                      child: Icon(
                        Icons.warning_amber_rounded,
                        color: BS.amb,
                        size: 30,
                        semanticLabel: 'Attention',
                      ),
                    ),
                    Expanded(
                      child: Text(
                        report.pauses.length == 1
                            ? 'Once, snoring stopped and restarted loudly'
                            : '${report.pauses.length} times, snoring '
                                  'stopped and restarted loudly',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                for (final line in [
                  'A phone cannot tell whether breathing stopped.',
                  report.pauses.any((p) => p.clip != null)
                      ? 'Listen. If you hear a gasp or choke, tell your GP.'
                      : 'Been heard gasping or choking in your sleep? Tell '
                            'your GP.',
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
                for (final p in report.pauses)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (p.clip != null)
                          IconButton(
                            onPressed: () => _toggle(p.clip!),
                            iconSize: 40,
                            padding: EdgeInsets.zero,
                            tooltip: _playing == p.clip!.path
                                ? 'Stop'
                                : 'Play the sound from '
                                      '${_clock(p.restartElapsed)}',
                            icon: Icon(
                              _playing == p.clip!.path
                                  ? Icons.stop_circle
                                  : Icons.play_circle,
                              color: theme.colorScheme.primary,
                            ),
                          )
                        else
                          const SizedBox(width: 40),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _clock(p.restartElapsed),
                                style: theme.textTheme.titleMedium,
                              ),
                              Text(
                                'Silent ${p.seconds - 1} s, then '
                                '${(p.restartDb - p.usualDb).round()} dB '
                                'louder',
                                style: muted,
                              ),
                              if (p.clip != null && _playing == p.clip!.path)
                                _bar(),
                              if (p.clip != null)
                                _LabelControl(
                                  label: SoundLabel.of(_draft[p.clip!.name]),
                                  suggestion: _suggest[p.clip!.name],
                                  onLabel: (l) => _label(p.clip!.name, l),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // What the phone answered when asked to buzz at the start, so a
        // missing buzz can be traced.
        if (night.summary['buzz'] != null) ...[
          Text('Start buzz: ${night.summary['buzz']}', style: muted),
          const SizedBox(height: 10),
        ],

        // 6. In the log.
        if (!night.inProgress)
          if (night.summary['logged'] == 'sent')
            Row(
              children: [
                Icon(Icons.check_circle_outline, size: 20, color: BS.air),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('In your Breathe Strong log', style: muted),
                ),
              ],
            )
          else ...[
            if (night.summary['logged'] == 'kept')
              Text(
                'Your log already had a score from another source for '
                'this night, so it was left as it was.',
                style: muted,
              )
            else if (minutes < autoLogMinMinutes)
              Text(
                'Short recordings are treated as tests and are not added '
                'to your log by themselves.',
                style: muted,
              ),
            const SizedBox(height: 6),
            FilledButton.tonalIcon(
              style: BS.quiet,
              onPressed: _busy ? null : _addToLog,
              icon: const Icon(Icons.playlist_add_check),
              label: Text(
                night.summary['logged'] == 'kept'
                    ? 'Replace it with this score'
                    : 'Add score to my Breathe Strong log',
              ),
            ),
          ],
        const SizedBox(height: 12),

        // 7. Everything else, out of the way.
        Theme(
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            title: const Text('More detail'),
            children: [
              fact(
                'Recorded',
                '${_clock(0)} to ${_clock(report.totalSeconds)}',
              ),
              if (report.firstSnoreMinute != null)
                fact('First snoring after', _span(report.firstSnoreMinute!)),
              fact('Snores flagged', '${report.snores}'),
              if (report.coughClips > 0)
                fact('Coughs labelled', '${report.coughClips}'),
              if (report.chokingClips > 0)
                fact('Choking or gasping labelled', '${report.chokingClips}'),
              if (report.noiseClips > 0)
                fact('Other noise labelled', '${report.noiseClips}'),
              fact(
                'Loud sounds heard',
                '${night.stats['candidate_events'] ?? '-'}',
              ),
              fact(
                'Loudest sound',
                '${report.maxPeakDb.toStringAsFixed(0)} dB above the room',
              ),
              // The quiet room is the zero every loudness here is counted
              // from. The microphone's own raw figure for it means nothing
              // to a reader, so it stays in the exported file only.
              fact('Your quiet room', '0 dB: the starting point'),
              if (lost > 0)
                fact('Microphone unavailable', _span((lost / 60).ceil())),
              const SizedBox(height: 14),
              const Align(
                alignment: Alignment.centerLeft,
                child: BsLabel('Hour by hour'),
              ),
              Table(
                columnWidths: const {0: FlexColumnWidth(1.4)},
                children: [
                  TableRow(
                    children: [
                      for (final h in ['Hour', 'Snores', 'Minutes flagged'])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(h, style: muted),
                        ),
                    ],
                  ),
                  for (final h in report.hours)
                    TableRow(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                      ),
                      children: [
                        for (final cell in [
                          '${formatClock(h.hourStart)} to '
                              '${formatClock(h.hourStart.add(const Duration(hours: 1)))}',
                          '${h.snores}',
                          '${h.snoringMinutes} of ${(h.okSeconds / 60).ceil()}',
                        ])
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(cell),
                          ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _export(share: false),
                icon: const Icon(Icons.save_alt),
                label: const Text('Save the data to this phone'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _export(share: true),
                icon: const Icon(Icons.ios_share),
                label: const Text('Share the data'),
              ),
              const SizedBox(height: 8),
              Text(
                'A ZIP with one line of measurements a second and the '
                'clips. Snoring is flagged by sound pattern only; this is '
                'not a medical device.',
                style: muted,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Where a score sits on the scale everyone already reads: green, yellow,
/// orange, red, the same bands and colours as the program's Sleep screen
/// (quiet under 5, light to 14, moderate to 29, heavy from 30; 50 and over
/// at the right-hand end).
class ScoreScale extends StatelessWidget {
  const ScoreScale({super.key, required this.score});
  final int score;

  static const _edges = [0, 5, 15, 30, 50];
  static const _colours = [
    Color(0xFF4CB782),
    Color(0xFFF2CC4D),
    Color(0xFFE27A2C),
    Color(0xFFE5484D),
  ];

  @override
  Widget build(BuildContext context) {
    final at = score.clamp(0, 50) / 50;
    final band = scoreBand(score).clamp(0, 3);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: LayoutBuilder(
          builder: (context, box) => SizedBox(
            height: 22,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 6,
                  height: 10,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: Row(
                      children: [
                        for (var i = 0; i < 4; i++)
                          Expanded(
                            flex: _edges[i + 1] - _edges[i],
                            child: Container(
                              color: _colours[i].withValues(
                                alpha: i == band ? 1 : 0.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: (at * box.maxWidth - 2).clamp(0, box.maxWidth - 4),
                  top: 0,
                  child: Container(
                    width: 4,
                    height: 22,
                    decoration: BoxDecoration(
                      color: BS.ink,
                      borderRadius: BorderRadius.circular(2),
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

/// The night as one bar: quiet, then light, loud and very loud snoring,
/// in one hue from pale to strong, with the time in each written out.
class _LoudnessBar extends StatelessWidget {
  const _LoudnessBar({required this.report});

  final NightReport report;

  static const names = ['Quiet', 'Light', 'Loud', 'Very loud'];

  static Color colour(int level) => level == 0
      ? BS.card2
      : BS.data.withValues(alpha: const [0.0, 0.38, 0.7, 1.0][level]);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final minutes = [
      report.quietMinutes,
      report.lightMinutes,
      report.loudMinutes,
      report.veryLoudMinutes,
    ];
    return Semantics(
      label: [for (var i = 0; i < 4; i++) '${names[i]} ${_span(minutes[i])}']
          .join(', '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 22,
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++)
                    if (minutes[i] > 0)
                      Expanded(
                        flex: minutes[i],
                        child: Container(
                          margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                          color: colour(i),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Two rows of two, so each time has room at a size older eyes read.
          for (var r = 0; r < 4; r += 2)
            Padding(
              padding: EdgeInsets.only(top: r == 0 ? 0 : 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = r; i < r + 2; i++)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: colour(i),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  names[i],
                                  style: muted,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _span(minutes[i]),
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One clip: play it, and say what it was if it wasn't snoring.
class _ClipRow extends StatelessWidget {
  const _ClipRow({
    required this.time,
    required this.detail,
    required this.worst,
    required this.playing,
    required this.label,
    required this.suggestion,
    required this.onPlay,
    required this.onLabel,
    this.bar,
  });

  /// Shown under the details while this clip is playing.
  final Widget? bar;

  final String time;
  final String detail;
  final String? worst;
  final bool playing;
  final SoundLabel? label;
  final Suggestion? suggestion;
  final VoidCallback onPlay;
  final void Function(SoundLabel? label) onLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tooltip(
            message: playing ? 'Stop' : 'Play the clip from $time',
            child: Material(
              color: BS.tint,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPlay,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Icon(
                    playing ? Icons.stop : Icons.play_arrow,
                    color: BS.acct,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Opacity(
              opacity: label != null ? 0.75 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Wraps onto a second line on a narrow screen or with
                  // large text, instead of running off the edge.
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(time, style: theme.textTheme.titleMedium),
                      if (worst != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.flag, size: 16, color: BS.worst),
                            const SizedBox(width: 3),
                            Flexible(child: Text(worst!, style: muted)),
                          ],
                        ),
                    ],
                  ),
                  if (detail.isNotEmpty) Text(detail, style: muted),
                  ?bar,
                  _LabelControl(
                    label: label,
                    suggestion: suggestion,
                    onLabel: onLabel,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Not snoring?", and once tapped, a list to say what it was instead. The
/// phone's guess, when it has one, is shown first and picked to start with.
class _LabelControl extends StatelessWidget {
  const _LabelControl({
    required this.label,
    required this.suggestion,
    required this.onLabel,
  });

  final SoundLabel? label;
  final Suggestion? suggestion;
  final void Function(SoundLabel? label) onLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final guess = suggestion?.label;
    final hint = guess == null
        ? null
        : 'Phone thinks: ${guess.name.toLowerCase()}';
    final current = label;
    if (current == null || current == SoundLabel.snoring) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hint != null)
            Text(
              hint,
              style: guess == SoundLabel.snoring
                  ? muted
                  : muted?.copyWith(color: BS.amb),
            ),
          TextButton(
            onPressed: () => onLabel(
              guess != null && guess != SoundLabel.snoring
                  ? guess
                  : SoundLabel.noise,
            ),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
              foregroundColor: theme.colorScheme.onSurfaceVariant,
            ),
            child: const Text('Not snoring?'),
          ),
        ],
      );
    }
    // The list takes the row's width and long names wrap, so it fits a
    // phone at the program's large text size.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<SoundLabel>(
          value: current,
          isExpanded: true,
          itemHeight: null,
          onChanged: onLabel,
          items: [
            for (final l in SoundLabel.values)
              if (l != SoundLabel.snoring)
                DropdownMenuItem(value: l, child: Text(l.name)),
          ],
        ),
        TextButton(
          onPressed: () => onLabel(null),
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            alignment: Alignment.centerLeft,
            foregroundColor: theme.colorScheme.onSurfaceVariant,
          ),
          child: const Text('Snoring after all'),
        ),
      ],
    );
  }
}

/// A line across the whole night on a clock-time axis. With [showFlags] a row
/// of flags above the line marks each kept clip.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.report,
    required this.values,
    required this.selected,
    required this.showFlags,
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
        .copyWith(color: theme.colorScheme.onSurfaceVariant, fontSize: 14);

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
                painter: _ScalePainter(
                  yTop: yTop,
                  top: top,
                  labelStyle: labelStyle,
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = box.maxWidth;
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
                    onBin(
                      (t * report.totalSeconds).floor() ~/ report.binSeconds,
                    );
                  }

                  return GestureDetector(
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
                          line: BS.data,
                          marker: theme.colorScheme.onSurface,
                          surface: theme.colorScheme.surface,
                          grid: theme.colorScheme.outlineVariant,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The value scale, drawn apart from the line so it stays in view.
class _ScalePainter extends CustomPainter {
  _ScalePainter({
    required this.yTop,
    required this.top,
    required this.labelStyle,
  });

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
          style: labelStyle,
        ),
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
        (p[i + 1].dy - p[i].dy) / math.max(1e-6, p[i + 1].dx - p[i].dx),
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
    var hour = DateTime(
      first.year,
      first.month,
      first.day,
      first.hour,
    ).add(const Duration(hours: 1));
    final step = (total / 3600) * 40 > size.width ? 2 : 1;
    var k = 0;
    while (hour.difference(first).inSeconds < total) {
      final x = xOf(hour.difference(first).inSeconds);
      canvas.drawLine(Offset(x, bottom), Offset(x, bottom + 4), gridPaint);
      if (k % step == 0 && x > 16 && x < size.width - 16) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${hour.hour.toString().padLeft(2, '0')}:00',
            style: labelStyle,
          ),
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
        Offset(
          math.min(size.width, xOf((i + 0.5) * 60)),
          bottom - plotH * (values[i] / yTop).clamp(0.0, 1.0),
        ),
    ];
    if (pts.isNotEmpty) {
      final path = Path()..moveTo(0, pts.first.dy);
      path.lineTo(pts.first.dx, pts.first.dy);
      final m = _monotoneSlopes(pts);
      for (var i = 0; i + 1 < pts.length; i++) {
        final dx = (pts[i + 1].dx - pts[i].dx) / 3;
        path.cubicTo(
          pts[i].dx + dx,
          pts[i].dy + m[i] * dx,
          pts[i + 1].dx - dx,
          pts[i + 1].dy - m[i + 1] * dx,
          pts[i + 1].dx,
          pts[i + 1].dy,
        );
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
          ..strokeCap = StrokeCap.round,
      );
    }

    // The selected five minutes: a soft band, and a ringed dot on the line.
    final sel = selected;
    if (sel != null && sel < report.bins.length && pts.isNotEmpty) {
      final start = report.bins[sel].startElapsed;
      final end = math.min(start + report.binSeconds, total);
      canvas.drawRect(
        Rect.fromLTRB(xOf(start), top, xOf(end), bottom),
        Paint()..color = marker.withValues(alpha: 0.10),
      );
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
          Paint()..color = colour,
        );
        if (c.elapsed == playingElapsed) {
          canvas.drawCircle(
            Offset(x + h / 2, 4 + h / 2),
            h,
            Paint()
              ..color = marker
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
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

/// How far through a clip the player is: a bar that fills, with the seconds
/// played and the length of the clip. It follows the player by itself, so
/// the rest of the page is not redrawn several times a second.
class ClipPlayBar extends StatefulWidget {
  const ClipPlayBar({
    super.key,
    required this.player,
    this.speakerOn = true,
    this.onSwitch,
  });

  final AudioPlayer player;

  /// Whether the sound is going to the loudspeaker (otherwise the earpiece).
  final bool speakerOn;

  /// Switches between the two. No button is shown without it.
  final VoidCallback? onSwitch;

  @override
  State<ClipPlayBar> createState() => ClipPlayBarState();
}

class ClipPlayBarState extends State<ClipPlayBar> {
  /// Every clip is ten seconds; the player says so itself once it has read
  /// the file.
  Duration _length = const Duration(seconds: 10);
  Duration _at = Duration.zero;
  StreamSubscription<Duration>? _posSub, _lenSub;

  @override
  void initState() {
    super.initState();
    try {
      _posSub = widget.player.onPositionChanged.listen((d) {
        if (mounted) setState(() => _at = d);
      });
      _lenSub = widget.player.onDurationChanged.listen((d) {
        if (mounted && d > Duration.zero) setState(() => _length = d);
      });
    } catch (_) {
      // No player on this platform: the bar stays at the start.
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _lenSub?.cancel();
    super.dispose();
  }

  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = _length.inMilliseconds;
    final frac = total <= 0
        ? 0.0
        : (_at.inMilliseconds / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Semantics(
        label: 'Playing: ${_at.inSeconds} of ${_length.inSeconds} seconds',
        // Not excluding what is inside: the speaker switch must stay reachable.
        child: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: frac,
                  minHeight: 10,
                  backgroundColor: BS.card2,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${_clock(_at)} / ${_clock(_length)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.onSwitch != null) ...[
              const SizedBox(width: 4),
              IconButton(
                onPressed: widget.onSwitch,
                iconSize: 30,
                tooltip: widget.speakerOn
                    ? 'Playing through the speaker. Tap for the earpiece'
                    : 'Playing through the earpiece. Tap for the speaker',
                icon: Icon(
                  widget.speakerOn ? Icons.volume_up : Icons.phone_in_talk,
                  color: widget.speakerOn
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
