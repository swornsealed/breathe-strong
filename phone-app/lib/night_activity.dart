import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'analysis/night_analyzer.dart';
import 'recorder/night_recorder.dart';

/// The card on the iPhone lock screen while a night is being recorded
/// (ios/BreatheWidgets: NightActivityWidget).
///
/// It says that a night is being recorded and for how long. It never says
/// what was heard. The phone draws the clocks itself, so the app only speaks
/// up when the stage changes.

/// Set when "Stop and see my night" is tapped on the lock screen; the
/// recording screen answers by asking "End the night?".
final stopAsked = ValueNotifier<bool>(false);

/// A night shorter than this was a try-out: the card just goes away.
const _realNight = Duration(minutes: 2);

/// The stage the card shows, and when its countdown ends:
///  - 'paused': another app or a call has the microphone;
///  - 'settling': measuring the room, until the buzz;
///  - 'waiting': the quiet start, until recording begins;
///  - 'recording': the night itself.
({String phase, DateTime? until}) nightCardPhase({
  required bool micInterrupted,
  required bool calibrated,
  required AnalyzerPhase phase,
  required int secondsUntilChime,
  required int secondsUntilRecording,
  required DateTime now,
}) {
  if (micInterrupted) return (phase: 'paused', until: null);
  if (!calibrated) {
    return (
      phase: 'settling',
      until: now.add(Duration(seconds: secondsUntilChime)),
    );
  }
  if (phase != AnalyzerPhase.recording) {
    return (
      phase: 'waiting',
      until: now.add(Duration(seconds: secondsUntilRecording)),
    );
  }
  return (phase: 'recording', until: null);
}

class NightActivity {
  NightActivity(this._recorder);

  static const _channel = MethodChannel('breathestrong/night_activity');

  final NightRecorder _recorder;
  String? _shown;
  DateTime? _started;

  /// Starts following the recorder. A card left over from a night that is
  /// no longer running (the app was closed) is taken down.
  void start() {
    if (!Platform.isIOS) return;
    _recorder.addListener(_changed);
    if (_recorder.isRunning) {
      _changed();
    } else {
      clear();
    }
  }

  /// Takes the card down.
  Future<void> clear() async {
    if (!Platform.isIOS) return;
    _shown = null;
    try {
      await _channel.invokeMethod<String>('clear');
    } catch (_) {}
  }

  Future<void> _changed() async {
    final analyzer = _recorder.analyzer;
    final started = _recorder.startedAt;
    if (analyzer == null || started == null) {
      final was = _started;
      if (_shown == null || was == null) return;
      _shown = null;
      _started = null;
      final ended = DateTime.now();
      if (ended.difference(was) < _realNight) return clear();
      try {
        await _channel.invokeMethod<String>('end', {
          'started': was.millisecondsSinceEpoch,
          'ended': ended.millisecondsSinceEpoch,
        });
      } catch (_) {}
      return;
    }
    final now = nightCardPhase(
      micInterrupted: _recorder.micInterrupted,
      calibrated: analyzer.calibrated,
      phase: analyzer.phase,
      secondsUntilChime: analyzer.secondsUntilChime,
      secondsUntilRecording: analyzer.secondsUntilRecording,
      now: DateTime.now(),
    );
    if (now.phase == _shown) return;
    _shown = now.phase;
    _started = started;
    try {
      await _channel.invokeMethod<String>('show', {
        'phase': now.phase,
        'started': started.millisecondsSinceEpoch,
        if (now.until != null) 'until': now.until!.millisecondsSinceEpoch,
      });
    } catch (_) {}
  }
}
