import 'dart:math' as math;
import 'dart:typed_data';

import 'pause_rule.dart';

/// Tunable detection rules (v1 spec). Everything the detector decides is
/// driven by these numbers, so a v2 spec is a change here and nowhere else.
class AnalyzerConfig {
  const AnalyzerConfig({
    this.sampleRate = 16000,
    this.frameMs = 50,
    this.settleSeconds = 15,
    this.calibrationSeconds = 10,
    this.quietStartSeconds = 0,
    this.thresholdDb = 8.0,
    this.minEventSeconds = 0.3,
    this.maxEventSeconds = 3.0,
    this.minSpacingSeconds = 2.0,
    this.maxSpacingSeconds = 10.0,
    this.minEventsInRun = 4,
    this.minLowFreqShare = 0.5,
    this.maxClips = 20,
    this.clipSeconds = 10,
    this.clipTailSeconds = 2,
    this.clipRecaptureDb = 3.0,
    this.rowDelaySeconds = 30,
    this.lowFreqCutoffHz = 500.0,
    this.gapThresholdMs = 2000,
    this.backgroundWindowSeconds = 120,
    this.backgroundMinSeconds = 60,
    this.backgroundRiseDb = 3.0,
    this.backgroundFallDb = 2.0,
    this.backgroundSwellMaxDb = 6.0,
  });

  final int sampleRate;
  final int frameMs;

  /// Time ignored after Start so putting the phone down is not measured.
  final int settleSeconds;

  /// Length of the noise-floor check.
  final int calibrationSeconds;

  /// After the room has been measured, nothing is kept for this long: time
  /// to talk, say goodnight and settle. No level is logged and no audio is
  /// held, so nothing said in it can reach a clip. The room is then measured
  /// once more and the quieter of the two readings is used. 0 turns it off.
  final int quietStartSeconds;

  /// A sound must be at least this far above the noise floor.
  final double thresholdDb;
  final double minEventSeconds;
  final double maxEventSeconds;

  /// Onset-to-onset spacing between consecutive sounds in a snore run.
  final double minSpacingSeconds;
  final double maxSpacingSeconds;
  final int minEventsInRun;

  final int maxClips;
  final int clipSeconds;

  /// Audio kept after the triggering snore so it is not cut off.
  final int clipTailSeconds;

  /// Within one run of snoring, a new clip replaces the run's earlier one
  /// only when a snore is at least this much louder than the one it caught.
  final double clipRecaptureDb;

  /// Rows are held this long so a snore can be flagged retroactively once
  /// the third sound of its run arrives.
  final int rowDelaySeconds;
  final double lowFreqCutoffHz;

  /// A snore is a low sound: at least this share of a sound's energy has to
  /// sit below [lowFreqCutoffHz] for it to count towards a run. Bedclothes
  /// rustling, a tap running or a hiss are spread across the higher pitches
  /// and fall well short. 0 turns the test off.
  final double minLowFreqShare;
  final int gapThresholdMs;

  /// The background is followed through the night (rain starting, a fan or
  /// an air conditioner switched on): the quiet moments of the last
  /// [backgroundWindowSeconds] say how loud the room is now. Nothing is
  /// decided until [backgroundMinSeconds] of them have been heard. 0 turns
  /// it off, and the room measured at the start is used all night.
  final int backgroundWindowSeconds;
  final int backgroundMinSeconds;

  /// Sounds are judged against the louder background once it is this far
  /// above the room measured at the start, and against the start again once
  /// it has dropped back to [backgroundFallDb]. It never goes below the
  /// start, so an ordinary night is detected exactly as before.
  final double backgroundRiseDb;
  final double backgroundFallDb;

  /// The most extra room given to a background that comes and goes.
  final double backgroundSwellMaxDb;

  int get frameSamples => sampleRate * frameMs ~/ 1000;
  int get framesPerSecond => 1000 ~/ frameMs;
  int get minEventFrames => (minEventSeconds * framesPerSecond).round();
  int get maxEventFrames => (maxEventSeconds * framesPerSecond).round();
}

enum AnalyzerPhase { settling, calibrating, waiting, recording }

