import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import '../audio/ambience_loop.dart';
import '../audio/take_recorder.dart';
import 'mobile_io.dart';

AmbienceLoopFactory? get ambienceLoopFactory => isNativeMobile ? NativeAmbience.new : null;

/// Keep the playhead when muted. A late asset load must never unmute a room
/// after starting a recording, leaving a lesson, or putting the app away.
class NativeAmbience implements AmbienceLoop {
  NativeAmbience(String asset, {AudioPlayer? player}) : _player = player ?? AudioPlayer() {
    _lifecycle = AppLifecycleListener(onHide: _hide, onResume: _resume);
    // The controller detaches during fade-out. A new hold can start before it ends.
    recordingsInProgress.addListener(_mute);
    previewsInProgress.addListener(_mute);
    unawaited(_load(asset));
  }

  final AudioPlayer _player;
  late final AppLifecycleListener _lifecycle;
  Timer? _ramp;
  bool _ready = false;
  bool _closing = false;
  bool _hidden = appInBackground;
  double _volume = 0;
  double _target = 0;
  Duration _over = Duration.zero;

  bool get _muted => _hidden || recordingsInProgress.value > 0 || previewsInProgress.value > 0;

  Future<void> _load(String asset) async {
    try {
      await _player.setVolume(0);
      await _player.setLoopMode(LoopMode.one);
      await _player.setAsset(asset);
      if (_closing) return;
      _ready = true;
      _apply();
    } catch (_) {
      // A missing loop must never prevent the learner from speaking.
    }
  }

  void _hide() {
    _hidden = true;
    _mute();
  }

  void _resume() {
    if (!_hidden) return;
    _hidden = false;
    _apply();
  }

  void _mute() {
    if (!_muted) return;
    _ramp?.cancel();
    _set(0);
    _player.pause().ignore();
  }

  void _set(double value) {
    _volume = value;
    _player.setVolume(value).ignore();
  }

  @override
  void fadeTo(double volume, {Duration over = const Duration(milliseconds: 600)}) {
    if (_closing) return;
    _target = volume.clamp(0, 1);
    _over = over;
    _apply();
  }

  void _apply() {
    if (!_ready || _closing) return;
    if (_muted) return _mute();
    _ramp?.cancel();
    final target = _target;
    if (target > 0 && !_player.playing) _player.play().ignore();
    if (_over == Duration.zero) {
      _set(target);
      if (target == 0) _player.pause().ignore();
      return;
    }
    final steps = math.max(1, _over.inMilliseconds ~/ 50);
    final from = _volume;
    _ramp = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      _set(from + (target - from) * (timer.tick / steps).clamp(0, 1));
      if (timer.tick < steps) return;
      timer.cancel();
      if (target == 0) _player.pause().ignore();
    });
  }

  @override
  void dispose() {
    if (_closing) return;
    fadeTo(0, over: const Duration(milliseconds: 500));
    _closing = true;
    void release() {
      _ramp?.cancel();
      recordingsInProgress.removeListener(_mute);
      previewsInProgress.removeListener(_mute);
      _lifecycle.dispose();
      _player.dispose().ignore();
    }

    if (_ready && _volume > 0) {
      Timer(const Duration(milliseconds: 550), release);
    } else {
      release();
    }
  }
}
