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
import 'package:langquest_mobile/core/learning/srs.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/adventure/encounter.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/features/adventure/beginner_lesson.dart';
import 'package:langquest_mobile/features/adventure/beginner_screen.dart';
import 'package:langquest_mobile/features/adventure/episode.dart';
import 'package:langquest_mobile/features/adventure/episode_cards.dart';
import 'package:langquest_mobile/features/adventure/story_stage.dart';
import 'package:langquest_mobile/features/adventure/story_widgets.dart';
import 'package:langquest_mobile/features/adventure/mission_story.dart';
import 'package:langquest_mobile/core/backend/narrator.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/features/onboarding/arrival_screen.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'recording_fakes.dart';
import 'support.dart';
import 'word_steps.dart';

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

  test('the controls are taught once per course and remain labelled in classic', () async {
    const expert = Journey(level: StartingLevel.expert, goal: Goal.people);
    final completed = expert.visit('episode/russian_greet_and_introduce');
    for (final adventure in [true, false]) {
      final c = await testContainer(adventure: adventure);
      addTearDown(c.dispose);
      final save = c.read(appStateProvider.notifier);
      save.enroll('russian', 'fr');
      save.setJourney(expert.visit('self/hello'));
      expect(c.read(appStateProvider).useLessonIcons, isFalse);
      save.setJourney(completed);
      expect(c.read(appStateProvider).useLessonIcons, adventure);
      save.enroll('lingala', 'fr');
      expect(c.read(appStateProvider).useLessonIcons, isFalse);
      save.switchCourse('russian|fr');
      expect(c.read(appStateProvider).useLessonIcons, adventure);
    }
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
          const starter = ['cafe_order_drink', 'greet_and_introduce', 'ask_directions'];
          if (j.isBeginner) {
            expect(missions.first.blueprintKey, starter[goal.index]);
            expect(missions.take(3).map((m) => m.blueprintKey), unorderedEquals(starter), reason: '$track $goal');
          } else {
            expect(missions.take(6).map((m) => m.blueprintKey), containsAll(starter));
          }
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

  test('French story openings use short narration assets and the full scenes preserve every speaker in order', () {
    final l = narrationWords('fr')!;
    int clips = 0, scripts = 0;
    for (final track in tracks) {
      final course = testBundle.course(track, 'fr')!;
      for (final mission in course.missions) {
        final plan = buildLearnPlan(mission: mission, track: course.track, source: 'fr', character: testBundle.characterOf(mission));
        final story = MissionStory.of(plan, l, basics: false, guided: true);
        expect(story.setting, isNotEmpty);
        if (story.clip case final clip?) {
          expect(File(clip).lengthSync(), greaterThan(1000));
          expect(story.setting, isNot(contains(' : ')));
          clips++;
        }
        final long = Episode.of(plan, complete: true);
        if (long == null || long.visit != null) continue;
        final transcript = long.transcript(plan, [for (final turn in long.turns) (line: turn.model, mode: ReplyMode.model)]);
        expect(transcript.map((s) => s.expression.id), plan.sceneLines.map((s) => s.expression.id), reason: mission.key);
        scripts++;
      }
    }
    expect(clips, 37);
    expect(scripts, greaterThan(100));
  });

  test('the same two basics lead to different goals, without awarding mission credit', () {
    for (final track in testBundle.tracks) {
      for (final source in ['fr', 'en']) {
        final course = testBundle.course(track.id, source);
        if (course == null || course.missions.isEmpty) continue;
        final basics = BeginnerLesson.foundations(course)!;
        expect(basics.steps.map((s) => s.task), [BeginnerTask.hello, BeginnerTask.thanks, BeginnerTask.recognize]);
        expect(basics.steps.last.model, basics.steps.first.model);
        for (final step in basics.steps.take(2)) {
          expect(step.model.meaningIn(source)?.meaning, isNotEmpty, reason: track.id);
          if (BeginnerLesson.assetOf(step.model) case final asset?) expect(File(asset).lengthSync(), greaterThan(1000));
          if (tracks.contains(track.id)) expect(step.model.text.split(' ').length, lessThanOrEqualTo(2));
        }
        for (final goal in Goal.values) {
          var beginner = path.preferences(StartingLevel.beginner, goal, 10);
          expect(beginner.needsBasics, isTrue);
          final first = beginner.itinerary(course).first;
          final plan = buildLearnPlan(mission: first, track: course.track, source: source, character: testBundle.characterOf(first));
          final lesson = BeginnerLesson.of(plan)!;
          expect(lesson.steps.first.cue, isNull);
          if (tracks.contains(track.id)) {
            if (goal == Goal.people) expect(lesson.steps.first.model.slotId, 'my_name', reason: track.id);
            if (goal == Goal.travel) expect(lesson.steps.first.model.slotId, 'excuse_me', reason: track.id);
          }
          for (final i in [0, 1, 2]) {
            expect(basics.resume(beginner), i);
            beginner = Journey.fromJson(basics.finishStep(beginner, i).toJson());
          }
          expect(beginner.needsBasics, isFalse);
          expect(beginner.episodesPractised, 0);
          expect(beginner.independent, isEmpty);
          final some = beginner.preferences(StartingLevel.basics, goal, 10);
          expect(some.showModel, isTrue);
          expect(some.guidedOpening(first), isFalse);
          final chat = some.preferences(StartingLevel.conversational, goal, 10);
          expect(chat.showModel, isFalse);
          expect(chat.directConversation, isFalse);
          final expert = chat.preferences(StartingLevel.expert, goal, 10);
          expect(expert.directConversation, isTrue);
          expect(expert.preferences(StartingLevel.beginner, goal, 10).needsBasics, isFalse);
        }
      }
    }
  });

  testWidgets('new-v welcome is one button; the three speaker forms are offered with the first name and the choice is saved', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(await testApp(adventure: true));
    await frames(t);
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    expect(find.text('Choisir un cours').hitTestable(), findsOneWidget);
    for (final label in ['Féminin', 'Masculin', 'Par défaut']) {
      expect(find.text(label), findsNothing, reason: '$label is asked with the first name, not on the first screen');
    }
    // The course is chosen: the name step asks the form too.
    c.read(appStateProvider.notifier).enroll('russian', 'fr');
    c.read(appRouterProvider).go(arrivalRoute(state: c.read(appStateProvider), firstRun: true, next: '/'));
    await frames(t);
    expect(find.byType(ArrivalScreen), findsOneWidget);
    for (final label in ['Féminin', 'Masculin', 'Par défaut']) {
      expect(find.text(label).hitTestable(), findsOneWidget, reason: label);
    }
    await t.tap(find.text('Féminin'));
    await frames(t);
    expect(c.read(appStateProvider).learner.speakerForm.name, 'feminine');
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.android}));

  testWidgets('a new beginner practises hello and thanks, can retry and reaches the selected scene', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          clipPlayerFactoryProvider.overrideWithValue(() => FakeClipPlayer(instant: true)),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr');
    final router = c.read(appRouterProvider);
    router.go('/');
    await frames(t);
    Future<void> tap(String label) async {
      await t.tap(find.text(label).last);
      await frames(t);
    }

    await tap('Suivant');
    await tap('Commencer par les bases');
    expect(find.byType(StoryOpening), findsOneWidget);
    expect(find.textContaining('Midi, sur une terrasse'), findsOneWidget);
    expect(find.textContaining('taille,'), findsNothing);
    expect(find.textContaining('Un bonjour en arrivant'), findsOneWidget);
    expect(find.byType(RecordTake), findsNothing);
    await tap('Entrer dans la scène');
    await completeWords(t, 'foundations');
    expect(find.textContaining('Dobryy'), findsOneWidget);
    expect(find.textContaining('Kapuchino'), findsNothing);
    await tap('Sans micro');
    expect(find.text('Bien joué !'), findsOneWidget);
    expect(find.textContaining('plus grande que la table'), findsOneWidget);
    router.go('/');
    await frames(t);
    // Left half-way: Home's one button continues, and Melo asks the same.
    expect(find.text('LES BASES'), findsOneWidget);
    expect(find.text('On continue ?'), findsOneWidget);
    await tap('Continuer');
    expect(find.text('Spasibo!'), findsOneWidget);
    // The first lesson names every control: the two voices, and the three ways to answer in one row.
    for (final label in ['Réécouter', 'Lentement', 'Écrire', 'Maintenir pour parler', 'Sans micro']) {
      expect(find.text(label), findsOneWidget);
    }
    await tap('Sans micro');
    await tap('Suivant');
    await tap('Merci !');
    expect(find.text('On le dit en arrivant.'), findsOneWidget);
    expect(c.read(appStateProvider).learner.journey!.needsBasics, isTrue);
    await tap('Bonjour !');
    final learner = c.read(appStateProvider).learner;
    expect(learner.journey!.needsBasics, isFalse);
    expect(learner.journey!.episodesPractised, 0);
    // The basics count: a step's XP (so the day is active), and both phrases come back in review. Said with the
    // model in view, they start as still being learned. No mission is completed by it.
    expect(learner.xpByDay.values, [XpAmounts.stepCompleted]);
    final basics = c.read(appStateProvider).progress;
    expect(basics.cards.keys, hasLength(2));
    expect(basics.cards.keys, contains('beginner/russian-thanks'));
    expect(basics.cards.values.map((card) => card.state), everyElement(CardState.learning));
    expect(basics.stops, isEmpty);
    // The last screen says so, in chips, shows both phrases again and names the episode that comes next.
    expect(find.text('+5 XP'), findsOneWidget);
    expect(find.text('+2 phrases'), findsOneWidget);
    expect(find.text('1 jour'), findsOneWidget);
    expect(find.textContaining('Dobryy'), findsOneWidget);
    expect(find.text('Spasibo!'), findsOneWidget);
    expect(find.bySemanticsLabel('Ensuite · Épisode 1. Commander au café'), findsOneWidget);
    expect(find.byTooltip('Revoir les bases'), findsOneWidget);
    await tap('Continuer');
    await completeWords(t, 'cafe_order_drink');
    // Past the first lesson the two voices are icons; the three ways to answer keep their word.
    for (final label in ['Réécouter', 'Lentement']) {
      expect(find.text(label), findsNothing);
      expect(find.byTooltip(label), findsOneWidget);
    }
    for (final label in ['Écrire', 'Maintenir pour parler', 'Sans micro']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Écrire plutôt'), findsOneWidget);
    expect(find.byTooltip('Je l’ai dit sans micro'), findsOneWidget);
    expect(find.text('Kapuchino'), findsOneWidget);
    expect(find.textContaining('pozhaluysta'), findsNothing);
  });

  test('each priority café begins with an isolated recording and one short reply before the question', () {
    for (final track in tracks) {
      final course = testBundle.course(track, 'fr')!;
      final first = path.itinerary(course).first;
      expect(first.blueprintKey, 'cafe_order_drink');
      expect(path.guidedOpening(first), isTrue);
      for (final level in StartingLevel.values.skip(1)) {
        expect(path.preferences(level, Goal.everyday, 10).guidedOpening(first), isFalse);
      }
      for (final mission in [first, course.missions.firstWhere((m) => m.blueprintKey == 'market_ask_price')]) {
        final plan = buildLearnPlan(mission: mission, track: course.track, source: course.source, character: testBundle.characterOf(mission));
        final lesson = BeginnerLesson.of(plan)!;
        final steps = lesson.steps;
        expect(steps.first.cue, isNull);
        if (mission == first) {
          expect(steps.first.task, BeginnerTask.word);
          expect(steps.first.model.text.split(' ').length, lessThanOrEqualTo(2));
          expect(steps[1].cue, isNull);
          expect(steps[1].model.text, steps.last.model.text);
          expect(steps.last.cue?.byLearner, isFalse);
          expect(steps.last.reply, isNull);
        } else {
          expect(steps.last.reply?.slotId, 'price', reason: track);
        }
        var journey = path;
        for (final (index, step) in steps.indexed) {
          expect(lesson.resume(journey), index);
          if (BeginnerLesson.assetOf(step.model) case final asset?) {
            expect(File(asset).lengthSync(), greaterThan(1000));
            expect(step.model.meaningIn('fr')?.meaning, isNotEmpty);
            expect(step.model.meaningIn('en')?.meaning, isNotEmpty);
          }
          journey = Journey.fromJson(lesson.finishStep(journey, index).toJson());
          expect(journey.visits.contains('episode/${mission.key}'), index == steps.length - 1);
          expect(journey.independent, isEmpty);
        }
        expect(lesson.resume(journey), 0);
      }
    }
  });

  testWidgets('Je débute starts with one word, keeps tea on resume, then offers a guided turn without a size question', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final players = <FakeClipPlayer>[];
    final checker = FakeChecker([const SpeechVerdict(SpeechVerdictKind.understood, heard: 'Чай!')]);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
          speechCheckerProvider.overrideWithValue(checker),
          clipPlayerFactoryProvider.overrideWithValue(() {
            final player = FakeClipPlayer(instant: true);
            players.add(player);
            return player;
          }),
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
    final router = c.read(appRouterProvider);
    router.go('/episode/$key');
    await frames(t);
    expect(find.byType(StoryOpening), findsOneWidget);
    expect(players.expand((p) => p.played).single, endsWith('story/russian-cafe_order_drink.mp3'));
    await t.tap(find.text('Entrer dans la scène'));
    await frames(t);
    await completeWords(t, 'cafe_order_drink');
    expect(find.byType(BeginnerScreen), findsOneWidget);
    expect(find.text('Kapuchino'), findsOneWidget);
    expect(find.textContaining('pozhaluysta'), findsNothing);
    expect(find.textContaining('Dobryy'), findsNothing);
    final audio = players.expand((p) => p.played);
    expect(audio.last, endsWith('russian-word.mp3'));
    await t.tap(find.text('Essayer le thé'));
    await frames(t);
    expect(audio.last, endsWith('russian-tea-word.mp3'));
    expect(find.text('Chay'), findsOneWidget);
    final gesture = await t.startGesture(t.getCenter(find.byKey(const ValueKey('round-microphone'))));
    await frames(t);
    expect(find.text('Relâchez pour envoyer'), findsOneWidget);
    expect(find.text('Suivant'), findsNothing);
    expect(checker.checked, isEmpty);
    await gesture.up();
    await frames(t);
    expect(find.text('Envoyer'), findsNothing);
    expect(checker.checked.single.$2.excerpt, 'Чай');
    expect(checker.checked.single.$2.missionKey, isNull);
    expect(find.text('Compris !'), findsOneWidget);
    expect(find.text('Suivant'), findsOneWidget);
    expect(find.byTooltip('Répéter encore'), findsOneWidget);
    router.go('/');
    await frames(t);
    router.go('/episode/$key');
    await frames(t);
    expect(find.text('Chay, pozhaluysta.'), findsOneWidget);
    expect(find.textContaining('Dobryy'), findsNothing);
    await t.tap(find.text('Sans micro'));
    await frames(t);
    await t.tap(find.text('Suivant'));
    await frames(t);
    expect(find.textContaining('Dobryy'), findsOneWidget);
    expect(find.text('Chay, pozhaluysta.'), findsOneWidget);
    await t.tap(find.text('Sans micro'));
    await frames(t);
    expect(find.textContaining("bol'shoy"), findsNothing);
    expect(find.text('Votre boisson est prête !'), findsOneWidget);
    expect(find.textContaining('sur la soucoupe'), findsOneWidget);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
    // The guided café is a finished episode: its XP, and the word and the order in review. Not the mission.
    final cafe = c.read(appStateProvider);
    expect(cafe.learner.xpTotal, XpAmounts.episodeCompleted);
    expect(cafe.progress.cards.keys, containsAll(['beginner/russian-tea-word', 'beginner/russian-tea-order']));
    expect(cafe.progress.isMissionCompleted(key), isFalse);
    expect(find.text('+15 XP'), findsOneWidget);
    expect(find.text('+2 phrases'), findsOneWidget);
    // The end screen has two buttons: go on to the whole conversation with the same person, or say the order again
    // from memory.
    expect(find.text('Conversation avec Dima'), findsOneWidget);
    expect(find.byTooltip('Essayer de mémoire'), findsOneWidget);
    expect(find.byTooltip('Rejouer cet épisode'), findsNothing);
    await t.tap(find.text('Continuer'));
    await frames(t);
    expect(find.byType(BeginnerScreen), findsNothing);
    await completeWords(t, 'cafe_order_drink/full');
    expect(find.textContaining('Dobryy'), findsOneWidget);
  });

  testWidgets('a beginner who already visited can find the easier café from the pathway', (t) async {
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(path.visit('episode/russian_cafe_order_drink'));
    c.read(appRouterProvider).go('/');
    await frames(t);
    // Home keeps to the next thing to do. The café already visited is one tap away, in the pathway: it is played
    // again step by step.
    await t.tap(find.byKey(const ValueKey('home-path')));
    await frames(t);
    expect(find.bySemanticsLabel('Rejouer : Commander au café'), findsOneWidget);
    await t.tap(find.text('Commander au café'));
    await frames(t);
    expect(find.byKey(const ValueKey('again-ear')), findsNothing);
    await t.tap(find.byKey(const ValueKey('again-scene')));
    await frames(t);
    await t.tap(find.text('Entrer dans la scène'));
    await frames(t);
    expect(find.text('Kapuchino'), findsOneWidget);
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
      ..setJourney(path.visit('first/foundations/done'));
    const key = 'russian_cafe_order_drink';
    c.read(appRouterProvider).go('/episode/$key?full=1');
    await frames(t);
    expect(find.byType(StoryStage), findsOneWidget);
    await t.tap(find.text('Entrer dans la scène'));
    await frames(t);
    await t.tap(find.text('Passer'));
    await frames(t);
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
    await t.tap(find.byTooltip('Écrire plutôt'));
    await frames(t);
    await t.enterText(find.byType(TextField), 'Mozhno chyornyy chay, pozhaluysta?');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await frames(t);
    expect(find.text("Vam malen'kiy ili bol'shoy?"), findsOneWidget);
    // The three ways to answer stand in one row, each with its word.
    for (final label in ['Écrire', 'Maintenir pour parler', 'Réponses']) {
      expect(find.text(label), findsOneWidget);
    }
    await t.tap(find.byTooltip('Afficher les réponses'));
    await frames(t);
    await t.tap(find.text('S’entraîner en silence').last);
    await frames(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    final state = c.read(appStateProvider);
    expect(state.learner.journey!.independent, isEmpty);
    expect(state.learner.journey!.visits, contains('episode/$key'));
    expect(state.progress.isMissionCompleted(key), isFalse);
    // An episode earns its own XP and puts the order, a line of the course, in review. The cup size is improvised
    // for this visit: it has no recording to come back to, so it gets no card.
    expect(state.learner.xpByDay.values, [XpAmounts.episodeCompleted]);
    expect(state.progress.cards.keys.single, 'russian_ch1:$key:request_drink_variant_7');
    expect(state.progress.cards.values.single.state, CardState.learning);
    expect(find.text('+15 XP'), findsOneWidget);
    expect(find.text('+1 phrase'), findsOneWidget);
    expect(find.textContaining('À suivre'), findsNothing);
    // The purple button just says Continue: the card above it names the episode that comes next.
    expect(find.bySemanticsLabel('Ensuite · Épisode 2. Faire connaissance'), findsOneWidget);
    await t.tap(find.text('Continuer'));
    await frames(t);
    expect(find.text('Faire connaissance'), findsOneWidget);
    expect(find.byType(StoryOpening), findsOneWidget);
    expect(find.textContaining('Olga'), findsWidgets);
    Future<void> tap(String label) async {
      final target = find.text(label).last;
      await t.ensureVisible(target);
      await t.tap(target);
      await frames(t);
    }

    const spoken = 'Sans micro';
    for (final action in ['Entrer dans la scène', 'Passer', spoken, 'Suivant', spoken]) {
      await tap(action);
    }
    // After a short scene comes the whole conversation with the same person, before the next place.
    expect(find.bySemanticsLabel('Ensuite. Conversation avec Olga'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Ensuite · Épisode')), findsNothing);
    expect(t.takeException(), isNull);
    // Once that conversation is held (and the next one too), the purple button leads from place to place.
    final held = c.read(appStateProvider).learner.journey!.visit('talk/russian_greet_and_introduce').visit('talk/russian_ask_directions');
    c.read(appStateProvider.notifier).setJourney(held);
    await frames(t);
    expect(find.bySemanticsLabel(RegExp('^Ensuite · Épisode 3')), findsOneWidget);
    for (final action in ['Continuer', 'Entrer dans la scène', 'Passer', spoken, 'Suivant', spoken, 'Suivant', spoken]) {
      await tap(action);
    }
    expect(find.text('Voir mon bilan'), findsNothing);
    expect(find.textContaining('À suivre'), findsNothing);
    expect(find.bySemanticsLabel('Ensuite · Épisode 4. Au marché'), findsOneWidget);
    await tap('Continuer');
    expect(find.text('Au marché'), findsOneWidget);
    expect(find.byType(StoryOpening), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a narrated Russian introduction runs through the entire conversation and the goodbye', (t) async {
    final players = <FakeClipPlayer>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
          clipPlayerFactoryProvider.overrideWithValue(() {
            final player = FakeClipPlayer();
            players.add(player);
            return player;
          }),
        ],
        child: const LangQuestApp(),
      ),
    );
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr')
      ..setJourney(const Journey(level: StartingLevel.expert, goal: Goal.people));
    const key = 'russian_greet_and_introduce';
    final course = testBundle.course('russian', 'fr')!;
    final mission = course.missions.firstWhere((m) => m.key == key);
    final plan = buildLearnPlan(mission: mission, track: course.track, source: 'fr', character: testBundle.characterOf(mission));
    final episode = Episode.of(plan, complete: true)!;
    c.read(appRouterProvider).go('/episode/$key');
    await frames(t);
    final narration = players.singleWhere((p) => p.played.any((p) => p.endsWith('russian-greet_and_introduce.mp3')));
    expect(narration.playing, isTrue);
    // One button holds the sound: a switch for all of it, and one for the background of the place.
    Future<void> sheet(Future<void> Function() inside) async {
      await t.tap(find.byTooltip('Son'));
      await frames(t);
      await inside();
      await t.tapAt(const Offset(12, 12));
      await frames(t);
      expect(find.byKey(const ValueKey('story-sound')), findsNothing);
    }

    bool on(String key) => t.widget<SwitchListTile>(find.byKey(ValueKey(key))).value;
    await sheet(() async {
      expect(find.text('Son de l’épisode'), findsOneWidget);
      expect(on('story-sound'), isTrue);
      expect(on('story-ambience'), isTrue);
      await t.tap(find.byKey(const ValueKey('story-ambience')));
      await frames(t);
      expect(c.read(appStateProvider).learner.placeSounds, isFalse);
      expect(on('story-ambience'), isFalse);
    });
    await t.tap(find.byTooltip('Arrêter le récit'));
    await frames(t);
    expect(narration.playing, isFalse);
    await t.tap(find.byTooltip('Réécouter le récit'));
    await frames(t);
    expect(narration.playing, isTrue);
    await sheet(() async {
      await t.tap(find.byKey(const ValueKey('story-sound')));
      await frames(t);
      expect(on('story-sound'), isFalse);
      // With the sound off there is no background to choose.
      expect(find.byKey(const ValueKey('story-ambience')), findsNothing);
    });
    await t.tap(find.text('Entrer dans la scène'));
    await frames(t);
    expect(narration.playing, isFalse);
    // The scene opens muted, as it was left.
    await sheet(() async => expect(on('story-sound'), isFalse));
    expect(episode.turns.length, greaterThan(4));
    for (final turn in episode.turns) {
      for (final cue in turn.cues) {
        expect(find.text(cue.romanization ?? cue.text), findsOneWidget, reason: cue.key);
      }
      await t.tap(find.byTooltip('Afficher les réponses'));
      await frames(t);
      await t.tap(find.text('S’entraîner en silence').last);
      await frames(t);
    }
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(find.text(plan.shortMeaningOf(episode.farewell.last)), findsOneWidget);
    // The goodbye is a bubble with its voice; the whole exchange is behind the square button.
    expect(find.byType(HeardBubble), findsOneWidget);
    await t.tap(find.byTooltip('Rejouer cet épisode'));
    await frames(t);
    expect(find.text('Réessayer sans indice'), findsOneWidget);
    await t.tap(find.text('Revoir l’échange'));
    await frames(t);
    expect(find.text('Voir le dialogue'), findsOneWidget);
    expect(c.read(appStateProvider).learner.journey!.independent, isEmpty);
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

  testWidgets('French role-play on a small phone sends on release and counts only checked replies', (t) async {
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
    await t.tap(find.text('Passer'));
    await frames(t);
    final gesture = await t.startGesture(t.getCenter(find.text('Maintenir pour parler')));
    await frames(t);
    expect(checker.checked, isEmpty);
    await gesture.up();
    await frames(t);
    expect(find.text('Envoyer'), findsNothing);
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
    await completeWords(t, 'cafe_order_drink');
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
    await completeWords(t, 'cafe_order_drink/full');
    expect(find.text('Une nouvelle expression'), findsOneWidget);
    await t.tap(find.text('Vérifier le sens'));
    await frames(t);
    await t.tap(find.text('Bonjour !'));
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
    await t.tap(find.text('Passer'));
    await frames(t);
    final gesture = await t.startGesture(t.getCenter(find.text('Maintenir pour parler')));
    await frames(t);
    await gesture.up();
    await frames(t);
    expect(find.text('Valider'), findsNothing);
    expect(find.text('Envoyer'), findsNothing);
    await t.tap(find.text('À retravailler'));
    await frames(t);
    final value = c.read(appStateProvider).learner.journey!;
    expect(value.independent, isEmpty);
    expect(value.support, hasLength(1));
  });
}