/// One CSV line: one second of the night.
class SecondRow {
  SecondRow({
    required this.timestampMs,
    required this.elapsedSeconds,
    required this.status,
    this.dbFs,
    this.dbRel,
    this.peakDbRel,
    this.lowFreqDbRel,
    this.lowFreqRatio,
    this.floorShiftDb = 0,
  });

  final int timestampMs;
  final int elapsedSeconds;

  /// How far above the room measured at the start sounds were being judged
  /// in this second, because the background had risen (0 on an ordinary
  /// night). The other levels stay measured against the start, so nights
  /// can be compared.
  final double floorShiftDb;

  /// settle | calibrating | wait | ok | silenced | gap
  final String status;
  final double? dbFs;
  final double? dbRel;
  final double? peakDbRel;
  final double? lowFreqDbRel;
  final double? lowFreqRatio;

  /// Sounds matching the loudness and length rule that started this second.
  int candidateEvents = 0;

  /// Of those, the ones that were part of a run of 3 or more.
  int snores = 0;

  static const csvHeader = 'timestamp,elapsed_s,status,db_fs,db_rel_floor,'
      'peak_db_rel_floor,lf_db_rel_floor,lf_ratio,candidate_events,snores,'
      'floor_shift_db';

  String toCsv() {
    String f(double? v, [int digits = 1]) =>
        v == null ? '' : v.toStringAsFixed(digits);
    final t = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${_isoLocal(t)},$elapsedSeconds,$status,${f(dbFs)},${f(dbRel)},'
        '${f(peakDbRel)},${f(lowFreqDbRel)},${f(lowFreqRatio, 3)},'
        '$candidateEvents,$snores,${floorShiftDb.toStringAsFixed(1)}';
  }

  static String _isoLocal(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} '
        '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}

/// Ten seconds of audio from one run of snoring. A run can produce more
/// than one clip; each later one caught a louder snore and replaces the last.
class AudioClip {
  AudioClip(this.runId, this.startMs, this.samples, this.peakDb);

  /// The end of a silence in the snoring and the sound that broke it; see
  /// [PauseRule]. [peakDb] is then how much louder that sound was than the
  /// snoring before the silence.
  AudioClip.pause(this.startMs, this.samples, this.peakDb) : runId = 0;

  /// The run of snoring this clip belongs to.
  final int runId;
  final int startMs;
  final Int16List samples;

  /// Loudest snore in the clip, dB above the room.
  final double peakDb;
}

/// A finished run of snoring: three or more snores in rhythm, until the
/// rhythm broke.
class SnoreRun {
  SnoreRun(this.id, this.startMs, this.seconds, this.snores, this.peakDb);
  final int id;
  final int startMs;
  final int seconds;
  final int snores;

  /// Loudest snore of the run, dB above the room.
  final double peakDb;
}

class NightStats {
  int okSeconds = 0;
  int silencedSeconds = 0;
  int gapSeconds = 0;
  int candidateEvents = 0;
  int snoreEvents = 0;
  int snoreRuns = 0;
  int clips = 0;
  double loudestDbRel = 0;
  final Set<int> _okMinutes = {};
  final Set<int> _snoreMinutes = {};

  int get recordedMinutes => _okMinutes.length;
  int get snoringMinutes => _snoreMinutes.length;

  /// 0-100: the share of recorded minutes that contained a flagged snore.
  int get score => recordedMinutes == 0
      ? 0
      : (100 * snoringMinutes / recordedMinutes).round();

  double get snoresPerHour =>
      okSeconds == 0 ? 0 : snoreEvents * 3600 / okSeconds;

  static String labelFor(int score, int recordedMinutes) {
    if (recordedMinutes == 0) return 'No data';
    if (score < 5) return 'Quiet night';
    if (score < 15) return 'Light snoring';
    if (score < 30) return 'Moderate snoring';
    return 'Heavy snoring';
  }

