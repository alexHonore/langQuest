/// The sound of the place, looped very low under a mission's conversation: a café, a market, a street. Field
/// recordings in the public domain (`assets/sounds/ambience/`, credited in its LICENSE.md), each set some 14 LU under
/// the voices. It drops further while a voice speaks and pauses while the learner records (the microphone would hear
/// it). Heard when the learner has sounds on (`LearnerState.soundEffects`).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/ambience_player.dart';
import 'ambience_loop.dart';
import 'clip_player.dart';
import 'take_recorder.dart';

/// A place's ambience (`assets/sounds/ambience/<name>.mp3`).
enum Ambience {
  cafe,
  restaurant,
  street,
  market,
  park,
  station,
  airport,
  transit,
  home,
  gathering;

  String get asset => 'assets/sounds/ambience/$name.mp3';
}

/// Plays one place at a time, following the voices and the microphone.
class AmbienceController {
  AmbienceController(this._make, {this.gain = 1});
  final double gain;

  final AmbienceLoopFactory? _make;
  AmbienceLoop? _loop;

  /// The share of its level the ambience keeps while a voice speaks.
  static const underVoices = 0.35;

  /// How long the ambience takes to come in, and to follow a voice.
  static const fadeIn = Duration(milliseconds: 1500);
  static const follow = Duration(milliseconds: 400);

  /// Whether a place is playing (or fading out at the end).
  bool get playing => _loop != null;

  bool get _muted => recordingsInProgress.value > 0 || previewsInProgress.value > 0;
  double get _target => _muted ? 0 : gain * (voicesPlaying.value > 0 ? underVoices : 1);

  /// Starts [ambience] (stopping any other), faded in.
  void play(Ambience ambience) {
    stop();
    final make = _make;
    if (make == null) return;
    final loop = make(ambience.asset);
    _loop = loop;
    voicesPlaying.addListener(_follow);
    recordingsInProgress.addListener(_follow);
    previewsInProgress.addListener(_follow);
    loop.fadeTo(_target, over: fadeIn);
  }

  // Silent at once when the microphone opens; smoothly under and back from a voice.
  void _follow() => _loop?.fadeTo(_target, over: _muted ? Duration.zero : follow);

  /// Fades the place out and lets it go.
  void stop() {
    voicesPlaying.removeListener(_follow);
    recordingsInProgress.removeListener(_follow);
    previewsInProgress.removeListener(_follow);
    final loop = _loop;
    _loop = null;
    loop?.dispose();
  }
}

/// Starts a place's loop; null where this build plays none (tests and unsupported platforms).
final ambienceLoopFactoryProvider = Provider<AmbienceLoopFactory?>((ref) => ambienceLoopFactory);
