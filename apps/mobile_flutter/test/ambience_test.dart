// Reads the asset folder and the content bundle from disk (dart:io): VM only.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/ambience.dart';
import 'package:langquest_mobile/core/audio/ambience_loop.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/take_recorder.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/features/learn/learn_logic.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/scenes/scene_ambience.dart';
import 'package:langquest_mobile/features/scenes/scene_models.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'support.dart';

/// A loop that records what it was asked.
class FakeLoop implements AmbienceLoop {
  FakeLoop(this.asset);

  final String asset;
  final fades = <(double, Duration)>[];
  bool disposed = false;

  double get volume => fades.last.$1;

  @override
  void fadeTo(double volume, {Duration over = const Duration(milliseconds: 600)}) {
    expect(disposed, isFalse, reason: 'a released loop was faded');
    fades.add((volume, over));
  }

  @override
  void dispose() => disposed = true;
}

Future<void> settle(WidgetTester t, [int ms = 900]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() {
    voicesPlaying.value = 0;
    recordingsInProgress.value = 0;
    previewsInProgress.value = 0;
  });

  group('AmbienceController', () {
    late List<FakeLoop> loops;
    late AmbienceController controller;

    setUp(() {
      loops = [];
      controller = AmbienceController((asset) {
        final loop = FakeLoop(asset);
        loops.add(loop);
        return loop;
      });
    });

    test('fades the place in, drops it under a voice and brings it back', () {
      controller.play(Ambience.cafe);
      expect(loops.single.asset, 'assets/sounds/ambience/cafe.mp3');
      expect(loops.single.fades.single, (1.0, AmbienceController.fadeIn));

      voicesPlaying.value++;
      expect(loops.single.volume, AmbienceController.underVoices);
      voicesPlaying.value--;
      expect(loops.single.volume, 1.0);
    });

    test('is silent at once while the learner records, under a voice or not', () {
      controller.play(Ambience.market);
      voicesPlaying.value++;
      recordingsInProgress.value++;
      expect(loops.single.fades.last, (0.0, Duration.zero));
      voicesPlaying.value--;
      expect(loops.single.volume, 0.0);
      recordingsInProgress.value--;
      expect(loops.single.volume, 1.0);
    });

    test('a replay silences the room until both the preview and microphone stop', () {
      controller.play(Ambience.cafe);
      previewsInProgress.value++;
      expect(loops.single.fades.last, (0.0, Duration.zero));
      recordingsInProgress.value++;
      previewsInProgress.value--;
      expect(loops.single.volume, 0);
      recordingsInProgress.value--;
      expect(loops.single.volume, 1);
      controller.stop();
      previewsInProgress.value++;
    });

    test('starts under a voice already playing, and silent while recording', () {
      voicesPlaying.value = 1;
      controller.play(Ambience.street);
      expect(loops.single.volume, AmbienceController.underVoices);
      controller.stop();
      recordingsInProgress.value = 1;
      controller.play(Ambience.street);
      expect(loops.last.volume, 0.0);
    });

    test('one place at a time; once stopped it no longer follows the voices', () {
      controller.play(Ambience.cafe);
      controller.play(Ambience.park);
      expect(loops.map((l) => l.asset), ['assets/sounds/ambience/cafe.mp3', 'assets/sounds/ambience/park.mp3']);
      expect(loops.first.disposed, isTrue);
      expect(controller.playing, isTrue);

      controller.stop();
      expect(loops.last.disposed, isTrue);
      expect(controller.playing, isFalse);
      voicesPlaying.value++;
      recordingsInProgress.value++;
      controller.stop();
    });

    test('plays nothing where the build has no loop', () {
      final none = AmbienceController(null)..play(Ambience.home);
      expect(none.playing, isFalse);
      none.stop();
    });
  });

  test('the sound of the place is its own setting; one saved before it follows Sound effects', () {
    expect(const LearnerState().placeSounds, isTrue);
    // A learner's state as it was saved before the setting existed.
    final before = const LearnerState().toJson()..remove('placeSounds');
    expect(LearnerState.fromJson({...before, 'soundEffects': false}).placeSounds, isFalse, reason: 'a learner who had silenced the app');
    expect(LearnerState.fromJson({...before, 'soundEffects': true}).placeSounds, isTrue);
    expect(LearnerState.fromJson({...before, 'soundEffects': false, 'placeSounds': true}).placeSounds, isTrue);
    final quietPlace = LearnerState.fromJson(const LearnerState(placeSounds: false).toJson());
    expect((quietPlace.placeSounds, quietPlace.soundEffects), (false, true));
  });

  test('every place but the quiet ones has its sound, bundled and credited', () {
    final quiet = {SceneId.office, SceneId.clinic};
    for (final id in SceneId.values) {
      expect(ambienceOf(id) == null, quiet.contains(id), reason: '$id');
    }
    final license = File('assets/sounds/ambience/LICENSE.md').readAsStringSync();
    expect(license, contains('CC0'));
    for (final ambience in Ambience.values) {
      final file = File(ambience.asset);
      expect(file.existsSync(), isTrue, reason: ambience.asset);
      // A short low-rate loop: a mission fetches its place's sound when it opens.
      expect(file.lengthSync(), lessThan(300 * 1024), reason: ambience.asset);
      expect(license, contains('${ambience.name}.mp3'), reason: 'credit for ${ambience.name}');
    }
    expect(Directory('assets/sounds/ambience').listSync().whereType<File>().where((f) => f.path.endsWith('.mp3')), hasLength(Ambience.values.length));
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/sounds/ambience/'));
  });

  group('the mission screen', () {
    const missionKey = 'es_greet_and_introduce';

    Future<List<FakeLoop>> openMission(
      WidgetTester t, {
      bool placeSounds = true,
      bool soundEffects = true,
      String route = '/mission/$missionKey',
    }) async {
      t.view.physicalSize = const Size(390 * 3, 844 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final loops = <FakeLoop>[];
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            ...await testOverrides(),
            ambienceLoopFactoryProvider.overrideWithValue((asset) {
              final loop = FakeLoop(asset);
              loops.add(loop);
              return loop;
            }),
          ],
          child: const LangQuestApp(),
        ),
      );
      final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
      final notifier = container.read(appStateProvider.notifier)
        ..setReduceMotion(true)
        ..setSoundEffects(soundEffects)
        ..setPlaceSounds(placeSounds);
      notifier.enroll('spanish-spain', 'en');
      notifier.completeStop(missionKey, PathStop.learn);
      notifier.completeStop(missionKey, PathStop.practise);
      container.read(appRouterProvider).go(route);
      await settle(t, 1500);
      return loops;
    }

    testWidgets('plays the sound of its place, and lets it go on leaving', (t) async {
      final place = ambienceOf(sceneIdForMission(testBundle.mission(missionKey)!))!;
      final loops = await openMission(t);
      expect(loops.single.asset, place.asset);
      expect(loops.single.disposed, isFalse);

      final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
      container.read(appRouterProvider).go('/');
      await settle(t);
      expect(loops.single.disposed, isTrue);
    });

    testWidgets('the Learn scene plays its place from the cold open on', (t) async {
      final place = ambienceOf(sceneIdForMission(testBundle.mission(missionKey)!))!;
      final loops = await openMission(t, route: '/learn/$missionKey/scene');
      expect(find.text('Enter the scene'), findsOneWidget);
      expect(loops.single.asset, place.asset);
      await t.tap(find.text('Enter the scene'));
      await settle(t);
      expect(loops.single.disposed, isFalse, reason: 'the same place goes on into the scene');
    });

    testWidgets('plays none with the sound of the place off', (t) async {
      final loops = await openMission(t, placeSounds: false);
      expect(loops, isEmpty);
      expect(find.byTooltip('Turn on the sound of the place'), findsOneWidget, reason: 'the stage offers it back');
    });

    testWidgets('Sound effects off leave the place to its own setting', (t) async {
      final loops = await openMission(t, soundEffects: false);
      expect(loops, hasLength(1));
    });

    testWidgets("the button after the place's name turns its sound off and on, and the choice holds", (t) async {
      final loops = await openMission(t);
      final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
      await t.tap(find.byTooltip('Turn off the sound of the place'));
      await settle(t, 300);
      expect(loops.single.disposed, isTrue);
      expect(container.read(appStateProvider).learner.placeSounds, isFalse);

      await t.tap(find.byTooltip('Turn on the sound of the place'));
      await settle(t, 300);
      expect(loops, hasLength(2));
      expect(loops.last.disposed, isFalse);
      expect(container.read(appStateProvider).learner.placeSounds, isTrue);
      expect(find.bySemanticsLabel('Sound of the place'), findsOneWidget);
    });

    testWidgets('the briefing offers the same button, and the scene keeps the choice', (t) async {
      final loops = await openMission(t, route: '/learn/$missionKey/scene');
      expect(find.text('Enter the scene'), findsOneWidget);
      await t.tap(find.byTooltip('Turn off the sound of the place'));
      await settle(t, 300);
      expect(loops.single.disposed, isTrue);
      await t.tap(find.text('Enter the scene'));
      await settle(t);
      expect(loops, hasLength(1), reason: 'the scene stays quiet');
      expect(find.byTooltip('Turn on the sound of the place'), findsOneWidget);
    });
  });
}