  Map<String, Object?> toJson() => {
        'score': score,
        'label': labelFor(score, recordedMinutes),
        'recorded_minutes': recordedMinutes,
        'snoring_minutes': snoringMinutes,
        'snore_events': snoreEvents,
        'snore_runs': snoreRuns,
        'snores_per_hour': double.parse(snoresPerHour.toStringAsFixed(1)),
        'candidate_events': candidateEvents,
        'loudest_db_above_floor':
            double.parse(loudestDbRel.toStringAsFixed(1)),
        'ok_seconds': okSeconds,
        'silenced_seconds': silencedSeconds,
        'gap_seconds': gapSeconds,
        'clips': clips,
      };
}

class _Event {
  _Event(this.startFrame, this.peakDb);
  final int startFrame;
  final double peakDb;
}

class _Biquad {
  _Biquad.lowPass(double sampleRate, double cutoff, double q) {
    final w = 2 * math.pi * cutoff / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cosW = math.cos(w);
    final a0 = 1 + alpha;
    _b0 = (1 - cosW) / 2 / a0;
    _b1 = (1 - cosW) / a0;
    _b2 = _b0;
    _a1 = -2 * cosW / a0;
    _a2 = (1 - alpha) / a0;
  }

  late final double _b0, _b1, _b2, _a1, _a2;
  double _z1 = 0, _z2 = 0;

  double process(double x) {
    final y = _b0 * x + _z1;
    _z1 = _b1 * x - _a1 * y + _z2;
    _z2 = _b2 * x - _a2 * y;
    return y;
  }
}

/// Turns a live stream of 16-bit mono PCM into per-second rows, flagged
/// snores, runs of snoring and a short clip of each run. Only the last [AnalyzerConfig.clipSeconds]
/// of audio is ever held, in memory.
class NightAnalyzer {
  NightAnalyzer({
    required int startMs,
    this.config = const AnalyzerConfig(),
    this.onRow,
    this.onClip,
    this.onRun,
    this.onPauseClip,
    this.onCalibrated,
  })  : _anchorMs = startMs.toDouble(),
        _ring = Int16List(config.sampleRate * config.clipSeconds),
        _lp1 = _Biquad.lowPass(
            config.sampleRate.toDouble(), config.lowFreqCutoffHz, 0.5412),
        _lp2 = _Biquad.lowPass(
            config.sampleRate.toDouble(), config.lowFreqCutoffHz, 1.3066);

  final AnalyzerConfig config;
  final void Function(SecondRow row)? onRow;
  final void Function(AudioClip clip)? onClip;

  /// Called when a run of snoring ends, after any clip of it.
  final void Function(SnoreRun run)? onRun;

  /// Called with ten seconds of audio around the sound that ended a silence
  /// in the snoring, when [PauseRule] counts it.
  final void Function(AudioClip clip)? onPauseClip;
  /// Called once, when the first measurement of the room is done: the
  /// moment for the buzz.
  final void Function()? onCalibrated;
  final NightStats stats = NightStats();

  AnalyzerPhase get phase => _phase;
  double? get noiseFloorDbFs => _floorDb;
  double? get lastDbRel => _lastDbRel;
  int get elapsedSeconds => _sec;

  /// Seconds until snoring is being recorded: the settle, the room check
  /// and, when there is one, the quiet start and the second room check.
  int get secondsUntilRecording {
    if (_phase == AnalyzerPhase.recording) return 0;
    final wait = config.quietStartSeconds > 0
        ? config.quietStartSeconds + config.calibrationSeconds
        : 0;
    return math.max(
        1, config.settleSeconds + config.calibrationSeconds + wait - _sec);
  }

  /// Seconds until the first room check is done and the phone buzzes.
  int get secondsUntilChime => _calibrated
      ? 0
      : math.max(1, config.settleSeconds + config.calibrationSeconds - _sec);

  /// True once the room has been measured the first time.
  bool get calibrated => _calibrated;

  /// Seconds left of the quiet start, while it is running.
  int get quietSecondsLeft => _phase == AnalyzerPhase.waiting
      ? math.max(0, _waitUntilSec - _sec)
      : 0;

  static const double _silenceDb = -120;

  AnalyzerPhase _phase = AnalyzerPhase.settling;
  bool _calibrated = false;
  int _waitUntilSec = 0;
  double _anchorMs;
  int _sec = 0;

  // Byte carried over when a chunk splits a 16-bit sample.
  int? _carry;

  // Frame accumulators.
  int _frameFill = 0;
  double _frameEnergy = 0;
  double _frameLowEnergy = 0;
  int _frameInSec = 0;

