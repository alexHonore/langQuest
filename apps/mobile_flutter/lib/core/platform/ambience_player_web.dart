import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import '../audio/ambience_loop.dart';

AmbienceLoopFactory? get ambienceLoopFactory => _WebAmbienceLoop.new;

/// An audio element looping the file; its volume is ramped by steps of 50 ms (iOS ignores it: there the ambience
/// keeps the file's own low level, and only pauses).
class _WebAmbienceLoop implements AmbienceLoop {
  _WebAmbienceLoop(String asset)
    : _audio = web.HTMLAudioElement()
        // The web build serves an asset under `assets/` + its key.
        ..src = Uri.base.resolve('assets/$asset').toString()
        ..loop = true
        ..preload = 'auto'
        ..volume = 0;

  final web.HTMLAudioElement _audio;
  Timer? _ramp;
  double _volume = 0;
  bool _released = false;

  void _set(double volume) {
    _volume = volume;
    try {
      _audio.volume = volume;
    } catch (_) {}
  }

  @override
  void fadeTo(double volume, {Duration over = const Duration(milliseconds: 600)}) {
    if (_released) return;
    _ramp?.cancel();
    final target = volume.clamp(0.0, 1.0);
    // Refused before the learner's first tap (autoplay rules) or when the file is missing: the place stays silent.
    if (target > 0 && _audio.paused) _audio.play().toDart.ignore();
    final steps = math.max(1, over.inMilliseconds ~/ 50);
    final from = _volume;
    if (over == Duration.zero) {
      _set(target);
      if (target == 0) _audio.pause();
      return;
    }
    var step = 0;
    _ramp = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      step++;
      _set(from + (target - from) * (step / steps));
      if (step < steps) return;
      timer.cancel();
      if (target == 0) _audio.pause();
    });
  }

  @override
  void dispose() {
    if (_released) return;
    fadeTo(0, over: const Duration(milliseconds: 500));
    _released = true;
    Timer(const Duration(milliseconds: 600), () {
      _ramp?.cancel();
      _audio
        ..pause()
        ..removeAttribute('src')
        ..load();
    });
  }
}
