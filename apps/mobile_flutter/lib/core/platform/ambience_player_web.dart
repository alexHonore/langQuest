import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import '../audio/ambience_loop.dart';

AmbienceLoopFactory? get ambienceLoopFactory => _WebAmbienceLoop.new;

/// Fade a looping file in 50 ms steps. On iOS the media element's volume
/// can be read-only, so send quiet game loops through Web Audio instead.
class _WebAmbienceLoop implements AmbienceLoop {
  _WebAmbienceLoop(String asset)
    : _audio = web.HTMLAudioElement()
        // The web build serves an asset under `assets/` + its key.
        ..src = Uri.base.resolve('assets/$asset').toString()
        ..loop = true
        ..preload = 'auto' {
    _set(0);
  }

  final web.HTMLAudioElement _audio;
  Timer? _ramp;
  web.AudioContext? _context;
  web.GainNode? _gain;
  bool _started = false;

  void _quietFallback() {
    try {
      final context = _context = web.AudioContext();
      final node = context.createGain();
      node.gain.value = 0;
      context.createMediaElementSource(_audio).connect(node);
      node.connect(context.destination);
      _gain = node;
      context.resume().toDart.ignore();
    } catch (_) {
      // Never play a quiet loop at full volume on an unsupported browser.
      _audio.muted = true;
    }
  }

  double _volume = 0;
  bool _released = false;

  void _set(double volume) {
    _volume = volume;
    try {
      if (_gain case final node?) {
        node.gain.value = volume;
      } else {
        _audio.volume = volume;
      }
    } catch (_) {}
  }

  @override
  void fadeTo(double volume, {Duration over = const Duration(milliseconds: 600)}) {
    if (_released) return;
    _ramp?.cancel();
    final target = volume.clamp(0.0, 1.0);
    if (!_started && target > 0) {
      _started = true;
      if (target < .2 && _audio.volume > .2) _quietFallback();
    }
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
      _gain?.disconnect();
      _context?.close().toDart.ignore();
    });
  }
}