  // Second accumulators.
  double _secEnergy = 0;
  double _secLowEnergy = 0;
  double _secPeakDb = _silenceDb;

  // Calibration.
  final List<double> _calFrames = [];
  final List<double> _calLowFrames = [];
  double? _floorDb;
  double? _lowFloorDb;
  double? _lastDbRel;

  // The background through the night: the quiet end of each recent second.
  final List<double> _secFrames = [];
  final List<double> _bgLows = [];
  int _bgPos = 0;
  double _bgBias = 0;
  double _floorShift = 0;

  /// How far above the room measured at the start sounds are being judged
  /// right now (0 unless the background has risen).
  double get floorShiftDb => _floorShift;

  // Event detection.
  int? _runStart;
  double _burstPeak = 0;
  double _burstEnergy = 0;
  double _burstLowEnergy = 0;
  int _runLastActive = 0;
  bool _runTooLong = false;
  final List<_Event> _chain = [];

  // Rows waiting for possible retroactive flags.
  final List<SecondRow> _pending = [];
  final Map<int, int> _candidatesBySec = {};
  final Map<int, int> _snoresBySec = {};

  // Rolling audio.
  final Int16List _ring;
  int _ringPos = 0;
  int _ringCount = 0;
  int? _clipCountdown;
  double _clipPendingPeak = 0;

  // The run of snoring in progress, once enough snores have confirmed it.
  int _runCount = 0;
  int? _epId;
  int _epStartFrame = 0;
  int _epLastFrame = 0;
  int _epSnores = 0;
  double _epPeak = 0;
  double? _epClipPeak;

  // Silences in the snoring: the last few minutes, second by second.
  static const _histSecs = 256;
  final Float32List _peakHist = Float32List(_histSecs);
  final List<int> _recentSnoreSecs = [];
  int _quietSecs = -1;
  int? _restartSec;
  int _restartQuiet = 0;
  int? _pauseCountdown;
  double _pauseMargin = 0;

  /// Audio kept after the sound that ended a silence.
  static const _pauseTailSeconds = 3;

  final _Biquad _lp1, _lp2;

  /// Feed raw little-endian PCM16 mono bytes. [nowMs] is the wall clock at
  /// delivery and is used to spot holes in the stream (calls, mic takeover).
  void addPcm16(Uint8List bytes, int nowMs) {
    if (bytes.isEmpty) return;
    final total = bytes.length + (_carry == null ? 0 : 1);
    final n = total ~/ 2;
    _checkClock(n, nowMs);

    var i = 0;
    if (_carry != null && bytes.isNotEmpty) {
      _addSample(_toSigned(_carry! | (bytes[0] << 8)));
      _carry = null;
      i = 1;
    }
    for (; i + 1 < bytes.length; i += 2) {
      _addSample(_toSigned(bytes[i] | (bytes[i + 1] << 8)));
    }
    if (i < bytes.length) _carry = bytes[i];
  }

  /// Feed already-decoded samples (used by tests).
  void addSamples(Int16List samples, int nowMs) {
    _checkClock(samples.length, nowMs);
    for (final s in samples) {
      _addSample(s);
    }
  }

  /// Write out every row still being held. Call once when the night ends.
  void finish() {
    _endRun();
    _endEpisode();
    _flushRows(all: true);
  }

  static int _toSigned(int v) => v >= 0x8000 ? v - 0x10000 : v;

  void _checkClock(int incomingSamples, int nowMs) {
    final sr = config.sampleRate;
    final samplesInSec = _frameInSec * config.frameSamples + _frameFill;
    final dataEndMs =
        _anchorMs + _sec * 1000 + (samplesInSec + incomingSamples) * 1000 / sr;
    final drift = nowMs - dataEndMs;
    if (drift > config.gapThresholdMs) {
      _handleGap(drift);
    } else {
      // Slowly follow the wall clock so sample-rate error never builds up.
      _anchorMs += drift * 0.002;
    }
  }

