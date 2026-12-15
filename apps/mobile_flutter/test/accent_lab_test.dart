@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';
import 'package:langquest_mobile/features/accent_lab/accent_catalog.dart';
import 'package:langquest_mobile/features/accent_lab/accent_choice.dart';
import 'package:langquest_mobile/features/accent_lab/lab_sample.dart';
import 'package:langquest_mobile/features/adventure/hold_button.dart';
import 'package:langquest_mobile/features/games/game_pool.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'recording_fakes.dart';
import 'support.dart';

const _tracks = {'english', 'lingala', 'swahili', 'arabic-moroccan', 'russian', 'spanish-latin-american', 'kinyarwanda'};
const _journey = Journey(level: StartingLevel.beginner, goal: Goal.everyday);

class _Device extends SpeechService {
  final calls = <(String, String, bool)>[];

  @override
  Future<void> stop() async {}

  @override
  Future<bool> supports(String? locale) async => locale == 'en-GB';

  @override
  Future<void> speak(String text, {required String locale, bool slow = false}) async => calls.add((text, locale, slow));
}

Future<void> _tap(WidgetTester t, Finder target) async {
  if (target.hitTestable().evaluate().isEmpty) await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

Future<ProviderContainer> _open(WidgetTester t, {FakeClipPlayer? player, FakeTake? take, _Device? device, FakeChecker? checker, bool adventure = true}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: adventure),
        speechServiceProvider.overrideWithValue(device ?? _Device()),
        clipPlayerFactoryProvider.overrideWithValue(player == null ? null : () => player),
        takeRecorderFactoryProvider.overrideWithValue(take == null ? null : () => FakeRecorder(take: take)),
        if (checker != null) speechCheckerProvider.overrideWithValue(checker),
      ],
      child: const LangQuestApp(),
    ),
  );
  final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
  c.read(appStateProvider.notifier).setReduceMotion(true);
  await t.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('only seven French pairs, unique choices, valid highlights and matching default recordings', () {
    expect(testBundle.tracks.where((t) => accentsFor(t.id, 'fr').isNotEmpty).map((t) => t.id).toSet(), _tracks);
    for (final track in testBundle.tracks) {
      expect(accentsFor(track.id, 'en'), isEmpty);
      expect(accentsFor(track.id, 'ru'), isEmpty);
    }
    for (final track in _tracks) {
      final course = testBundle.course(track, 'fr')!;
      final models = accentsFor(track, 'fr');
      expect(models.map((a) => a.locale).toSet(), hasLength(models.length));
      expect(models.where((a) => a.courseAudio).single, models.first);
      expect(selectedAccent(track, 'fr', 'unknown'), models.first);
      for (final model in models) {
        expect(model.sounds, hasLength(4));
        for (final items in [model.sounds.map((s) => s.ipa), model.sounds.map((s) => s.gesture), model.sounds.map((s) => s.line)]) {
          expect(items.toSet(), hasLength(4), reason: model.locale);
        }
        for (final s in model.sounds) {
          expect(s.line, contains(s.focus));
          if (course.track.primaryScript != 'Latn') expect(s.reading, contains(s.latinFocus!));
          if (!model.courseAudio) continue;
          final line = course.missions.expand((m) => m.expressions).where((e) => e.text == s.line && testBundle.voices.clipOf(e.id) != null);
          expect(line, isNotEmpty, reason: '$track: ${s.line}');
          expect(File(testBundle.voices.clipOf(line.first.id)!).lengthSync(), greaterThan(0));
        }
      }
    }
  });

  test('each enrollment keeps its own choice and tried sounds, independently of lesson state and sync', () async {
    final c = await testContainer(adventure: true);
    addTearDown(c.dispose);
    final save = c.read(appStateProvider.notifier);
    save.restoreEnrollment('english', 'fr');
    expect(c.read(appStateProvider).lab!.locale, 'en-US');
    save.setJourney(_journey);
    save.updateAccentLab('english|fr', 'en-GB', practised: 'en-GB/ɑː');
    save.enroll('swahili', 'fr', labAccent: 'sw-TZ');
    save.updateAccentLab('english|fr', 'en-US');
    expect(c.read(appStateProvider).lab!.locale, 'sw-TZ');
    expect(c.read(appStateProvider).learner.activeEnrollment!.labPractice, isEmpty);
    save.switchCourse('english|fr');
    final stored = c.read(learnerStoreProvider).load();
    expect(stored.activeEnrollment!.labAccent, 'en-GB');
    expect(stored.activeEnrollment!.labPractice, {'en-GB/ɑː'});
    expect(stored.courses, isEmpty);
    expect(stored.xpTotal, 0);
    expect(stored.journey!.toJson(), _journey.toJson());
    final old = jsonDecode(jsonEncode(stored.toJson())) as Map;
    old['enrollments'][0].remove('labAccent');
    old['enrollments'][0]['labPractice'] = [true, null];
    expect(LearnerState.fromJson(old).activeEnrollment!.labPractice, isEmpty);
    save.unenroll('english|fr');
    await save.loadCourse('english');
    save.enroll('english', 'fr');
    expect(c.read(appStateProvider).lab!.locale, 'en-US');
    expect(c.read(appStateProvider).learner.activeEnrollment!.labPractice, isEmpty);
    save.resetAll();
    expect(c.read(appStateProvider).lab, isNull);
  });

  testWidgets('course choice is optional, conditional on source and saved on Start only', (t) async {
    final c = await _open(t);
    final router = c.read(appRouterProvider);
    for (final track in ['russian', 'kinyarwanda', 'arabic-moroccan', 'spanish-spain']) {
      router.go('/course/$track?from=fr');
      await t.pumpAndSettle();
      expect(find.byType(AccentChoice), findsNothing);
    }
    router.go('/course/swahili?from=fr');
    await t.pumpAndSettle();
    await _tap(t, find.text('Tanzanie'));
    expect(c.read(appStateProvider).hasEnrollment, isFalse);
    await _tap(t, find.text('English'));
    expect(find.byType(AccentChoice), findsNothing);
    await _tap(t, find.text('Français'));
    await _tap(t, find.text('Commencer ce cours'));
    expect(c.read(appStateProvider).lab!.locale, 'sw-TZ');
    expect(c.read(learnerStoreProvider).load().activeEnrollment!.labAccent, 'sw-TZ');
    expect(router.state.matchedLocation, anyOf('/arrival', '/journey'));
  });

  testWidgets('Home lab plays matching clips, compares locally and changes the model without changing lesson audio', (t) async {
    final player = FakeClipPlayer(instant: true);
    final device = _Device();
    final take = FakeTake();
    final checker = FakeChecker([]);
    final c = await _open(t, player: player, device: device, take: take, checker: checker);
    c.read(appStateProvider.notifier)
      ..enroll('english', 'fr')
      ..setJourney(_journey);
    c.read(appRouterProvider).go('/');
    await t.pumpAndSettle();
    final original = c.read(appStateProvider).activeCourse!.track.voiceLocale;
    await t.scrollUntilVisible(find.text('Accent Lab'), 240, scrollable: find.byType(Scrollable).first);
    await _tap(t, find.text('Accent Lab'));
    expect(find.text('[ɹ]'), findsOneWidget);
    await _tap(t, find.text('Lentement'));
    expect(player.played.single, contains('en-us'));
    expect(player.rates.single, lessThan(1));
    await t.ensureVisible(find.byType(HoldButton));
    await t.pumpAndSettle();
    await t.longPress(find.byType(HoldButton));
    await t.pumpAndSettle();
    expect(checker.checked, isEmpty);
    await _tap(t, find.byTooltip('Écouter votre enregistrement'));
    expect(take.plays, 1);
    await _tap(t, find.text('J’ai essayé'));
    expect(take.disposed, isTrue);
    expect(find.text('1 / 4'), findsOneWidget);
    expect(find.text('[θ]'), findsOneWidget);
    await _tap(t, find.text('États-Unis'));
    await _tap(t, find.text('Sud de l’Angleterre'));
    expect(find.text('0 / 4'), findsOneWidget);
    expect(find.text('[ɑː]'), findsOneWidget);
    await _tap(t, find.text('Écouter'));
    expect(device.calls, [('Is it far?', 'en-GB', false)]);
    expect(player.played, hasLength(1));
    expect(c.read(appStateProvider).activeCourse!.track.voiceLocale, original);
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
  });

  testWidgets('Mini-games has a day-one challenge. Retry only misses, no XP, unlock or review', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = await _open(t);
    c.read(appStateProvider.notifier)
      ..enroll('lingala', 'fr', labAccent: 'ln-CG')
      ..setJourney(_journey);
    c.read(appRouterProvider).go('/play');
    await t.pumpAndSettle();
    expect(c.read(gamePoolProvider), isEmpty);
    await t.scrollUntilVisible(find.text('Défi Accent Lab'), 200);
    await _tap(t, find.text('Défi Accent Lab'));
    expect(find.text('Brazzaville'), findsOneWidget);
    final sounds = c.read(appStateProvider).lab!.sounds;
    final seen = <String>[];
    Future<void> answer({bool miss = false}) async {
      final sound = sounds.singleWhere((s) => find.text('[${s.ipa}]').evaluate().isNotEmpty);
      seen.add(sound.ipa);
      final pick = miss ? sounds.firstWhere((s) => s != sound && find.byKey(ValueKey('answer-${s.ipa}')).evaluate().isNotEmpty) : sound;
      await _tap(t, find.byKey(ValueKey('answer-${pick.ipa}')));
      expect(find.text(sound.tryIt), findsOneWidget);
      await _tap(t, find.text('Suivant'));
    }

    for (var i = 0; i < 4; i++) {
      await answer(miss: i == 1);
    }
    expect(seen.toSet(), hasLength(4));
    expect(find.text('3 sur 4 justes du premier coup'), findsOneWidget);
    await _tap(t, find.text('Reprendre les sons manqués'));
    await answer();
    expect(seen.last, seen[1]);
    expect(find.text('Défi terminé'), findsOneWidget);
    await _tap(t, find.text('Accent Lab'));
    expect(find.byType(LabSample), findsOneWidget);
    expect(find.text('Écouter'), findsNothing);
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
    expect(c.read(appStateProvider).learner.journey!.visits, isEmpty);
    expect(c.read(gameStatsProvider), isEmpty);
  });

  testWidgets('lab and challenge are hidden and guarded for another source or target', (t) async {
    final c = await _open(t);
    for (final pair in [('swahili', 'en'), ('spanish-spain', 'fr')]) {
      final state = c.read(appStateProvider.notifier);
      expect(state.enroll(pair.$1, pair.$2), isTrue);
      state.setJourney(_journey);
      for (final route in ['/play', '/accent-lab', '/play/accents']) {
        c.read(appRouterProvider).go(route);
        await t.pumpAndSettle();
        expect(find.byType(LabEntry), findsNothing);
        if (route != '/play') expect(find.byType(MissionUnavailable), findsOneWidget);
      }
    }
  });

  testWidgets('Classic can finish each model. Missing regional voices never play the default recording', (t) async {
    final player = FakeClipPlayer(instant: true);
    final device = _Device();
    final c = await _open(t, adventure: false, player: player, device: device);
    final state = c.read(appStateProvider.notifier)
      ..setUiLanguage('fr')
      ..setSpeakerForm(SpeakerForm.feminine)
      ..setFirstName('Ana');
    final router = c.read(appRouterProvider);
    for (final track in _tracks) {
      state.enroll(track, 'fr');
      router.go('/');
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Accent Lab'), 240, scrollable: find.byType(Scrollable).first);
      await _tap(t, find.text('Accent Lab'));
      final course = testBundle.course(track, 'fr')!;
      for (final accent in accentsFor(track, 'fr')) {
        if (!accent.courseAudio) {
          await _tap(t, find.text(c.read(appStateProvider).lab!.fr));
          await _tap(t, find.byKey(ValueKey('accent-${accent.locale}')));
        }
        expect(find.text('0 / 4'), findsOneWidget);
        for (final sound in accent.sounds) {
          expect(find.text('[${sound.ipa}]'), findsOneWidget);
          if (accent.courseAudio) {
            final lines = course.missions.expand((m) => m.expressions).where((e) => e.text == sound.line);
            final clip = lines.map((e) => testBundle.voices.clipOf(e.id)).nonNulls.first;
            expect(find.text('Écouter'), findsOneWidget, reason: sound.line);
            await _tap(t, find.text('Écouter'));
            expect(player.played.last, endsWith(clip.split('/').last), reason: sound.line);
          } else if (await device.supports(accent.locale)) {
            await _tap(t, find.text('Lentement'));
            expect(device.calls.last, (sound.line, accent.locale, true));
          } else {
            expect(find.text('Écouter'), findsNothing);
            expect(find.text('Lentement'), findsNothing);
          }
          await _tap(t, find.text('J’ai essayé'));
        }
        expect(find.text('4 / 4'), findsOneWidget);
        expect(find.text('J’ai essayé'), findsNothing);
        expect(c.read(learnerStoreProvider).load().activeEnrollment!.labPractice, containsAll(accent.sounds.map(accent.keyFor)));
      }
    }
    expect(player.played, hasLength(28));
    expect(device.calls, hasLength(4));
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
  });

  testWidgets('large text on a narrow device, all pilot courses, script choices and accessible controls', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = await _open(t, player: FakeClipPlayer(instant: true));
    final state = c.read(appStateProvider.notifier)..setTextScale(2);
    for (final track in _tracks) {
      state.enroll(track, 'fr');
      c.read(appRouterProvider).go('/accent-lab');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: track);
      expect(find.text('Écouter'), findsOneWidget);
      if (track == 'english') {
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      }
      if (track == 'arabic-moroccan' || track == 'russian') {
        final s = c.read(appStateProvider).lab!.sounds.first;
        state.setScriptDisplay(track, ScriptDisplay.latinOnly);
        await t.pumpAndSettle();
        expect(find.text(s.reading!, findRichText: true), findsOneWidget);
        expect(find.text(s.line, findRichText: true), findsNothing);
        state.setScriptDisplay(track, ScriptDisplay.nativeOnly);
        await t.pumpAndSettle();
        expect(find.text(s.line, findRichText: true), findsOneWidget);
      }
      c.read(appRouterProvider).go('/play/accents');
      await t.pumpAndSettle();
      final options = accentsFor(track, 'fr');
      if (options.length > 1) {
        await _tap(t, find.text(options.first.fr));
        await _tap(t, find.byKey(ValueKey('accent-${options.last.locale}')));
        expect(find.text(options.last.fr), findsOneWidget);
      }
      expect(t.takeException(), isNull, reason: track);
    }
  });
}
