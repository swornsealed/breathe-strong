import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:record/record.dart';

import 'dart:convert';

import '../analysis/clip_pool.dart';
import '../analysis/night_analyzer.dart';
import '../analysis/sound_labels.dart';
import '../sound_classifier.dart';
import '../storage/night_store.dart';
import 'mic_alert.dart';

class StartFailure implements Exception {
  StartFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Owns one night: microphone stream, background keep-alive, analysis and
/// the files on disk. Audio only ever passes through the analyzer's rolling
/// ten-second buffer; nothing but the CSV and the short clips is written.
class NightRecorder extends ChangeNotifier {
  NightRecorder({this.config = const AnalyzerConfig()});

  final AnalyzerConfig config;

  bool get isRunning => _analyzer != null;
  NightAnalyzer? get analyzer => _analyzer;
  DateTime? get startedAt => _startedAt;
  bool get micInterrupted => _micInterrupted;
  int get interruptions => _interruptions;
  Directory? get nightDir => _dir;

  static const _watchdogPeriod = Duration(seconds: 5);
  static const _stallAfter = Duration(seconds: 6);
  static const _restartAfter = Duration(seconds: 20);

  /// The microphone has been gone this long in the morning (an alarm, most
  /// often): the night is ended by itself instead of waiting to be ended by
  /// hand. Sooner when the app is on screen, because he is up and looking at
  /// it. Only in the morning: at any other hour a lost microphone is waited
  /// for, however long the call, and the night carries on.
  static const _endAfterLost = Duration(minutes: 30);
  static const _endAfterLostOnScreen = Duration(minutes: 2);
  static bool _morning(DateTime t) => t.hour >= 4 && t.hour < 12;

  /// Called with the finished night when the recorder ended it by itself.
  void Function(Night? night)? onEndedByItself;
  bool _ending = false;
  bool _endedByItself = false;

  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _audioSub;
  StreamSubscription<RecordState>? _stateSub;
  NightAnalyzer? _analyzer;
  RandomAccessFile? _csv;
  ClipPool _pool = ClipPool(const AnalyzerConfig().maxClips);
  ({int runId, String file, int startMs})? _runClip;
  Directory? _dir;
  DateTime? _startedAt;
  Timer? _watchdog;
  DateTime _lastAudioAt = DateTime.now();
  DateTime? _stallSince;
  bool _micInterrupted = false;
  bool _recovering = false;
  bool _alerted = false;
  int _interruptions = 0;
  int _lostMs = 0;
  int _silentRun = 0;
  int _ticks = 0;
  RecordState _state = RecordState.stop;