  void _handleGap(double driftMs) {
    _resetDetection();
    _resetSecond();
    final missing = driftMs ~/ 1000;
    for (var k = 0; k < missing; k++) {
      _pending.add(SecondRow(
        timestampMs: (_anchorMs + _sec * 1000).round(),
        elapsedSeconds: _sec,
        status: 'gap',
      ));
      stats.gapSeconds++;
      _sec++;
    }
    _anchorMs += driftMs - missing * 1000;
    _flushRows();
  }

  void _resetSecond() {
    _frameFill = 0;
    _frameEnergy = 0;
    _frameLowEnergy = 0;
    _frameInSec = 0;
    _secEnergy = 0;
    _secLowEnergy = 0;
    _secPeakDb = _silenceDb;
  }

  void _resetDetection() {
    _runStart = null;
    _runTooLong = false;
    _clipCountdown = null;
    _pauseCountdown = null;
    _restartSec = null;
    _quietSecs = -1; // a hole in the recording is not a silence
    _endEpisode();
    _chain.clear();
  }

  void _addSample(int s) {
    // During the quiet start no audio is held at all, even in memory.
    if (_phase != AnalyzerPhase.waiting) {
      _ring[_ringPos] = s;
      _ringPos = (_ringPos + 1) % _ring.length;
      if (_ringCount < _ring.length) _ringCount++;
    }

    final x = s / 32768.0;
    final low = _lp2.process(_lp1.process(x));
    _frameEnergy += x * x;
    _frameLowEnergy += low * low;

    if (++_frameFill == config.frameSamples) _endFrame();

    final countdown = _clipCountdown;
    if (countdown != null) {
      if (countdown <= 1) {
        _clipCountdown = null;
        _emitClip();
      } else {
        _clipCountdown = countdown - 1;
      }
    }
    final pause = _pauseCountdown;
    if (pause != null) {
      if (pause <= 1) {
        _pauseCountdown = null;
        _emitPauseClip();
      } else {
        _pauseCountdown = pause - 1;
      }
    }
  }

  static double _db(double meanSquare) =>
      meanSquare <= 1e-12 ? _silenceDb : 10 * math.log(meanSquare) / math.ln10;

  void _endFrame() {
    final n = config.frameSamples;
    final db = _db(_frameEnergy / n);
    final lowDb = _db(_frameLowEnergy / n);
    _secEnergy += _frameEnergy;
    _secLowEnergy += _frameLowEnergy;
    if (db > _secPeakDb) _secPeakDb = db;

    if (_phase == AnalyzerPhase.calibrating && _frameEnergy > 0) {
      _calFrames.add(db);
      _calLowFrames.add(lowDb);
    } else if (_phase == AnalyzerPhase.recording) {
      if (_frameEnergy > 0) _secFrames.add(db);
      _detect(_sec * config.framesPerSecond + _frameInSec,
          db - _floorDb! - _floorShift, _frameEnergy, _frameLowEnergy);
    }

    _frameFill = 0;
    _frameEnergy = 0;
    _frameLowEnergy = 0;
    if (++_frameInSec == config.framesPerSecond) _endSecond();
  }

  void _detect(int frame, double dbRel, double energy, double lowEnergy) {
    const hangoverFrames = 2;
    if (dbRel >= config.thresholdDb) {
      if (_runStart == null) {
        _runStart = frame;
        _burstPeak = dbRel;
        _burstEnergy = 0;
        _burstLowEnergy = 0;
      } else if (dbRel > _burstPeak) {
        _burstPeak = dbRel;
      }
      _burstEnergy += energy;
      _burstLowEnergy += lowEnergy;
      _runLastActive = frame;
      if (frame - _runStart! + 1 > config.maxEventFrames) _runTooLong = true;
    } else if (_runStart != null && frame - _runLastActive > hangoverFrames) {
      _endRun();
    }
  }

  void _endRun() {
    final start = _runStart;
    if (start == null) return;
    final length = _runLastActive - start + 1;
    final low = _burstEnergy > 0 &&
        _burstLowEnergy >= config.minLowFreqShare * _burstEnergy;
    final valid = !_runTooLong &&
        low &&
        length >= config.minEventFrames &&
        length <= config.maxEventFrames;
    _runStart = null;
    _runTooLong = false;
    if (valid) _onEvent(_Event(start, _burstPeak));
  }

