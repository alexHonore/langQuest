/// The interface's short sounds and the haptic tap that goes with each.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/sfx_player.dart';
import '../services/app_state.dart';
import 'take_recorder.dart';

/// A sound of the interface (`assets/sounds/ui/`: CC0 sounds by Kenney, see `LICENSE.md` there). Bundled with the app,
/// apart from `assets/audio/` (the course clips, published to the content bucket). Each file is already set about
/// 8 dB under the voices: a level set in code would not hold everywhere (iOS ignores an audio element's volume).
enum Sfx {
  /// A card or a tile picked.
  flip('flip'),

  /// An answer that is right.
  correct('correct'),

  /// An answer that is not (soft: a nudge, never a buzzer).
  wrong('wrong'),

  /// Two cards that belong together.
  match('match'),

  /// Points earned.
  reward('reward'),

  /// A mission, a practice or a game finished.
  complete('complete');

  const Sfx(this.file);

  final String file;

  /// The asset's key (`assets/sounds/ui/correct.mp3`).
  String get asset => 'assets/sounds/ui/$file.mp3';
}

/// Plays [Sfx] when the learner wants them ([LearnerState.soundEffects]), never while a take is being recorded (the
/// microphone would hear it), with a haptic tap on devices that have one.
class SoundEffects {
  const SoundEffects({required this.enabled, this.player, this.haptics = true});

  /// The learner's setting.
  final bool enabled;

  /// Plays an asset; null where this build plays no sound (the tests, the platforms without an audio element).
  final SfxPlayer? player;

  final bool haptics;

  /// Whether [sfx] is heard now: a caller about to say a phrase waits a moment after it ([pauseAfter]), so the two never
  /// overlap.
  bool play(Sfx sfx) {
    if (recordingsInProgress.value > 0) return false;
    if (haptics) _tap(sfx);
    final player = this.player;
    if (!enabled || player == null) return false;
    player(sfx.asset);
    return true;
  }

  /// How long a phrase waits after a sound [play] said was heard.
  static const pauseAfter = Duration(milliseconds: 380);

  static void _tap(Sfx sfx) {
    switch (sfx) {
      case Sfx.flip:
        HapticFeedback.selectionClick();
      case Sfx.correct || Sfx.match:
        HapticFeedback.lightImpact();
      case Sfx.wrong:
        HapticFeedback.selectionClick();
      case Sfx.reward || Sfx.complete:
        HapticFeedback.mediumImpact();
    }
  }
}

/// The app's [SoundEffects], following the learner's setting.
final soundEffectsProvider = Provider<SoundEffects>((ref) {
  final enabled = ref.watch(appStateProvider.select((s) => s.learner.soundEffects));
  return SoundEffects(enabled: enabled, player: kIsWeb ? sfxPlayer : null);
});
