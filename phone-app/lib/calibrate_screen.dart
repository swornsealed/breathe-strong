import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import 'analysis/calibration.dart';
import 'bs_theme.dart';
import 'recorder/night_recorder.dart';
import 'storage/calibration_store.dart';

/// Where to put the phone. Shown before the first night and on this screen.
const placementTips = [
  'On the bedside table, about an arm’s length from your head (50 cm to '
      '1 m), level with the mattress or a little above it.',
  'Bottom edge, where the microphone is, pointing towards you. Not under '
      'a pillow, in a drawer or behind a lamp.',
  'The same spot every night. Half the distance makes snoring sound about '
      '6 dB louder, so moving the phone changes the numbers.',
  'Plugged in, face down.',
];

class CalibrateScreen extends StatefulWidget {
  const CalibrateScreen({super.key, required this.recorder});

  final NightRecorder recorder;

  @override
  State<CalibrateScreen> createState() => _CalibrateScreenState();
}

class _CalibrateScreenState extends State<CalibrateScreen> {
  static const _seconds = 10;
  final _meter = TextEditingController();
  bool _measuring = false;
  int _left = 0;
  String? _message;
  bool _ok = false;

  @override
  void dispose() {
    _meter.dispose();
    super.dispose();
  }

  double? get _reading {
    final v = double.tryParse(_meter.text.trim().replaceAll(',', '.'));
    return v != null && v >= Calibration.meterMin && v <= Calibration.meterMax
        ? v
        : null;
  }

  /// Listens to the steady sound for [_seconds] and works out the offset.
  Future<void> _measure() async {
    final meter = _reading;
    if (meter == null) {
      setState(() {
        _ok = false;
        _message = 'Enter the sound meter’s reading first: a number between '
            '${Calibration.meterMin.round()} and '
            '${Calibration.meterMax.round()}.';
      });
      return;
    }
    final mic = AudioRecorder();
    if (!await mic.hasPermission()) {
      await mic.dispose();
      setState(() {
        _ok = false;
        _message = 'The microphone needs permission. Allow it in the '
            'phone’s settings for this app.';
      });
      return;
    }
    setState(() {
      _measuring = true;
      _left = _seconds;
      _message = null;
    });
    final sr = widget.recorder.config.sampleRate;
    final frame = sr ~/ 20; // 50 ms, as the night is measured
    final frames = <double>[];
    var energy = 0.0, fill = 0, skip = sr; // the first second settles
    int? carry;
    StreamSubscription<Uint8List>? sub;
    Timer? tick;
    try {
      final stream = await mic.startStream(widget.recorder.recordConfig);
      sub = stream.listen((bytes) {
        var i = 0;
        int sample(int lo, int hi) {
          final v = lo | (hi << 8);
          return v >= 0x8000 ? v - 0x10000 : v;
        }

        void add(int s) {
          if (skip > 0) {
            skip--;
            return;
          }
          final x = s / 32768.0;
          energy += x * x;
          if (++fill == frame) {
            final ms = energy / frame;
            frames.add(ms <= 1e-12 ? -120 : 10 * math.log(ms) / math.ln10);
            energy = 0;
            fill = 0;
          }
        }

        if (carry != null && bytes.isNotEmpty) {
          add(sample(carry!, bytes[0]));
          carry = null;
          i = 1;
        }
        for (; i + 1 < bytes.length; i += 2) {
          add(sample(bytes[i], bytes[i + 1]));
        }
        if (i < bytes.length) carry = bytes[i];
      });
      final done = Completer<void>();
      tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          if (!done.isCompleted) done.complete();
          return;
        }
        setState(() => _left--);
        if (_left <= 0 && !done.isCompleted) done.complete();
      });
      // One extra second for the settling second that is skipped.
      await done.future;
      await Future<void>.delayed(const Duration(seconds: 1));
    } catch (e) {
      frames.clear();
      _message = 'Couldn’t use the microphone: $e';
    } finally {
      tick?.cancel();
      await sub?.cancel();
      try {
        await mic.stop();
      } catch (_) {}
      await mic.dispose();
    }
    if (!mounted) return;
    if (frames.length < 100) {
      setState(() {
        _measuring = false;
        _ok = false;
        _message ??= 'Not enough sound came through. Try again.';
      });
      return;
    }
    final spread = Calibration.spreadDb(frames);
    if (spread > Calibration.steadySpreadDb) {
      setState(() {
        _measuring = false;
        _ok = false;
        _message = 'The sound wasn’t steady enough (it varied by '
            '${spread.round()} dB). Use a constant hiss, keep still and '
            'quiet, and try again.';
      });
      return;
    }
    final level = Calibration.levelDbFs(frames);
    final c = Calibration(
        offsetDb: meter - level, meterDb: meter, measured: DateTime.now());
    await CalibrationStore.save(c);
    if (!mounted) return;
    setState(() {
      _measuring = false;
      _ok = true;
      _message = 'Calibrated. Nights now show approximate real decibels as '
          'well as how far above the room a sound was.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final current = CalibrationStore.current;
    final busy = widget.recorder.isRunning;
    Widget step(String n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 30,
                child: Text(n, style: theme.textTheme.titleMedium)),
            Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: const BsCaps('Calibrate')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const BsLabel('Where to put the phone'),
          for (final t in placementTips)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: theme.textTheme.bodyLarge),
                    Expanded(child: Text(t, style: theme.textTheme.bodyLarge)),
                  ]),
            ),
          const SizedBox(height: 18),
          const BsLabel('Calibrate the microphone'),
          Text(
              'Optional, once per phone. Without it, nights show how far '
              'above your quiet room each sound was, which is what the '
              'score uses. With it, they also show approximate real '
              'decibels.',
              style: muted),
          const SizedBox(height: 14),
          step('1', 'Get a free sound level meter app. On iPhone, NIOSH SLM '
              'is a good one.'),
          step('2', 'Make a steady hiss at the bedside: a fan, a running '
              'tap, or white noise from another phone or a speaker.'),
          step('3', 'Hold this phone where it sits at night. Open the sound '
              'meter, wait for it to settle and note the dB(A) reading.'),
          step('4', 'Come back here, enter the reading, keep the hiss going '
              'and tap Measure. Stay still and quiet for $_seconds seconds.'),
          const SizedBox(height: 6),
          TextField(
            controller: _meter,
            enabled: !_measuring,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'Sound meter reading', suffixText: 'dB'),
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _measuring || busy ? null : _measure,
            child: BsCaps(_measuring
                ? 'Measuring... $_left'
                : busy
                    ? 'Stop the night first'
                    : 'Measure'),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: _ok ? BS.air : BS.amb)),
          ],
          const SizedBox(height: 22),
          if (current != null) ...[
            Text(
                'Calibrated on ${current.measured.day}/'
                '${current.measured.month}/${current.measured.year} '
                'against a reading of ${current.meterDb.toStringAsFixed(0)} dB.',
                style: muted),
            TextButton(
              onPressed: _measuring
                  ? null
                  : () async {
                      await CalibrationStore.save(null);
                      if (mounted) setState(() => _message = null);
                    },
              child: const Text('Remove the calibration'),
            ),
          ],
          Text(
              'A phone microphone is not a sound level meter. Expect the '
              'real-decibel figures to be within a few dB, and best for '
              'comparing your own nights.',
              style: muted),
        ],
      ),
    );
  }
}