  void _onEvent(_Event ev) {
    final fps = config.framesPerSecond;
    stats.candidateEvents++;
    final sec = ev.startFrame ~/ fps;
    _candidatesBySec[sec] = (_candidatesBySec[sec] ?? 0) + 1;

    if (_chain.isEmpty) {
      _chain.add(ev);
      return;
    }
    final spacing = (ev.startFrame - _chain.last.startFrame) / fps;
    if (spacing < config.minSpacingSeconds) {
      // Too close to the previous sound to be the next breath; skip it
      // without breaking the rhythm.
      return;
    }
    if (spacing > config.maxSpacingSeconds) {
      _endEpisode();
      _chain
        ..clear()
        ..add(ev);
      return;
    }
    _chain.add(ev);
    if (_chain.length == config.minEventsInRun) {
      stats.snoreRuns++;
      _chain.forEach(_flagSnore);
      _epId = ++_runCount;
      _epStartFrame = _chain.first.startFrame;
      _epSnores = _chain.length;
      _epPeak = _chain.fold(0.0, (m, e) => e.peakDb > m ? e.peakDb : m);
      _epLastFrame = ev.startFrame;
      _epClipPeak = null;
      _scheduleClip(_epPeak);
    } else if (_chain.length > config.minEventsInRun) {
      _flagSnore(ev);
      _epSnores++;
      _epLastFrame = ev.startFrame;
      if (ev.peakDb > _epPeak) _epPeak = ev.peakDb;
      // Only a clearly louder snore is worth replacing the run's clip for.
      final caught = _epClipPeak;
      if (caught == null || ev.peakDb >= caught + config.clipRecaptureDb) {
        _scheduleClip(ev.peakDb);
      }
    }
  }

  void _endEpisode() {
    final id = _epId;
    if (id == null) return;
    _epId = null;
    final fps = config.framesPerSecond;
    onRun?.call(SnoreRun(
      id,
      (_anchorMs + _epStartFrame * 1000 / fps).round(),
      ((_epLastFrame - _epStartFrame) / fps).round() + 1,
      _epSnores,
      _epPeak,
    ));
  }

  void _flagSnore(_Event ev) {
    final sec = ev.startFrame ~/ config.framesPerSecond;
    stats.snoreEvents++;
    stats._snoreMinutes.add(sec ~/ 60);
    _snoresBySec[sec] = (_snoresBySec[sec] ?? 0) + 1;
    if (_recentSnoreSecs.isEmpty || _recentSnoreSecs.last != sec) {
      _recentSnoreSecs.add(sec);
    }
  }

  /// Second [sec] has just ended with [peakRel] as its loudest moment.
  /// Watches for steady snoring, a silence, then a clearly louder sound.
  void _watchForPause(int sec, double peakRel) {
    _peakHist[sec % _histSecs] = peakRel;
    final onset = _restartSec;
    if (onset != null) {
      // The second after the sound that broke the silence: judge the two.
      _restartSec = null;
      final a = onset - _restartQuiet - 1;
      _recentSnoreSecs.removeWhere((x) => sec - x > _histSecs - 2);
      final before = [
        for (final x in _recentSnoreSecs)
          if (x <= a && a - x <= PauseRule.lookBack) x
      ];
      final restart = math.max(_peakHist[onset % _histSecs], peakRel);
      final usual = PauseRule.usualIfCounted(
          quiet: _restartQuiet,
          snoreSecs: before,
          snorePeaks: [for (final x in before) _peakHist[x % _histSecs]],
          restartDb: restart.toDouble(),
          quietPeaks: [
            for (var x = a + 1; x < onset; x++) _peakHist[x % _histSecs]
          ]);
      if (usual != null && _pauseCountdown == null) {
        _pauseMargin = restart - usual;
        // One second has already passed since the sound.
        _pauseCountdown = (_pauseTailSeconds - 1) * config.sampleRate;
      }
    }
    if (peakRel < PauseRule.quietBelowDb) {
      if (_quietSecs >= 0) _quietSecs++;
      return;
    }
    if (_quietSecs >= PauseRule.minQuiet && _quietSecs <= PauseRule.maxQuiet) {
      _restartSec = sec;
      _restartQuiet = _quietSecs;
    }
    _quietSecs = 0;
  }