  static void initForegroundService() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'night_recording',
        channelName: 'Night recording',
        channelDescription: 'Shown while a night is being recorded.',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions:
          const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowAutoRestart: false,
        stopWithTask: true,
      ),
    );
  }

  RecordConfig get _recordConfig => RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: config.sampleRate,
        numChannels: 1,
        // Level measurements need the raw microphone signal.
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
        androidConfig: const AndroidRecordConfig(
          audioSource: AndroidAudioSource.unprocessed,
          manageBluetooth: false,
        ),
        // The loudspeaker, not the earpiece, for clips played afterwards.
        // iPhone switches vibration off while the microphone is in use
        // unless it is allowed when recording is set up. Asking later, at
        // the moment of the buzz, did not make the phone buzz.
        iosConfig: const IosRecordConfig(
            // Shared with other apps: rain sounds, music or a video started
            // on this phone play on without taking the night's microphone
            // (owner, Dec 2026: a night stopped 24 minutes in).
            categoryOptions: [
              IosAudioCategoryOption.defaultToSpeaker,
              IosAudioCategoryOption.mixWithOthers,
            ],
            allowHapticsAndSystemSoundsDuringRecording: true),
        // Android mutes the mic during a call and un-mutes it afterwards, so
        // the stream is left alone there (taking audio focus would let any
        // notification sound pause the night). iOS stops the session, so the
        // plugin is asked to pause and resume it.
        audioInterruption: Platform.isIOS
            ? AudioInterruptionMode.pauseResume
            : AudioInterruptionMode.none,
        audioRouteChange: AudioRouteChangeMode.follow,
      );

  Future<void> start() async {
    if (isRunning) return;
    final recorder = AudioRecorder();
    if (!await recorder.hasPermission()) {
      await recorder.dispose();
      throw StartFailure('Microphone permission is needed to record the '
          'night. Allow it in the system settings for this app.');
    }

    if (Platform.isAndroid) {
      // The notification is how Android shows that the mic is in use; the
      // service still runs if the user declines it.
      await FlutterForegroundTask.requestNotificationPermission();
      final result = await FlutterForegroundTask.startService(
        serviceTypes: [ForegroundServiceTypes.microphone],
        notificationTitle: 'Breathe Strong Recorder',
        notificationText: 'Recording the night',
      );
      if (result is ServiceRequestFailure &&
          !await FlutterForegroundTask.isRunningService) {
        await recorder.dispose();
        throw StartFailure(
            'Could not start background recording: ${result.error}');
      }
    }

    final started = DateTime.now();
    try {
      _dir = await NightStore.createNightDir(started);
      NightStore.recordingDir = _dir!.path;
      _csv = File('${_dir!.path}/night.csv').openSync(mode: FileMode.write)
        ..writeStringSync('${SecondRow.csvHeader}\n');
      _startedAt = started;
      _interruptions = 0;
      _lostMs = 0;
      _alerted = false;
      _endedByItself = false;
      _micInterrupted = false;
      _silentRun = 0;
      _pool = ClipPool(config.maxClips);
      _pauseClips.clear();
      _checks.clear();
      _withheld = 0;
      _voiceChecked = 0;
      _voiceUnchecked = 0;
      _buzzResult = null;
      _runClip = null;
      _analyzer = NightAnalyzer(
        startMs: started.millisecondsSinceEpoch,
        config: config,
        onRow: _onRow,
        onClip: _onClip,
        onRun: _onRun,
        onPauseClip: _onPauseClip,
        onCalibrated: _buzz,
      );
      _recorder = recorder;
      _stateSub = recorder.onStateChanged().listen((s) {
        _state = s;
        // The phone has just taken the microphone: have it tell him soon,
        // in case the app is put to sleep before it can.
        if (s == RecordState.pause && isRunning && !_alerted) {
          _alerted = true;
          MicAlert.lost();
        }
      });
      await _openStream();
    } catch (e) {
      await _teardown();
      await SoundClassifier.handBack();
      throw StartFailure('Could not start the microphone: $e');
    }

    _writeSummary(inProgress: true);
    _watchdog = Timer.periodic(_watchdogPeriod, (_) => _tick());
    notifyListeners();
  }

  Future<void> _openStream() async {
    await _audioSub?.cancel();
    final stream = await _recorder!.startStream(_recordConfig);
    _lastAudioAt = DateTime.now();
    _audioSub = stream.listen(
      _onAudio,
      onError: (Object e) => debugPrint('audio stream error: $e'),
      cancelOnError: false,
    );
  }

  void _onAudio(Uint8List bytes) {
    final now = DateTime.now();
    _lastAudioAt = now;
    final since = _stallSince;
    if (since != null) {
      // Back after a gap: the gap is kept for the morning screen.
      _lostMs += now.difference(since).inMilliseconds;
      _stallSince = null;
    }
    if (_alerted) {
      _alerted = false;
      MicAlert.back();
    }
    _analyzer?.addPcm16(bytes, now.millisecondsSinceEpoch);
  }

  void _onRow(SecondRow row) {
    _csv?.writeStringSync('${row.toCsv()}\n');
    // Push each line to disk so a dead battery loses seconds, not the night.
    _csv?.flushSync();
  }

  /// The clip of the run of snoring in progress. A louder snore later in
  /// the same run replaces it.
  void _onClip(AudioClip clip) {
    final dir = _dir;
    if (dir == null) return;
    final t = DateTime.fromMillisecondsSinceEpoch(clip.startMs);
    String two(int n) => n.toString().padLeft(2, '0');
    final name = 'clip_r${clip.runId.toString().padLeft(3, '0')}_'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}.wav';
    try {
      final old = _runClip;
      if (old != null) _deleteClip(old.file);
      _runClip = null;
      NightStore.writeWav(
          File('${dir.path}/$name'), clip.samples, config.sampleRate);
      _runClip = (runId: clip.runId, file: name, startMs: clip.startMs);
    } catch (e) {
      debugPrint('clip write failed: $e');
    }
  }

  /// The end of a silence in the snoring, and the sound that broke it. The
  /// [maxPauseClips] with the loudest such sounds are kept.
  static const maxPauseClips = 10;
  final List<({String file, double margin})> _pauseClips = [];

  void _onPauseClip(AudioClip clip) {
    final dir = _dir;
    if (dir == null) return;
    final t = DateTime.fromMillisecondsSinceEpoch(clip.startMs);
    String two(int n) => n.toString().padLeft(2, '0');
    final name = 'gasp_${two(t.hour)}${two(t.minute)}${two(t.second)}.wav';
    try {
      NightStore.writeWav(
          File('${dir.path}/$name'), clip.samples, config.sampleRate);
      _keepUnlessVoice(name, () {
        _pauseClips.add((file: name, margin: clip.peakDb));
        if (_pauseClips.length > maxPauseClips) {
          _pauseClips.sort((a, b) => b.margin.compareTo(a.margin));
          _deleteClip(_pauseClips.removeLast().file);
        }
      });
    } catch (e) {
      debugPrint('pause clip write failed: $e');
    }
  }

  /// A run of snoring has ended: its clip either earns one of the places
  /// (the loudest and the longest runs of the night) or is deleted.
  void _onRun(SnoreRun run) {
    final clip = _runClip;
    if (clip == null || clip.runId != run.id) return;
    _runClip = null;
    final entry = ClipEntry(
      file: clip.file,
      startMs: clip.startMs,
      peakDb: run.peakDb,
      runSeconds: run.seconds,
      snores: run.snores,
    );
    _keepUnlessVoice(clip.file, () {
      for (final d in _pool.add(entry)) {
        _deleteClip(d.file);
      }
      _analyzer?.stats.clips = _pool.entries.length;
      _writeClipIndex();
    });
  }

  /// Asks the phone's sound classifier whether a clip has a voice in it.
  /// Replaceable, so the rule can be tested without a phone.
  @visibleForTesting
  /// Null when the phone could not tell (no classifier, or it failed).
  static Future<bool?> Function(String path) hasVoice = (path) async {
    final scores = await SoundClassifier.scores(path);
    return scores == null ? null : speechLikely(scores);
  };

  /// Clips found to hold a voice this night, and so deleted.
  int _withheld = 0;

  /// Clips checked for a voice, and clips the phone could not check. Kept
  /// in the night's summary so a problem with the check can be seen.
  int _voiceChecked = 0, _voiceUnchecked = 0;

  /// How the buzz went: null until it is due, then 'sent', or why not.
  String? _buzzResult;
  final List<Future<void>> _checks = [];

  /// Keeps a clip just written only if it has no voice in it: talking,
  /// whispering, laughing or a television. A clip that does is deleted at
  /// once and counted, never listed. Where the phone has no classifier the
  /// clip is kept.
  void _keepUnlessVoice(String file, void Function() keep) {
    final dir = _dir;
    if (dir == null) return;
    _checks.add(() async {
      bool? heard;
      try {
        heard = await hasVoice('${dir.path}/$file');
      } catch (_) {}
      if (_dir?.path != dir.path) return; // the night has ended
      heard == null ? _voiceUnchecked++ : _voiceChecked++;
      // An iPhone always has the classifier, so a clip it could not check
      // is not kept: better to lose a clip than keep someone's words.
      final voice = heard ?? Platform.isIOS;
      if (voice) {
        _deleteClip(file);
        _withheld++;
      } else {
        keep();
      }
    }());
  }

  /// The room has been measured: the phone buzzes three times to say so.
  /// (It used to chime, but the sound did not reliably come out with the
  /// microphone in use.) On iPhone the buzz goes through the app's own
  /// code, which first allows vibration while the microphone is in use.
  /// How it went is kept in the night's summary.
  Future<void> _buzz() async {
    _buzzResult = 'started';
    try {
      if (Platform.isIOS) {
        final how = await SoundClassifier.channel.invokeMethod<String>('buzz');
        if (how != null) {
          _buzzResult = 'sent, $how';
          _writeSummary(inProgress: true);
          return;
        }
      } else {
        for (var i = 0; i < 3; i++) {
          await HapticFeedback.vibrate();
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      }
      _buzzResult = 'sent';
    } catch (e) {
      _buzzResult = 'failed: $e';
      debugPrint('buzz failed: $e');
    }
    _writeSummary(inProgress: true);
  }

  void _deleteClip(String name) {
    final dir = _dir;
    if (dir == null) return;
    try {
      final f = File('${dir.path}/$name');
      if (f.existsSync()) f.deleteSync();
    } catch (e) {
      debugPrint('clip delete failed: $e');
    }
  }

  /// clips.json: what each kept clip is, for the app and for export.
  void _writeClipIndex() {
    final dir = _dir;
    if (dir == null) return;
    try {
      final tmp = File('${dir.path}/clips.json.tmp');
      tmp.writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert({'clips': _pool.toJson()}),
          flush: true);
      tmp.renameSync('${dir.path}/clips.json');
    } catch (e) {
      debugPrint('clip index write failed: $e');
    }
  }

  /// Runs every few seconds: notices a stalled or muted microphone, tries to
  /// get it back, and keeps the on-disk summary fresh.
  Future<void> _tick() async {
    final analyzer = _analyzer;
    if (analyzer == null) return;
    _ticks++;

    final now = DateTime.now();
    final stalled = now.difference(_lastAudioAt) > _stallAfter;
    final silenced = analyzer.stats.silencedSeconds > _silentRun;
    _silentRun = analyzer.stats.silencedSeconds;

    final interrupted = stalled || silenced;
    if (interrupted && !_micInterrupted) _interruptions++;
    if (interrupted != _micInterrupted) {
      _micInterrupted = interrupted;
      _updateNotification();
    }

    // Measured from the last sound heard, so time the phone spent asleep
    // counts too.
    if (stalled) _stallSince ??= _lastAudioAt;
    if (stalled && !_alerted) {
      _alerted = true;
      MicAlert.lost();
    }
    final lostSince = _stallSince;
    if (stalled &&
        lostSince != null &&
        !_ending &&
        !_recovering &&
        _morning(now)) {
      final lost = now.difference(lostSince);
      final onScreen =
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (lost > _endAfterLost || (onScreen && lost > _endAfterLostOnScreen)) {
        _ending = true;
        try {
          final night = await stop(byItself: true);
          onEndedByItself?.call(night);
        } finally {
          _ending = false;
        }
        return;
      }
    }

    if (stalled && !_recovering) {
      _recovering = true;
      try {
        if (_state == RecordState.pause &&
            now.difference(_stallSince!) < _restartAfter) {
          await _recorder?.resume();
        } else {
          // Covers a stream that ended, a resume that did not take, and a
          // call that iOS never reported as finished.
          try {
            await _recorder?.stop();
          } catch (_) {}
          await _openStream();
        }
      } catch (e) {
        // Still held by the phone call or another app; try again next tick.
        debugPrint('mic recovery failed: $e');
      } finally {
        _recovering = false;
      }
    }

    if (_ticks % 12 == 0) {
      _writeSummary(inProgress: true);
      _updateNotification();
    }
    notifyListeners();
  }

  /// The app has come back on screen: look for the microphone now instead
  /// of at the next check.
  void nudge() {
    if (isRunning) _tick();
  }

  void _updateNotification() {
    if (!Platform.isAndroid) return;
    final stats = _analyzer?.stats;
    if (stats == null) return;
    FlutterForegroundTask.updateService(
      notificationText: _micInterrupted
          ? 'Microphone in use elsewhere - waiting to resume'
          : 'Recording the night - ${stats.snoreEvents} snores flagged',
    );
  }

  void _writeSummary({required bool inProgress}) {
    final dir = _dir;
    final analyzer = _analyzer;
    if (dir == null || analyzer == null) return;
    try {
      NightStore.writeSummary(dir, {
        'app': 'Breathe Strong Recorder',
        'rules_version': 'v1',
        'platform': Platform.operatingSystem,
        'started': _startedAt?.toIso8601String(),
        'ended': inProgress ? null : DateTime.now().toIso8601String(),
        'in_progress': inProgress,
        'noise_floor_dbfs': analyzer.noiseFloorDbFs == null
            ? null
            : double.parse(analyzer.noiseFloorDbFs!.toStringAsFixed(1)),
        'mic_interruptions': _interruptions,
        'mic_lost_seconds': (_lostMs / 1000).round(),
        if (_endedByItself) 'cut_short': true,
        'quiet_start_seconds': config.quietStartSeconds,
        'clips_withheld_voice': _withheld,
        'clips_voice_checked': _voiceChecked,
        'clips_voice_unchecked': _voiceUnchecked,
        'buzz': _buzzResult,
        'rules': {
          'threshold_db_above_floor': config.thresholdDb,
          'event_seconds': [config.minEventSeconds, config.maxEventSeconds],
          'spacing_seconds': [
            config.minSpacingSeconds,
            config.maxSpacingSeconds
          ],
          'min_events_in_run': config.minEventsInRun,
          'min_low_freq_share': config.minLowFreqShare,
          'noise_floor_check_seconds': config.calibrationSeconds,
          'settle_seconds': config.settleSeconds,
          'low_freq_cutoff_hz': config.lowFreqCutoffHz,
          'sample_rate': config.sampleRate,
        },
        'stats': analyzer.stats.toJson(),
      });
    } catch (e) {
      debugPrint('summary write failed: $e');
    }
  }

  /// Ends the night and returns it, ready for the morning screen.
  /// [byItself]: the recorder gave up on a lost microphone; nobody ended it.
  Future<Night?> stop({bool byItself = false}) async {
    if (!isRunning) return null;
    _endedByItself = byItself;
    _alerted = false;
    MicAlert.back();
    _watchdog?.cancel();
    _watchdog = null;
    await _audioSub?.cancel();
    _audioSub = null;
    try {
      await _recorder?.stop();
    } catch (_) {}
    _analyzer?.finish();
    // A clip whose run never got to finish (the mic dropped out) is not kept.
    final orphan = _runClip;
    if (orphan != null) _deleteClip(orphan.file);
    _runClip = null;
    // Let the last clips be checked for a voice before the night is closed.
    try {
      await Future.wait(_checks).timeout(const Duration(seconds: 20));
    } catch (_) {}
    _writeSummary(inProgress: false);
    final dir = _dir;
    await _teardown();
    // The microphone is released: give the phone's sound back to the pages.
    await SoundClassifier.handBack();
    notifyListeners();
    if (dir == null) return null;
    // The finished night is scored from its own per-second data, the same
    // way any night is read back later.
    final night = NightStore.load(dir);
    if (night != null) NightStore.upgrade(night);
    return night;
  }

  Future<void> _teardown() async {
    _watchdog?.cancel();
    _watchdog = null;
    await _audioSub?.cancel();
    _audioSub = null;
    await _stateSub?.cancel();
    _stateSub = null;
    try {
      await _recorder?.dispose();
    } catch (_) {}
    _recorder = null;
    try {
      _csv?.closeSync();
    } catch (_) {}
    _csv = null;
    _analyzer = null;
    _dir = null;
    NightStore.recordingDir = null;
    _stallSince = null;
    _startedAt = null;
    _micInterrupted = false;
    if (Platform.isAndroid) {
      await FlutterForegroundTask.stopService();
    }
  }
}
