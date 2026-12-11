// Reads the assets from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/audio/sound_effects.dart';
import 'package:langquest_mobile/core/audio/take_recorder.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';

import 'support.dart';

void main() {
  test('every interface sound is bundled, credited, and quieter than full volume', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/sounds/ui/'));
    final credits = File('assets/sounds/ui/LICENSE.md').readAsStringSync();
    for (final sfx in Sfx.values) {
      expect(File(sfx.asset).existsSync(), isTrue, reason: sfx.asset);
      expect(credits, contains('${sfx.file}.mp3'), reason: 'credited: ${sfx.file}');
      expect(sfx.volume, inExclusiveRange(0, 1));
    }
  });

  test('a sound is heard when the learner has sounds on, never while a take is being recorded', () {
    final played = <String>[];
    void player(String asset, double volume) => played.add(asset);
    expect(SoundEffects(enabled: true, player: player, haptics: false).play(Sfx.correct), isTrue);
    expect(played, ['assets/sounds/ui/correct.mp3']);

    expect(SoundEffects(enabled: false, player: player, haptics: false).play(Sfx.correct), isFalse);
    expect(const SoundEffects(enabled: true, haptics: false).play(Sfx.correct), isFalse, reason: 'no player in this build');

    recordingsInProgress.value++;
    addTearDown(() => recordingsInProgress.value = 0);
    expect(SoundEffects(enabled: true, player: player, haptics: false).play(Sfx.match), isFalse);
    recordingsInProgress.value--;
    expect(SoundEffects(enabled: true, player: player, haptics: false).play(Sfx.match), isTrue);
    expect(played, ['assets/sounds/ui/correct.mp3', 'assets/sounds/ui/match.mp3']);
  });

  test('the setting is saved, on by default (older saved states too), and kept when progress is reset', () async {
    const off = LearnerState(soundEffects: false);
    expect(LearnerState.fromJson(jsonDecode(jsonEncode(off.toJson()))).soundEffects, isFalse);
    expect(LearnerState.fromJson({'v': LearnerState.schemaVersion}).soundEffects, isTrue);

    final container = await testContainer(prefs: {LearnerStore.key: jsonEncode(off.toJson())});
    addTearDown(container.dispose);
    expect(container.read(soundEffectsProvider).enabled, isFalse);
    container.read(appStateProvider.notifier).resetAll();
    expect(container.read(appStateProvider).learner.soundEffects, isFalse);
    container.read(appStateProvider.notifier).setSoundEffects(true);
    expect(container.read(soundEffectsProvider).enabled, isTrue);
  });
}