  void _emitPauseClip() {
    if (_ringCount < _ring.length) return;
    final out = Int16List(_ring.length);
    final tail = _ring.length - _ringPos;
    out.setRange(0, tail, _ring, _ringPos);
    out.setRange(tail, _ring.length, _ring, 0);
    final samplesInSec = _frameInSec * config.frameSamples + _frameFill;
    final endMs =
        _anchorMs + _sec * 1000 + samplesInSec * 1000 / config.sampleRate;
    onPauseClip?.call(AudioClip.pause(
        (endMs - config.clipSeconds * 1000).round(), out, _pauseMargin));
  }

  void _scheduleClip(double peakDb) {
    if (_clipCountdown != null) {
      if (peakDb > _clipPendingPeak) _clipPendingPeak = peakDb;
      return;
    }
    _clipPendingPeak = peakDb;
    _clipCountdown = config.clipTailSeconds * config.sampleRate;
  }

  void _emitClip() {
    final id = _epId;
    if (id == null || _ringCount < _ring.length) return;
    final out = Int16List(_ring.length);
    final tail = _ring.length - _ringPos;
    out.setRange(0, tail, _ring, _ringPos);
    out.setRange(tail, _ring.length, _ring, 0);
    _epClipPeak = _clipPendingPeak;
    final samplesInSec = _frameInSec * config.frameSamples + _frameFill;
    final endMs =
        _anchorMs + _sec * 1000 + samplesInSec * 1000 / config.sampleRate;
    onClip?.call(AudioClip(
        id, (endMs - config.clipSeconds * 1000).round(), out, _clipPendingPeak));
  }

  void _endSecond() {
    final n = config.sampleRate;
    final dbFs = _db(_secEnergy / n);
    final silenced = _secEnergy == 0;
    final row = SecondRow(
      timestampMs: (_anchorMs + _sec * 1000).round(),
      elapsedSeconds: _sec,
      status: 'ok',
      dbFs: dbFs,
    );
    SecondRow out = row;

    if (silenced) {
      // All-zero audio means the system muted the mic (typically a call).
      out = SecondRow(
          timestampMs: row.timestampMs,
          elapsedSeconds: _sec,
          status: 'silenced');
      stats.silencedSeconds++;
      _resetDetection();
      _lastDbRel = null;
    } else if (_phase == AnalyzerPhase.settling) {
      out = SecondRow(
          timestampMs: row.timestampMs,
          elapsedSeconds: _sec,
          status: 'settle',
          dbFs: dbFs);
    } else if (_phase == AnalyzerPhase.calibrating) {
      out = SecondRow(
          timestampMs: row.timestampMs,
          elapsedSeconds: _sec,
          status: 'calibrating',
          dbFs: dbFs);
    } else if (_phase == AnalyzerPhase.waiting) {
      // The quiet start: the second is marked, with no level against it.
      out = SecondRow(
          timestampMs: row.timestampMs, elapsedSeconds: _sec, status: 'wait');
      _lastDbRel = null;
    } else {
      final lowDb = _db(_secLowEnergy / n);
      final dbRel = dbFs - _floorDb!;
      final peakRel = _secPeakDb - _floorDb!;
      out = SecondRow(
        timestampMs: row.timestampMs,
        elapsedSeconds: _sec,
        status: 'ok',
        dbFs: dbFs,
        dbRel: dbRel,
        peakDbRel: peakRel,
        lowFreqDbRel: lowDb - _lowFloorDb!,
        lowFreqRatio: (_secLowEnergy / _secEnergy).clamp(0.0, 1.0),
        floorShiftDb: _floorShift,
      );
      _followBackground();
      _lastDbRel = dbRel;
      stats.okSeconds++;
      stats._okMinutes.add(_sec ~/ 60);
      if (peakRel > stats.loudestDbRel) stats.loudestDbRel = peakRel;
      _watchForPause(_sec, peakRel);
    }
    _pending.add(out);

    _sec++;
    _frameInSec = 0;
    _secEnergy = 0;
    _secLowEnergy = 0;
    _secPeakDb = _silenceDb;
    _secFrames.clear();
    _advancePhase();
    _flushRows();
  }

