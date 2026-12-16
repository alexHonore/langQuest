import 'dart:async';
import 'dart:math' as math;

import 'package:audio_decode/audio_decode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import '../audio/clip_player.dart';
import '../audio/speech_start.dart';
import '../audio/take_recorder.dart';
import 'clip_source_io.dart';
import 'mobile_io.dart';

bool get canPlayClips => isNativeMobile;
ClipPlayer createClipPlayer() => NativeClipPlayer();

/// Downsample the character's inline voice to the same 50 ms mouth animation
/// clock as the browser. Only needed when the portrait is listening.
List<double> clipPeaks(Uint8List bytes) {
  final pcm = decodeAudio(bytes);
  final step = (pcm.sampleRate * pcm.channels / 20).round();
  final result = <double>[];
  for (var start = 0; start < pcm.samples.length; start += step) {
    var peak = 0;
    final end = math.min(start + step, pcm.samples.length);
    for (var i = start; i < end; i++) {
      peak = math.max(peak, pcm.samples[i].abs());
    }
    result.add(math.min(1, peak * 1.6 / 32768));
  }
  return result;
}

class NativeClipPlayer implements CheckedClipPlayer, ClipPreloader {
  NativeClipPlayer({this.makePlayer = AudioPlayer.new, this.source = nativeSource});

  final AudioPlayer Function() makePlayer;
  final Future<AudioSource> Function(String) source;
  final _levels = StreamController<double>.broadcast();
  final _progress = StreamController<double>.broadcast();
  _Playback? _active;
  bool _disposed = false;

  @override
  Stream<double> get levels => _levels.stream;
  @override
  Stream<double> get progress => _progress.stream;
  @override
  void prime() {}

  final _window = PreloadWindow();
  @override
  void preload(String url) {
    if (_disposed || appInBackground || !url.startsWith('https:') || !_window.admit(url)) return;
    prepareNativeClip(url);
  }

  @override
  Future<void> play(String url, {double rate = 1}) async {
    await playChecked(url, rate: rate);
  }

  @override
  Future<bool> playChecked(String url, {double rate = 1}) async {
    if (_disposed || appInBackground || recordingsInProgress.value > 0) return true;
    stop();
    final run = _active = _Playback(makePlayer(), onMeter: _meter);
    voicesPlaying.value++;
    recordingsInProgress.addListener(_checkMic);
    try {
      return await run.play(source(url), rate: rate, measure: _levels.hasListener, startMs: SpeechStarts.forUrl(url));
    } finally {
      if (_active == run) stop();
      voicesPlaying.value--;
    }
  }

  void _meter(double level, double? fraction) {
    if (fraction != null) _progress.add(fraction);
    _levels.add(level);
  }

  void _checkMic() {
    if (recordingsInProgress.value > 0) stop();
  }

  @override
  void stop() {
    final run = _active;
    if (run == null) return;
    _active = null;
    recordingsInProgress.removeListener(_checkMic);
    run.finish();
    _levels.add(0);
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    stop();
    _levels.close();
    _progress.close();
  }
}

/// One play request, including loading. Stopping must unblock the caller
/// immediately, even while waiting for a remote clip or the platform decoder.
class _Playback {
  _Playback(this.player, {this.onMeter});

  final AudioPlayer player;
  final void Function(double, double?)? onMeter;
  final _done = Completer<bool>();
  Timer? _meter;
  StreamSubscription<PlayerException>? _errors;
  AppLifecycleListener? _lifecycle;
  List<double>? _peaks;

  Future<bool> play(Future<AudioSource> source, {double rate = 1, bool measure = false, int startMs = 0}) {
    _lifecycle = AppLifecycleListener(onHide: finish);
    _errors = player.errorStream.listen((_) => finish(success: false));
    unawaited(_load(source, rate, measure, startMs));
    return _done.future;
  }

  Future<void> _load(Future<AudioSource> request, double rate, bool measure, int startMs) async {
    try {
      final source = await request;
      if (_done.isCompleted) return;
      if (measure && source is MemoryClip) {
        compute(clipPeaks, source.bytes).then((peaks) => _peaks = peaks).ignore();
      }
      final duration = await player.setAudioSource(source, initialPosition: startMs == 0 ? null : Duration(milliseconds: startMs)).timeout(const Duration(seconds: 15));
      if (_done.isCompleted) return;
      await player.setSpeed(rate);
      if (_done.isCompleted) return;
      if (onMeter != null) _meter = Timer.periodic(const Duration(milliseconds: 50), _tick);
      final limit = (duration ?? const Duration(minutes: 2)) * (1 / rate) + const Duration(seconds: 5);
      await player.play().timeout(limit);
      finish(success: player.processingState == ProcessingState.completed);
    } catch (_) {
      finish(success: false);
    }
  }

  void _tick(Timer timer) {
    if (!player.playing || player.processingState != ProcessingState.ready) return;
    final position = player.position.inMilliseconds;
    final length = player.duration?.inMilliseconds ?? 0;
    final peaks = _peaks;
    // Same fallback as the browser for remote clips without a sample meter.
    final level = peaks == null ? 0.35 + 0.35 * math.sin(timer.tick * 1.7).abs() : (peaks.elementAtOrNull(position ~/ 50) ?? 0.0);
    onMeter!(level, length > 0 ? (position / length).clamp(0.0, 1.0) : null);
  }

  void finish({bool success = true}) {
    if (_done.isCompleted) return;
    _done.complete(success);
    _meter?.cancel();
    _lifecycle?.dispose();
    _errors?.cancel();
    player.dispose().ignore();
  }
}

class TakePreview {
  _Playback? _active;

  Future<void> play(Uint8List wav) async {
    if (appInBackground || recordingsInProgress.value > 0) return;
    stop();
    final run = _active = _Playback(AudioPlayer());
    previewsInProgress.value++;
    try {
      if (!await run.play(Future.value(MemoryClip(wav, 'audio/wav')))) throw const ReplayException();
    } finally {
      if (_active == run) _active = null;
      previewsInProgress.value--;
    }
  }

  void stop() {
    _active?.finish();
    _active = null;
  }
}
