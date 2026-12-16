import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

import '../audio/clip_player.dart';
import '../audio/speech_start.dart';

bool get canPlayClips => true;

ClipPlayer createClipPlayer() => _WebClipPlayer();

/// An audio element, metered through Web Audio when it can be (a `data:` clip is same-origin; a cross-origin URL
/// without CORS would play silent through an analyser, so it is played unmetered and the level is simulated).
class _WebClipPlayer implements CheckedClipPlayer, ClipPreloader {
  final _levels = StreamController<double>.broadcast();
  final _progress = StreamController<double>.broadcast();
  web.AudioContext? _context;
  web.HTMLAudioElement? _audio;
  Completer<bool>? _done;
  Timer? _meter;
  bool _disposed = false;

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Stream<double> get progress => _progress.stream;

  // Keep only visible choices and a little look-ahead. Reuse a player for
  // replay after a natural end, never after a cancellation or error.
  final _prepared = <String, web.HTMLAudioElement>{};
  final _window = PreloadWindow();

  void _discard(web.HTMLAudioElement audio) {
    audio.removeAttribute('src');
    audio.load();
  }

  @override
  void preload(String url) {
    if (_disposed || _prepared.containsKey(url) || _audio?.src == url || web.document.hidden) return;
    if (url.startsWith('data:') || url.startsWith('blob:') || !_window.admit(url)) return;
    final audio = web.HTMLAudioElement()
      ..preload = 'auto'
      ..src = url;
    _skipLeadIn(audio, url);
    _keep(url, audio);
  }

  void _keep(String url, web.HTMLAudioElement audio) {
    if (_prepared.length >= 6) _discard(_prepared.remove(_prepared.keys.first)!);
    _prepared[url] = audio;
  }

  void _skipLeadIn(web.HTMLAudioElement audio, String url) {
    final start = SpeechStarts.forUrl(url);
    if (start == 0) return;
    try {
      // Before metadata this sets the default playback position. Set it
      // during preparation too so a tap doesn't need a second range request.
      if ((audio.currentTime - start / 1000).abs() > .005) audio.currentTime = start / 1000;
    } catch (_) {
      // Browsers without seeking still play the complete file.
    }
  }

  @override
  void prime() {
    try {
      final context = _context ??= web.AudioContext();
      if (context.state == 'suspended') context.resume().toDart.ignore();
    } catch (_) {
      // No Web Audio: clips play unmetered.
    }
  }

  @override
  Future<void> play(String url, {double rate = 1}) async {
    await playChecked(url, rate: rate);
  }

  @override
  Future<bool> playChecked(String url, {double rate = 1}) async {
    if (_disposed) return true;
    stop();
    final done = Completer<bool>();
    // A slower rate keeps the voice's pitch (browsers preserve it by default; set for those that do not).
    final ready = _prepared.remove(url);
    final audio = ready != null && ready.error == null ? ready : (web.HTMLAudioElement()..src = url);
    audio
      ..defaultPlaybackRate = rate
      ..playbackRate = rate
      ..preservesPitch = true;
    _skipLeadIn(audio, url);
    _audio = audio;
    _done = done;
    // Counted until it ends or is stopped (`done` completes exactly once).
    voicesPlaying.value++;
    unawaited(done.future.whenComplete(() => voicesPlaying.value--));
    void finish([bool success = true]) {
      if (done.isCompleted) return;
      if (!success) audio.pause();
      _meter?.cancel();
      _meter = null;
      if (!_levels.isClosed) _levels.add(0);
      done.complete(success);
    }

    audio.onended = ((web.Event _) {
      if (done.isCompleted) return;
      finish();
      _audio = null;
      audio.onended = null;
      audio.onerror = null;
      if (ready != null && !_disposed) {
        _keep(url, audio);
        // Let all end listeners observe the full duration before rewinding.
        Timer.run(() {
          if (_prepared[url] != audio) return;
          try {
            audio.currentTime = SpeechStarts.forUrl(url) / 1000;
          } catch (_) {
            _prepared.remove(url);
          }
        });
      }
    }).toJS;
    audio.onerror = ((web.Event _) => finish(false)).toJS;
    final analyser = url.startsWith('data:') ? _analyserFor(audio) : null;
    final samples = analyser == null ? null : JSFloat32Array.withLength(analyser.fftSize);
    var tick = 0;
    var lastTime = 0.0;
    var stalled = 0;
    _meter = Timer.periodic(const Duration(milliseconds: 50), (_) {
      tick++;
      if (lastTime == audio.currentTime) {
        if (++stalled >= 160) return finish(false);
      } else {
        stalled = 0;
        lastTime = audio.currentTime;
      }
      final duration = audio.duration;
      if (duration.isFinite && duration > 0 && !_progress.isClosed) _progress.add((audio.currentTime / duration).clamp(0.0, 1.0));
      if (audio.paused || _levels.isClosed) return;
      if (analyser != null && samples != null) {
        analyser.getFloatTimeDomainData(samples);
        var peak = 0.0;
        for (final sample in samples.toDart) {
          if (sample.abs() > peak) peak = sample.abs();
        }
        _levels.add(math.min(1, peak * 1.6));
      } else {
        // No meter: a speech-like rhythm, so the mouth still moves while the line plays.
        _levels.add(0.35 + 0.35 * math.sin(tick * 1.7).abs());
      }
    });
    try {
      audio.play().toDart.catchError((Object _) {
        finish(false);
        return null;
      }).ignore();
    } catch (_) {
      finish(false);
    }
    return done.future;
  }

  web.AnalyserNode? _analyserFor(web.HTMLAudioElement audio) {
    try {
      final context = _context ??= web.AudioContext();
      if (context.state == 'suspended') context.resume().toDart.ignore();
      final analyser = context.createAnalyser()..fftSize = 1024;
      context.createMediaElementSource(audio)
        ..connect(analyser)
        ..connect(context.destination);
      return analyser;
    } catch (_) {
      return null;
    }
  }

  @override
  void stop() {
    final audio = _audio;
    _audio = null;
    audio?.pause();
    _meter?.cancel();
    _meter = null;
    final done = _done;
    if (done != null && !done.isCompleted) done.complete(true);
    if (!_levels.isClosed) _levels.add(0);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
    _prepared.values.forEach(_discard);
    _prepared.clear();
    _levels.close();
    _progress.close();
    final context = _context;
    _context = null;
    if (context != null && context.state != 'closed') context.close().toDart.ignore();
  }
}
