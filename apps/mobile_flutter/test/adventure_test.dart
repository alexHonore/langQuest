@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/content/content_source.dart';
import 'package:langquest_mobile/core/content/script_display.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/adventure/encounter.dart';
import 'package:langquest_mobile/features/adventure/episode.dart';
import 'package:langquest_mobile/features/adventure/episode_cards.dart';
import 'package:langquest_mobile/features/adventure/story_stage.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'recording_fakes.dart';
import 'support.dart';

const tracks = ['russian', 'lingala', 'swahili', 'arabic-moroccan', 'chinese-simplified', 'spanish-latin-american', 'spanish-spain'];
const path = Journey(level: StartingLevel.beginner, goal: Goal.everyday);

Future<void> frames(WidgetTester t) async {
  for (var i = 0; i < 11; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('new-v keeps learning data and activity separate from the original version', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final classic = LearnerStore(prefs);
    await classic.save(const LearnerState(firstName: 'Anna', uiLanguage: 'en'));
    final trial = LearnerStore(prefs, adventure: true);
    expect(trial.load().uiLanguage, 'fr');
    expect(trial.load().scriptFor('russian'), ScriptDisplay.latinFirst);
    expect(trial.load().firstName, isNull);
    await trial.save(trial.load().copyWith(firstName: 'Pat'));
    await trial.writeHistory('test', 'my-history');
    expect(trial.load().firstName, 'Pat');
    expect(classic.readHistory('test'), isNull);
    await trial.clear();
    expect(classic.load().firstName, 'Anna');
    expect(classic.load().scriptFor('russian'), ScriptDisplay.nativeFirst);
    expect(classic.load().adventure, isFalse);
  });

  test('each level and goal has a path, every stop remains accessible, no level awards XP', () async {
    final c = await testContainer(adventure: true);
    addTearDown(c.dispose);
    final save = c.read(appStateProvider.notifier);
    for (final track in tracks) {
      expect(save.enroll(track, 'fr'), isTrue);
      final course = c.read(appStateProvider).activeCourse!;
      expect(c.read(appStateProvider).learner.journey, isNull);
      for (final goal in Goal.values) {
        final starts = <String>{};
        for (final level in StartingLevel.values) {
          final j = Journey(level: level, goal: goal);
          save.setJourney(j);
          final state = c.read(appStateProvider);
          final missions = j.itinerary(course);
          expect(missions, unorderedEquals(course.missions));
          expect(state.nextMission(course), missions.first);
          expect(state.isUnlocked(course, missions.last.key), isTrue);
          expect(state.learner.xpByDay, isEmpty);
          starts.add(missions.first.key);
        }
        // Openings may be shared. The four levels always change help or itinerary.
        expect(starts.length, greaterThanOrEqualTo(3), reason: '$track $goal');
      }
    }
    expect(c.read(appStateProvider).learner.journeys.length, tracks.length);
  });

  test('the three choice scenes have real partner cues, two distinct replies and a clarification in each priority French course', () {
    for (final track in tracks) {
      final course = testBundle.course(track, 'fr')!;
      final visits = <Visit>[];
      for (final mission in course.missions) {
        final plan = buildLearnPlan(mission: mission, track: course.track, source: 'fr', character: testBundle.characterOf(mission));
        final scene = Encounter.of(plan);
        if (scene == null) continue;
        visits.add(scene.visit);
        expect(scene.cue.byLearner, isFalse);
        expect(scene.alternate.text, isNot(scene.first.text));
        for (final line in [scene.repeat, scene.first, scene.alternate]) {
          expect(line.byLearner, isTrue);
          expect(plan.meaningOf(line), isNotEmpty);
          if (course.track.usesRomanization) expect(line.romanization, isNotNull, reason: '$track ${line.text}');
        }
        if (scene.visit == Visit.weekend) expect(scene.followUp?.byLearner, isFalse);
      }
      expect(visits, unorderedEquals(Visit.values), reason: track);
    }
  });

  test('French episodes use the actual dialogue, authentic script forms and coherent alternatives', () {
    for (final track in tracks) {
      final course = testBundle.course(track, 'fr')!;
      for (final mission in course.missions) {
        final plan = buildLearnPlan(mission: mission, track: course.track, source: 'fr', character: testBundle.characterOf(mission));
        final scene = Episode.of(plan);
        if (plan.exchanges.isEmpty) {
          expect(scene, isNull);
          continue;
        }
        for (final turn in scene!.turns) {
          expect(turn.question?.byLearner, isNot(true));
          expect(turn.match(''), isNull);
          expect(turn.match('...'), isNull);
          for (final line in turn.replies) {
            expect(line.byLearner, isTrue);
            expect(turn.match(line.text), line, reason: line.id);
            if (line.romanization case final latin?) expect(turn.match(latin), line, reason: line.id);
            expect(plan.shortMeaningOf(line), isNotEmpty);
          }
        }
        if (mission.blueprintKey == 'cafe_order_drink') {
          expect(scene.turns, hasLength(2), reason: track);
          final order = scene.turns.first;
          expect(order.model.slotId, 'order');
          expect(scene.turns.last.question?.slotId, 'options');
          expect(scene.turns.last.other, isNotNull);
          if (const ['russian', 'chinese-simplified', 'spanish-latin-american'].contains(track)) {
            expect(order.other, isNotNull, reason: track);
          }
          for (final option in order.replies) {
            final focus = focusOf(track, option)!;
            expect(option.text, contains(focus.native));
            if (focus.latin != null) expect(option.romanization, contains(focus.latin!));
          }
        }
      }
    }
  });

  testWidgets('French episode on a short phone, from the wave to the next place, without awarding a full mission', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(path);
    const key = 'russian_cafe_order_drink';
    c.read(appRouterProvider).go('/episode/$key');
    await frames(t);
    expect(find.byType(StoryStage), findsOneWidget);
    await t.tap(find.text('Voir la réponse'));
    await frames(t);
    expect(find.byType(EpisodeModel), findsOneWidget);
    await t.tap(find.text('chyornyy chay'));
    await frames(t);
    await t.tap(find.text('Essayer avec Dima'));
    await frames(t);
    final mic = find.byKey(const ValueKey('round-microphone'));
    final size = t.getSize(mic);
    expect(size.width, size.height);
    expect(size.width, greaterThan(56));
    await t.tap(find.text('Écrire plutôt'));
    await frames(t);
    await t.enterText(find.byType(TextField), 'Mozhno chyornyy chay, pozhaluysta?');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await frames(t);
    expect(find.text("Vam malen'kiy ili bol'shoy?"), findsOneWidget);
    await t.tap(find.text('Afficher les réponses'));
    await frames(t);
    await t.tap(find.text('S’entraîner en silence').last);
    await frames(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    final state = c.read(appStateProvider);
    expect(state.learner.journey!.independent, isEmpty);
    expect(state.learner.journey!.visits, contains('episode/$key'));
    expect(state.progress.isMissionCompleted(key), isFalse);
    expect(state.learner.xpByDay, isEmpty);
    await t.tap(find.text('Continuer mon histoire'));
    await frames(t);
    expect(find.text('Au marché'), findsOneWidget);
  });

  test('a difficult answer restores guidance, even in expert mode', () {
    final course = testBundle.course('russian', 'fr')!;
    final line = course.missions.first.learnerExpressions.first;
    const expert = Journey(level: StartingLevel.expert, goal: Goal.travel);
    expect(expert.fadeHelp(course, line), isTrue);
    final saved = Journey.fromJson(expert.observe(line.id, withoutHelp: false).visit('cafe').toJson());
    expect(saved.fadeHelp(course, line), isFalse);
    expect(saved.visits, contains('cafe'));
    final improved = saved.observe(line.id, withoutHelp: true);
    expect(improved.support, isEmpty);
    expect(improved.independent, contains(line.id));
    expect(improved.fadeHelp(course, line), isTrue);
  });

  test('the Russian self-introduction resolves to the short clip with both the cached and current manifests', () {
    const old = 'lines/russian-puck-b34c162df690a4ba.mp3';
    final repairs = File('assets/audio/repairs.json').readAsStringSync();
    final root = Uri.parse('https://example.test/assets/assets/');
    final location = ContentLocation.parse('https://bucket.test/').withAudioRepairs(repairs, root);
    final voices = jsonDecode(File('assets/content/voices/russian.json').readAsStringSync());
    final current = voices['lines']['russian_ch1:russian_greet_and_introduce:my_name']['file'] as String;
    expect(location.clip('assets/audio/$old'), location.clip(current));
    expect(location.clip(current).host, 'example.test');
    final repair = jsonDecode(repairs)[old];
    expect(repair['endMs'] - repair['startMs'], inInclusiveRange(800, 2000));
    expect(File(current).lengthSync(), inInclusiveRange(5000, 20000));
    for (final file in (jsonDecode(repairs) as Map).values) {
      expect(File('assets/audio/${file["file"]}').existsSync(), isTrue);
    }
  });

  testWidgets('French role-play on a small phone, no auto-send, independent evidence only after a checked reply', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.understood)]);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
          speechCheckerProvider.overrideWithValue(checker),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    final save = c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(path);
    const key = 'russian_greet_and_introduce';
    c.read(appRouterProvider).go('/mission/$key');
    await frames(t);
    final gesture = await t.startGesture(t.getCenter(find.text('Maintenir pour parler')));
    await frames(t);
    await gesture.up();
    await frames(t);
    expect(checker.checked, isEmpty);
    expect(find.text('Refaire'), findsOneWidget);
    await t.tap(find.text('Envoyer'));
    await frames(t);
    expect(checker.checked, hasLength(1));
    await t.tap(find.text('Suivant'));
    await frames(t);
    expect(c.read(appStateProvider).learner.journey!.independent, hasLength(1));
    save.setMissionQuiet(key, true);
    await frames(t);
    expect(find.text('Afficher les réponses'), findsOneWidget);
    expect(find.text('Maintenir pour parler'), findsNothing);
  });

  testWidgets('the cafe has a real choice, a clarification and a route back to the role-play', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(path);
    const key = 'russian_cafe_order_drink';
    c.read(appRouterProvider).go('/choice/$key');
    await frames(t);
    await t.tap(find.text('Faire répéter'));
    await frames(t);
    expect(find.text('Повторите, пожалуйста.'), findsOneWidget);
    await t.tap(find.text('Un grand, s’il vous plaît.'));
    await frames(t);
    expect(find.text('Большой, пожалуйста.'), findsOneWidget);
    await t.tap(find.text('Suivant'));
    await frames(t);
    expect(find.text('Commande prête'), findsOneWidget);
    final state = c.read(appStateProvider);
    expect(state.learner.journey!.visits, containsAll(['$key/repeat', '$key/drink']));
    expect(state.progress.isMissionCompleted(key), isFalse);
    await t.tap(find.text('Essayer sans modèle'));
    await frames(t);
    expect(find.text('Afficher les réponses'), findsOneWidget);
  });

  testWidgets('offline recall allows self-review but never claims the speaker was understood', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
          speechCheckerProvider.overrideWithValue(null),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(path);
    c.read(appRouterProvider).go('/mission/russian_greet_and_introduce');
    await frames(t);
    final gesture = await t.startGesture(t.getCenter(find.text('Maintenir pour parler')));
    await frames(t);
    await gesture.up();
    await frames(t);
    expect(find.text('Valider'), findsOneWidget);
    expect(find.text('Envoyer'), findsNothing);
    await t.tap(find.text('Valider'));
    await frames(t);
    await t.tap(find.text('À retravailler'));
    await frames(t);
    final value = c.read(appStateProvider).learner.journey!;
    expect(value.independent, isEmpty);
    expect(value.support, hasLength(1));
  });
}