  void _advancePhase() {
    if (_phase == AnalyzerPhase.settling && _sec >= config.settleSeconds) {
      _phase = AnalyzerPhase.calibrating;
    } else if (_phase == AnalyzerPhase.calibrating &&
        _calFrames.length >=
            config.calibrationSeconds * config.framesPerSecond) {
      final floor = math.max(_median(_calFrames), -90.0);
      final lowFloor = math.max(_median(_calLowFrames), -100.0);
      final bias = _lowBias(_calFrames, config.framesPerSecond);
      _calFrames.clear();
      _calLowFrames.clear();
      if (!_calibrated) {
        // The first reading of the room.
        _calibrated = true;
        _floorDb = floor;
        _lowFloorDb = lowFloor;
        _bgBias = bias;
        onCalibrated?.call();
        if (config.quietStartSeconds > 0) {
          _waitUntilSec = _sec + config.quietStartSeconds;
          _phase = AnalyzerPhase.waiting;
          return;
        }
      } else {
        // The second reading, after the quiet start. The quieter of the two
        // is the room: a voice during this one cannot raise the floor.
        if (floor < _floorDb!) {
          _floorDb = floor;
          _lowFloorDb = lowFloor;
          _bgBias = bias;
        }
        // Start with nothing held, so the first clip cannot reach back.
        _ringCount = 0;
        _ringPos = 0;
      }
      _phase = AnalyzerPhase.recording;
    } else if (_phase == AnalyzerPhase.waiting && _sec >= _waitUntilSec) {
      _resetDetection();
      _calFrames.clear();
      _calLowFrames.clear();
      _phase = AnalyzerPhase.calibrating;
    }
  }

  /// The quiet end of one second: its second-quietest 50 ms. A snore rarely
  /// fills a whole second, so this follows the room and not the snoring.
  static double _lowOf(List<double> frames) {
    final sorted = [...frames]..sort();
    return sorted[math.min(1, sorted.length - 1)];
  }

  /// How far [_lowOf] sits below the middle of a steady sound, worked out
  /// from the room check so the two can be compared like for like.
  static double _lowBias(List<double> frames, int perSecond) {
    if (frames.length < perSecond) return 0;
    final lows = [
      for (var i = 0; i + perSecond <= frames.length; i += perSecond)
        _lowOf(frames.sublist(i, i + perSecond))
    ];
    return (_median(frames) - _median(lows)).clamp(0.0, 6.0);
  }

  /// Called once a measured second: decides whether the room has got
  /// louder (rain, a fan) or has gone back to how it was at the start.
  void _followBackground() {
    final window = config.backgroundWindowSeconds;
    if (window <= 0 || _secFrames.isEmpty) return;
    final quiet = _lowOf(_secFrames) + _bgBias;
    if (_bgLows.length < window) {
      _bgLows.add(quiet);
    } else {
      _bgLows[_bgPos] = quiet;
      _bgPos = (_bgPos + 1) % window;
    }
    if (_bgLows.length < config.backgroundMinSeconds) return;
    // The quieter end of the window: most of it has to be louder before
    // the room counts as louder.
    final sorted = [..._bgLows]..sort();
    final low = sorted[sorted.length ~/ 5];
    final rise = low - _floorDb!;
    if (rise < config.backgroundFallDb ||
        (_floorShift == 0 && rise < config.backgroundRiseDb)) {
      _floorShift = 0;
      return;
    }
    // A background that comes and goes (gusts, heavy drops) is given more
    // room, so its own swells are not taken for snores.
    final swell = (2 * (sorted[sorted.length ~/ 2] - low))
        .clamp(0.0, config.backgroundSwellMaxDb);
    _floorShift = rise + swell;
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    return sorted[sorted.length ~/ 2];
  }

  void _flushRows({bool all = false}) {
    final cutoff = _sec - config.rowDelaySeconds;
    var count = 0;
    for (final row in _pending) {
      if (!all && row.elapsedSeconds > cutoff) break;
      row.candidateEvents = _candidatesBySec.remove(row.elapsedSeconds) ?? 0;
      row.snores = _snoresBySec.remove(row.elapsedSeconds) ?? 0;
      onRow?.call(row);
      count++;
    }
    if (count > 0) _pending.removeRange(0, count);
  }
}
