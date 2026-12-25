// The simplified Adventure screens, as the learner meets them: Home with one purple action, the pathway that holds
// every replay, three ways to answer that never change place, a verdict in a few words, an end screen with what
// was earned, what was said and what comes next, a review of one card and three grades, progress as a streak
// and two numbers, and everything to play as a picture and a name.
@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/content/content_models.dart' show SpeakerForm;
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/learning/srs.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/speaking_stats.dart';
import 'package:langquest_mobile/core/theme/glass.dart';
import 'package:langquest_mobile/features/adventure/beginner_screen.dart';
import 'package:langquest_mobile/features/adventure/episode.dart';
import 'package:langquest_mobile/features/adventure/episode_cards.dart';
import 'package:langquest_mobile/features/adventure/episode_screen.dart';
import 'package:langquest_mobile/features/adventure/journey_screen.dart';
import 'package:langquest_mobile/features/adventure/pathway_screen.dart';
import 'package:langquest_mobile/features/adventure/story_next.dart';
import 'package:langquest_mobile/features/adventure/story_widgets.dart';
import 'package:langquest_mobile/features/audio/audio_screens.dart';
import 'package:langquest_mobile/features/games/abc_words.dart';
import 'package:langquest_mobile/features/games/game_pool.dart';
import 'package:langquest_mobile/features/games/games_hub_screen.dart';
import 'package:langquest_mobile/features/games/moscow/game_card.dart';
import 'package:langquest_mobile/features/learn/learn_providers.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/learn/mission_path_screen.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/features/mascot/melo_widget.dart';
import 'package:langquest_mobile/features/onboarding/arrival_screen.dart';
import 'package:langquest_mobile/features/onboarding/welcome_screen.dart';
import 'package:langquest_mobile/features/progress/progress_screen.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'recording_fakes.dart';
import 'support.dart';

const _cafe = 'russian_cafe_order_drink';
const _fresh = Journey(level: StartingLevel.beginner, goal: Goal.everyday);
final _basics = _fresh.visit('first/${Journey.basicsKey}/done');
final _played = _basics.visit('episode/$_cafe');

/// The café's short scene and its whole conversation are both behind the learner.
final _talked = _played.visit('talk/$_cafe');

const _greet = 'russian_greet_and_introduce';

/// The first two scenes of the route with their conversations held: Dima's at the café, then Olga's.
final _two = _talked.visit('episode/$_greet').visit('talk/$_greet');

const _missed = SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Чай');
const _understood = SpeechVerdict(SpeechVerdictKind.understood);

Future<void> _frames(WidgetTester t) async {
  for (var i = 0; i < 11; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The app for an Adventure learner of Russian from French, on a phone of [size].
Future<ProviderContainer> _app(
  WidgetTester t, {
  Size size = const Size(390, 844),
  Journey journey = _fresh,
  SpeechChecker? checker,
  TestClock? clock,
  List<FakeClipPlayer>? players,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: true, clock: clock),
        speechCheckerProvider.overrideWithValue(checker),
        takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
        clipPlayerFactoryProvider.overrideWithValue(() {
          final player = FakeClipPlayer(instant: true);
          players?.add(player);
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
    ..setJourney(journey);
  return c;
}

Future<void> _go(WidgetTester t, ProviderContainer c, String route) async {
  c.read(appRouterProvider).go(route);
  await _frames(t);
}

Future<void> _tap(WidgetTester t, Finder what) async {
  await t.tap(what);
  await _frames(t);
}

/// Holds the round microphone button for a moment, then lets go.
Future<void> _say(WidgetTester t) async {
  final hold = await t.startGesture(t.getCenter(find.byKey(const ValueKey('round-microphone'))));
  await _frames(t);
  await hold.up();
  await _frames(t);
}

/// Goes on to the next reply to say, through whatever stands before it, without saying it.
Future<void> _next(WidgetTester t) async {
  bool has(Finder what) => what.evaluate().isNotEmpty;
  final forward = find.byKey(const ValueKey('story-forward'));
  for (var guard = 0; guard < 12 && !has(find.byKey(const ValueKey('round-microphone'))) && !has(find.byType(EpisodeRecap)); guard++) {
    if (has(forward)) {
      await _tap(t, forward);
    } else if (has(find.text('Passer'))) {
      await _tap(t, find.text('Passer'));
    } else {
      await _tap(t, find.byType(LearnPrimaryButton).last);
    }
  }
}

/// Goes through a conversation to its end screen: says each reply, and takes whatever leads to the next one.
Future<void> _hold(WidgetTester t) async {
  bool has(Finder what) => what.evaluate().isNotEmpty;
  final forward = find.byKey(const ValueKey('story-forward'));
  for (var guard = 0; guard < 60 && !has(find.byType(EpisodeRecap)); guard++) {
    if (has(find.byKey(const ValueKey('round-microphone')))) {
      await _say(t);
    } else if (has(forward)) {
      await _tap(t, forward);
    } else if (has(find.text('Passer'))) {
      await _tap(t, find.text('Passer'));
    } else {
      await _tap(t, find.byType(LearnPrimaryButton).last);
    }
  }
}

/// Flutter's own rules: whatever can be tapped has a name a screen reader can say, and is big enough for a finger.
Future<void> _fits(WidgetTester t, String where) async {
  await expectLater(t, meetsGuideline(labeledTapTargetGuideline), reason: where);
  await expectLater(t, meetsGuideline(androidTapTargetGuideline), reason: where);
  expect(t.takeException(), isNull, reason: where);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Home is a greeting, one purple button and the pathway, with or without the mascot', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t);
    final app = c.read(appStateProvider.notifier);
    await _go(t, c, '/');
    final main = find.byKey(const ValueKey('home-continue'));

    // Before the first lesson: one thing to do, and nothing to review yet.
    expect(find.text('Bonjour !'), findsOneWidget);
    expect(find.text('On commence ?'), findsOneWidget);
    expect(find.bySemanticsLabel('Commencer : Bonjour et merci'), findsOneWidget);
    expect(find.byType(TactileButton), findsOneWidget);
    expect(find.byKey(const ValueKey('home-revise')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Parcours\. Aucun épisode joué sur \d+$')), findsOneWidget);
    await _fits(t, 'Home, before the first lesson');

    // A first name and a first episode: the greeting and the button follow, the screen stays the same.
    app
      ..setFirstName('Camille')
      ..setJourney(_played);
    await _frames(t);
    expect(find.text('Bonjour Camille !'), findsOneWidget);
    expect(find.text('On continue ?'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Continuer : .+')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Parcours\. 1 épisode joué sur \d+$')), findsOneWidget);
    expect(find.byType(TactileButton), findsOneWidget);

    // Without the mascot Home starts at the episode. The button keeps its size.
    final size = t.getSize(main);
    app.setMascot(false);
    await _frames(t);
    expect(find.byType(MeloWidget), findsNothing);
    expect(find.byKey(const ValueKey('home-greeting')), findsNothing);
    expect(t.getSize(main).height, size.height);
    await _fits(t, 'Home, without the mascot');

    // A small phone still shows the button and the pathway without scrolling.
    app.setMascot(true);
    t.view.physicalSize = const Size(320, 568);
    await _frames(t);
    expect(main.hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('home-path')).hitTestable(), findsOneWidget);
    await _fits(t, 'Home, 320 wide');
    semantics.dispose();
  });

  testWidgets('Home on a narrow phone: the review and pathway tiles share a row and keep their names whole', (t) async {
    final semantics = t.ensureSemantics();
    final clock = TestClock();
    final c = await _app(t, size: const Size(320, 568), journey: _played, clock: clock);
    final app = c.read(appStateProvider.notifier)..setFirstName('Camille');
    await _go(t, c, '/');
    final mission = c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe);
    app.completeEpisode(_cafe, {for (final e in mission.learnerExpressions.take(2)) e.id: ReviewRating.hard});
    await _frames(t);
    // Ten minutes on, what needed its model is due: the review tile joins the pathway tile.
    clock.advance(const Duration(minutes: 12));
    await t.pump(const Duration(minutes: 12));
    await _frames(t);
    final revise = find.byKey(const ValueKey('home-revise'));
    final path = find.byKey(const ValueKey('home-path'));

    Future<void> whole(String when) async {
      for (final size in const [Size(320, 568), Size(360, 640), Size(375, 667)]) {
        t.view.physicalSize = size;
        await _frames(t);
        expect(find.byKey(const ValueKey('home-continue')).hitTestable(), findsOneWidget, reason: '$when, $size');
        for (final tile in [revise, path]) {
          expect(tile.hitTestable(), findsOneWidget, reason: '$when, $size');
          final box = t.getRect(tile);
          for (final text in find.descendant(of: tile, matching: find.byType(Text)).evaluate()) {
            final paragraph = text.renderObject! as RenderParagraph;
            final words = (text.widget as Text).data;
            expect(paragraph.didExceedMaxLines, isFalse, reason: '$when, $size: $words');
            // Drawn inside its tile, and never shrunk past reading.
            final drawn = MatrixUtils.transformRect(paragraph.getTransformTo(null), Offset.zero & paragraph.size);
            expect(box.contains(drawn.topLeft) && box.contains(drawn.bottomRight), isTrue, reason: '$when, $size: $words');
            expect(drawn.width / paragraph.size.width, greaterThan(.8), reason: '$when, $size: $words');
          }
        }
        expect(t.takeException(), isNull, reason: '$when, $size');
      }
    }

    await whole('phrases due');
    expect(find.bySemanticsLabel('Réviser. 2 à revoir'), findsOneWidget);

    // A played scene with a phrase that needed help: the pathway tile carries its longest line.
    app.setJourney(Journey(level: StartingLevel.beginner, goal: Goal.everyday, visits: _played.visits, support: {mission.expressions.first.id}));
    await _frames(t);
    expect(find.bySemanticsLabel(RegExp(r'^Parcours\. \d+ à reprendre\. ')), findsOneWidget);
    await whole('a scene to say again');

    app.setUiLanguage('en');
    await _frames(t);
    expect(find.bySemanticsLabel(RegExp(r'^Pathway\. \d+ to say again\. ')), findsOneWidget);
    await whole('in English');

    t.view.physicalSize = const Size(320, 568);
    await _frames(t);
    await _fits(t, 'Home, 320 wide, two tiles');
    semantics.dispose();
  });

  testWidgets('the pathway names each episode once and holds every way to play one again', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _talked);
    await _go(t, c, '/missions');
    expect(find.byType(PathwayScreen), findsOneWidget);
    expect(find.byTooltip('Retour à l’accueil'), findsOneWidget);
    expect(find.byKey(const ValueKey('path-basics')), findsOneWidget);
    expect(find.bySemanticsLabel('Rejouer : Commander au café'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Continuer : .+')), findsOneWidget);
    await _fits(t, 'pathway');

    // An episode already played is not replayed at once: the learner picks how. The conversation is the one of the
    // route, with the same person, in the same player.
    await _tap(t, find.text('Commander au café'));
    expect(find.text('Rejouer la scène'), findsOneWidget);
    expect(find.text('Conversation avec Dima'), findsOneWidget);
    expect(find.text('Conversation complète'), findsNothing);
    expect(find.byType(StoryWay), findsNWidgets(2));
    await _fits(t, 'pathway, the ways to replay');
    await _tap(t, find.byKey(const ValueKey('again-talk')));
    expect(find.byType(PathwayScreen), findsNothing);
    expect(find.byType(EpisodeScreen), findsOneWidget);
    expect(find.byType(BeginnerScreen), findsNothing);
    // Held before, it starts in the dialogue: the first reply is asked at once.
    expect(find.text('Entrer dans la scène'), findsNothing);
    expect(find.byKey(const ValueKey('reply-goal')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an independent speaker, whose scene already is the conversation, keeps the lesson stop by stop', (t) async {
    const weekend = 'russian_make_weekend_plans';
    final c = await _app(t, journey: const Journey(level: StartingLevel.conversational, goal: Goal.everyday).visit('episode/$weekend'));
    await _go(t, c, '/missions');
    await _tap(t, find.byKey(const ValueKey('path-$weekend')));
    expect(find.byKey(const ValueKey('again-talk')), findsNothing);
    expect(find.text('Conversation complète'), findsOneWidget);
    await _tap(t, find.byKey(const ValueKey('again-whole')));
    expect(find.byType(PathwayScreen), findsNothing);
    expect(find.byType(MissionPathScreen), findsOneWidget);
  });

  testWidgets('three ways to answer in one row: they keep their place before, during and after a take', (t) async {
    final semantics = t.ensureSemantics();
    final checker = FakeChecker([_missed, null]);
    final c = await _app(t, journey: _basics, checker: checker);
    await _go(t, c, '/episode/$_cafe');
    await _tap(t, find.text('Entrer dans la scène'));
    await _tap(t, find.text('Passer'));
    final mic = find.byKey(const ValueKey('round-microphone'));
    Finder side(String hint) => find.byTooltip(hint).hitTestable();
    StorySideButton button(String label) => t.widget<StorySideButton>(find.widgetWithText(StorySideButton, label));

    // Write on the left, the microphone in the middle, "without the microphone" on the right, each with its word.
    final at = t.getCenter(mic);
    expect(t.getCenter(side('Écrire plutôt')).dx, lessThan(at.dx));
    expect(t.getCenter(side('Je l’ai dit sans micro')).dx, greaterThan(at.dx));
    for (final label in ['Écrire', 'Maintenir pour parler', 'Sans micro']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('story-forward')), findsNothing);
    await _fits(t, 'the speaking step');

    // While the button is held the two others step aside, and it does not move under the finger.
    final hold = await t.startGesture(at);
    await _frames(t);
    expect(find.text('Relâchez pour envoyer'), findsOneWidget);
    expect(t.getCenter(mic), at);
    expect(side('Écrire plutôt'), findsNothing);
    expect(side('Je l’ai dit sans micro'), findsNothing);
    await hold.up();
    await _frames(t);

    // Not understood: what was heard, and the same row to say it again. Skipping is the quiet button.
    expect(find.text('Pas tout à fait'), findsOneWidget);
    expect(find.textContaining('« Чай »'), findsOneWidget);
    expect(find.text('Refaire'), findsNothing);
    expect(t.getCenter(mic), at);
    expect(side('Écrire plutôt'), findsOneWidget);
    expect(side('Continuer sans validation'), findsOneWidget);
    expect(button('Passer').primary, isFalse);
    await _fits(t, 'after a take that was not understood');

    // A check that could not be made: going on is as good as saying it again, so the way forward turns purple.
    // The button that was pressed is the one that sees the release, although the verdict above it has gone.
    await _say(t);
    expect(checker.checked, hasLength(2));
    expect(find.text('Impossible de vérifier cette prise.'), findsOneWidget);
    expect(find.text('Renvoyer'), findsOneWidget);
    expect(t.getCenter(mic), at);
    expect(button('Suivant').primary, isTrue);
    await _fits(t, 'after a take nobody could check');

    // Going on does not claim that anything was understood.
    await _tap(t, find.widgetWithText(StorySideButton, 'Suivant'));
    expect(find.text('Entraînement sans vérification'), findsOneWidget);
    expect(find.text('Compris !'), findsNothing);
    expect(find.text('Bien joué !'), findsNothing);
    expect(find.byKey(const ValueKey('story-forward')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the verdict is Melo and a few words, the two buttons stay put until the end of the episode', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _basics, checker: FakeChecker(List.filled(4, _understood, growable: true)));
    await _go(t, c, '/episode/$_cafe');
    await _tap(t, find.text('Entrer dans la scène'));
    await _tap(t, find.text('Passer'));
    final forward = find.byKey(const ValueKey('story-forward'));
    final back = find.byKey(const ValueKey('story-back'));

    // Understood: Melo says so, the purple button goes on, the square one says the line again.
    await _say(t);
    expect(find.descendant(of: find.byType(MeloSays), matching: find.text('Compris !')), findsOneWidget);
    expect(find.descendant(of: find.byType(MeloSays), matching: find.byType(MeloWidget)), findsOneWidget);
    expect(find.descendant(of: forward, matching: find.text('Suivant')), findsOneWidget);
    expect(find.byTooltip('Répéter encore'), findsOneWidget);
    expect(find.byType(StorySideButton), findsNothing);
    final place = (t.getRect(forward), t.getRect(back));
    expect(place.$2.right, lessThan(place.$1.left));
    await _fits(t, 'the verdict');

    // Without the mascot the words stay, and nothing else moves.
    c.read(appStateProvider.notifier).setMascot(false);
    await _frames(t);
    expect(t.getSize(find.byType(MeloWidget)), Size.zero);
    expect(find.descendant(of: find.byType(MeloSays), matching: find.text('Compris !')), findsOneWidget);
    expect((t.getRect(forward), t.getRect(back)), place);
    c.read(appStateProvider.notifier).setMascot(true);

    // The square button starts the same line again.
    await _tap(t, back);
    expect(find.byType(MeloSays), findsNothing);
    expect(find.byType(StorySideButton), findsNWidgets(2));
    await _say(t);
    await _tap(t, forward);
    await _say(t);
    await _tap(t, forward);
    await _say(t);

    // The end: what was earned, what was said, what comes next. The same two buttons, in the same place.
    expect(find.text('Votre boisson est prête !'), findsOneWidget);
    expect(find.descendant(of: find.byType(EarnedLine), matching: find.text('+15 XP')), findsOneWidget);
    expect(find.byType(SaidBubble), findsOneWidget);
    expect(find.descendant(of: find.byType(SaidNote), matching: find.text('Compris !')), findsOneWidget);
    // What comes next is the whole conversation with the same person, before any other episode.
    expect(find.bySemanticsLabel('Ensuite. Conversation avec Dima'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Ensuite · Épisode')), findsNothing);
    expect(find.descendant(of: forward, matching: find.text('Continuer')), findsOneWidget);
    expect((t.getRect(forward), t.getRect(back)), place);
    expect(find.byTooltip('Fermer'), findsOneWidget);
    expect(find.byTooltip('Son'), findsNothing);
    await _fits(t, 'the end of an episode');

    // The conversation is the way forward, so the square button has one thing left to offer: the line from memory.
    expect(find.byTooltip('Rejouer cet épisode'), findsNothing);
    expect(find.byTooltip('Essayer de mémoire'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a short scene leads into its whole conversation, which earns its own credit, then into the next episode', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _basics, checker: FakeChecker(List.filled(12, _understood, growable: true)));
    AppState app() => c.read(appStateProvider);
    await _go(t, c, '/episode/$_cafe');
    await _tap(t, find.text('Entrer dans la scène'));
    await _tap(t, find.text('Passer'));
    final forward = find.byKey(const ValueKey('story-forward'));
    for (var step = 0; step < 3; step++) {
      await _say(t);
      if (step < 2) await _tap(t, forward);
    }
    expect(find.text('Votre boisson est prête !'), findsOneWidget);
    expect(app().learner.xpTotal, XpAmounts.episodeCompleted);
    expect(app().learner.journey!.talked(_cafe), isFalse);

    // Continue opens the conversation at once: no second introduction of the place.
    await _tap(t, forward);
    expect(find.text('Entrer dans la scène'), findsNothing);
    expect(find.byType(BeginnerScreen), findsNothing);
    await _hold(t);

    // Held to its end on the very day of the short scene, it still earns an episode's XP, and the route moves on.
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(app().learner.journey!.talked(_cafe), isTrue);
    expect(app().learner.xpTotal, XpAmounts.episodeCompleted * 2);
    expect(find.descendant(of: find.byType(EarnedLine), matching: find.text('+15 XP')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Ensuite · Épisode 2\. .+')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Ensuite\. Conversation')), findsNothing);
    await _fits(t, 'the end of the conversation that follows a scene');

    // Said again the same day, the conversation earns nothing more.
    final before = app().learner.xpTotal;
    await _tap(t, find.byTooltip('Rejouer cet épisode'));
    await _tap(t, find.byKey(const ValueKey('again-retry')));
    expect(find.byType(EpisodeRecap), findsNothing);
    await _hold(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(app().learner.xpTotal, before);

    await _tap(t, forward);
    expect(find.text('Faire connaissance'), findsWidgets);
    expect(find.text('Entrer dans la scène'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Home and the pathway open the conversation of the scene played last, and only that one', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _played);
    final app = c.read(appStateProvider.notifier);
    await _frames(t);

    // The café was played: its conversation is the step to open now, under the same picture and name.
    expect(find.text('ÉPISODE 1 · CONVERSATION'), findsOneWidget);
    expect(find.bySemanticsLabel('Continuer : Commander au café'), findsOneWidget);
    expect(find.text('2 phrases'), findsOneWidget);
    await _fits(t, 'Home, a conversation to hold');
    await _go(t, c, '/missions');
    expect(find.text('Conversation avec Dima'), findsOneWidget);
    expect(find.bySemanticsLabel('Continuer : Commander au café'), findsOneWidget);
    expect(find.bySemanticsLabel('Commencer : Faire connaissance'), findsOneWidget);
    await _fits(t, 'pathway, a conversation to hold');
    await _tap(t, find.byKey(const ValueKey('path-$_cafe')));
    expect(find.byType(PathwayScreen), findsNothing);
    expect(find.text('Entrer dans la scène'), findsOneWidget);
    await _tap(t, find.text('Entrer dans la scène'));
    expect(find.byType(BeginnerScreen), findsNothing);

    // A phrase of that scene that needed help is said again in the conversation first: nothing else turns orange.
    final cafe = c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe);
    final order = cafe.expressions.firstWhere((e) => e.slotId == 'order').id;
    app.setJourney(Journey(level: StartingLevel.beginner, goal: Goal.everyday, visits: _played.visits, support: {order}));
    await _go(t, c, '/');
    expect(find.text('ÉPISODE 1 · CONVERSATION'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Parcours\. \d+ à reprendre')), findsNothing);
    // Held, with that phrase still to say alone: now the pathway tile says so.
    app.setJourney(Journey(level: StartingLevel.beginner, goal: Goal.everyday, visits: _talked.visits, support: {order}));
    await _frames(t);
    expect(find.bySemanticsLabel(RegExp(r'^Parcours\. 1 à reprendre')), findsOneWidget);

    // Once held, the route goes on to the next episode, and the café can be played again from the pathway.
    app.setJourney(_talked);
    await _frames(t);
    expect(find.text('ÉPISODE 2'), findsOneWidget);
    expect(find.text('ÉPISODE 1 · CONVERSATION'), findsNothing);

    // Scenes played before conversations joined the route: only the last of them asks for its conversation.
    app.setJourney(_played.visit('first/$_cafe/done').visit('first/$_greet/done').visit('episode/$_greet'));
    await _frames(t);
    expect(find.text('ÉPISODE 2 · CONVERSATION'), findsOneWidget);
    expect(find.bySemanticsLabel('Continuer : Faire connaissance'), findsOneWidget);
    app.setJourney(c.read(appStateProvider).learner.journey!.visit('talk/$_greet'));
    await _frames(t);
    expect(find.text('ÉPISODE 3'), findsOneWidget);

    // An independent speaker plays whole conversations from the start: there is no second step.
    app.setJourney(Journey(level: StartingLevel.conversational, goal: Goal.everyday, visits: {'episode/russian_make_weekend_plans'}));
    await _frames(t);
    expect(find.textContaining('CONVERSATION'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a reply already said is asked from memory, its model one tap away; the scene to say again leads to its conversation', (t) async {
    final semantics = t.ensureSemantics();
    final checker = FakeChecker([]);
    // The first lesson of "Faire connaissance" is behind the learner: it taught how to say one's name.
    final c = await _app(t, journey: _basics.visit('first/$_greet/done').visit('episode/$_greet'), checker: checker);
    Journey path() => c.read(appStateProvider).learner.journey!;
    final turns = Episode.of(c.read(learnPlanProvider(_greet))!, complete: true)!.turns;
    final name = turns.indexWhere((turn) => turn.model.id.endsWith(':my_name'));
    expect(name, greaterThan(0));
    final goal = find.byKey(const ValueKey('reply-goal'));
    final mic = find.byKey(const ValueKey('round-microphone'));

    await _go(t, c, '/episode/$_greet?full=1');
    await _tap(t, find.text('Entrer dans la scène'));
    for (final (i, _) in turns.indexed) {
      await _next(t);
      expect(mic, findsOneWidget, reason: 'reply $i');
      // A new line shows its model; the one line already said is asked by its meaning alone.
      expect(goal, i == name ? findsOneWidget : findsNothing, reason: 'reply $i');
      if (i == name) {
        expect(find.text('Indice'), findsOneWidget);
        await _fits(t, 'a reply asked from memory');
      }
      checker.verdicts.add(_understood);
      await _say(t);
    }
    await _next(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    // Said alone and understood, the line counts as known; the ones read off their model are still to say alone.
    expect(path().independent, {turns[name].model.id});
    expect(path().support, {
      for (final (i, turn) in turns.indexed)
        if (i != name) turn.model.id,
    });

    // The pathway marks the scene, and the way to say it again is its conversation: it holds every one of these lines.
    await _go(t, c, '/missions');
    await _tap(t, find.bySemanticsLabel('À reprendre à l’oral. Rejouer : Faire connaissance'));
    expect(find.text('À reprendre à l’oral'), findsWidgets);
    expect(t.widget<StoryWay>(find.byKey(const ValueKey('again-talk'))).warm, isTrue);
    expect(t.widget<StoryWay>(find.byKey(const ValueKey('again-scene'))).warm, isFalse);
    expect(find.text('Conversation avec Olga'), findsOneWidget);
    await _fits(t, 'pathway, a scene to say again');
    await _tap(t, find.byKey(const ValueKey('again-talk')));

    // This time every reply was said before: each one is asked from memory.
    for (final (i, _) in turns.indexed) {
      await _next(t);
      expect(goal, findsOneWidget, reason: 'reply $i, said again');
      if (i == 0) {
        // A take that is not understood brings the model back, and the reply then counts as said with help.
        checker.verdicts.add(_missed);
        await _say(t);
        expect(goal, findsNothing);
        expect(mic, findsOneWidget);
      }
      checker.verdicts.add(_understood);
      await _say(t);
    }
    await _next(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(path().support, {turns.first.model.id});
    expect(path().independent, {for (final turn in turns.skip(1)) turn.model.id});
    expect(path().visits, contains('again/$_greet'));
    expect(checker.verdicts, isEmpty);
    semantics.dispose();
  });

  testWidgets('after two conversations the first one comes back: Home offers it from memory, with a way to pass', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _talked);
    final app = c.read(appStateProvider.notifier);
    Journey path() => c.read(appStateProvider).learner.journey!;
    final route = _talked.itinerary(c.read(appStateProvider).activeCourse!);
    final main = find.byKey(const ValueKey('home-continue'));
    final skip = find.byKey(const ValueKey('home-skip'));
    await _go(t, c, '/');

    // One conversation held: the route goes on to the next scene.
    expect(find.text('ÉPISODE 2'), findsOneWidget);
    expect(skip, findsNothing);

    // Two: the first comes back before the third scene, and the one just held does not.
    app.setJourney(_two);
    await _frames(t);
    expect(find.text('ÉPISODE 1 · DE MÉMOIRE'), findsOneWidget);
    expect(find.text('On s’en souvient ?'), findsOneWidget);
    expect(find.bySemanticsLabel('Continuer : Commander au café'), findsOneWidget);
    expect(find.byTooltip('Passer'), findsOneWidget);
    expect(find.byType(TactileButton), findsOneWidget);
    await _fits(t, 'Home, a conversation that comes back');
    // The square button stands before the purple one, which keeps its place and its height.
    expect(t.getCenter(skip).dx, lessThan(t.getTopLeft(main).dx));
    expect(t.getCenter(skip).dy, closeTo(t.getCenter(main).dy, 3));
    for (final size in const [Size(320, 568), Size(360, 640)]) {
      t.view.physicalSize = size;
      await _frames(t);
      expect(skip.hitTestable(), findsOneWidget, reason: '$size');
      expect(main.hitTestable(), findsOneWidget, reason: '$size');
      expect(t.getSize(skip).shortestSide, greaterThanOrEqualTo(48), reason: '$size');
      expect(find.byKey(const ValueKey('home-path')).hitTestable(), findsOneWidget, reason: '$size');
      expect(t.takeException(), isNull, reason: '$size');
    }
    t.view.physicalSize = const Size(390, 844);

    // The pathway says the same: that row is the one to do now.
    await _go(t, c, '/missions');
    expect(find.bySemanticsLabel('Continuer : Commander au café'), findsOneWidget);
    expect(find.text('De mémoire'), findsOneWidget);
    await _fits(t, 'pathway, a conversation that comes back');

    // Passed: the next scene takes its place at once.
    await _go(t, c, '/');
    await _tap(t, skip);
    expect(find.text('ÉPISODE 3'), findsOneWidget);
    expect(find.text('On continue ?'), findsOneWidget);
    expect(skip, findsNothing);
    expect(path().visits, contains('skip/$_cafe'));

    // Two conversations later the next oldest comes back, not the one passed.
    app.setJourney([for (final m in route.skip(2).take(2)) m.key].fold(path(), (j, key) => j.visit('episode/$key').visit('talk/$key')));
    await _frames(t);
    expect(find.text('ÉPISODE 2 · DE MÉMOIRE'), findsOneWidget);

    // A conversation whose every reply was said alone and understood has nothing left to prove: it does not come back.
    final olga = Episode.of(c.read(learnPlanProvider(_greet))!, complete: true)!.turns;
    app.setJourney(Journey(level: path().level, goal: path().goal, visits: path().visits, independent: {for (final turn in olga) turn.model.id}));
    await _frames(t);
    expect(find.text('ÉPISODE 3 · DE MÉMOIRE'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a conversation that comes back starts in the dialogue, asks every reply from memory and counts once as a step', (t) async {
    final checker = FakeChecker([]);
    final c = await _app(t, journey: _two, checker: checker);
    Journey path() => c.read(appStateProvider).learner.journey!;
    final turns = Episode.of(c.read(learnPlanProvider(_cafe))!, complete: true)!.turns;
    final mic = find.byKey(const ValueKey('round-microphone'));
    await _go(t, c, '/');
    await _tap(t, find.byKey(const ValueKey('home-continue')));

    // No opening, no words to go over, no card that would show the reply: Dima speaks, and the learner answers.
    expect(find.byType(EpisodeScreen), findsOneWidget);
    expect(find.text('Entrer dans la scène'), findsNothing);
    expect(find.text('Les mots de la scène'), findsNothing);
    expect(find.byKey(const ValueKey('learn-expression')), findsNothing);
    for (final (i, turn) in turns.indexed) {
      expect(mic, findsOneWidget, reason: 'reply $i');
      expect(find.byKey(const ValueKey('reply-goal')), findsOneWidget, reason: 'reply $i');
      expect(find.text(turn.model.romanization!), findsNothing, reason: 'reply $i');
      checker.verdicts.add(_understood);
      await _say(t);
      await _next(t);
    }
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(find.text('+15 XP'), findsOneWidget);
    expect(path().visits, contains('again/$_cafe'));
    expect(path().independent, {for (final turn in turns) turn.model.id});
    expect(c.read(appStateProvider).learner.xpTotal, XpAmounts.episodeCompleted);

    // The route goes on with the third scene, and does not bring that conversation back.
    await _go(t, c, '/');
    expect(find.text('ÉPISODE 3'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-skip')), findsNothing);
  });

  testWidgets('one level up, a conversation comes back the same way: no first words, the meaning alone', (t) async {
    const level = Journey(level: StartingLevel.basics, goal: Goal.everyday);
    final checker = FakeChecker([]);
    final c = await _app(t, journey: level, checker: checker);
    Journey path() => c.read(appStateProvider).learner.journey!;
    final route = level.itinerary(c.read(appStateProvider).activeCourse!);
    bool apart(String key) => conversationAfter(c.read(learnPlanProvider(key))!, level) != null;
    // At this level the first scene of the route is short enough to be its own conversation: nothing of it is held
    // apart, so nothing of it comes back. The two scenes after it each have a conversation.
    expect([for (final m in route.take(3)) apart(m.key)], [false, true, true]);
    final back = route[1].key;
    c.read(appStateProvider.notifier).setJourney(
      route.skip(1).take(2).fold(level.visit('episode/${route.first.key}'), (j, m) => j.visit('episode/${m.key}').visit('talk/${m.key}')),
    );
    await _go(t, c, '/');
    expect(find.text('ÉPISODE 2 · DE MÉMOIRE'), findsOneWidget);
    await _tap(t, find.byKey(const ValueKey('home-continue')));

    final turns = Episode.of(c.read(learnPlanProvider(back))!, complete: true)!.turns;
    expect(turns.length, greaterThan(2));
    expect(find.text('Entrer dans la scène'), findsNothing);
    for (final (i, _) in turns.indexed) {
      expect(find.byKey(const ValueKey('round-microphone')), findsOneWidget, reason: 'reply $i');
      expect(find.byKey(const ValueKey('reply-goal')), findsOneWidget, reason: 'reply $i');
      expect(find.byKey(const ValueKey('reply-starter')), findsNothing, reason: 'reply $i');
      checker.verdicts.add(_understood);
      await _say(t);
      await _next(t);
    }
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(path().visits, contains('again/$back'));
    expect(path().independent, {for (final turn in turns) turn.model.id});
  });

  testWidgets('trying a first conversation again on the spot is not that conversation coming back; opening it again is', (t) async {
    final c = await _app(t, journey: _played, checker: FakeChecker(List.filled(12, _understood, growable: true)));
    Journey path() => c.read(appStateProvider).learner.journey!;
    int xp() => c.read(appStateProvider).learner.xpTotal;
    await _go(t, c, '/episode/$_cafe?full=1&continued=1');
    await _hold(t);
    expect(path().talked(_cafe), isTrue);
    await _tap(t, find.byKey(const ValueKey('story-back')));
    await _tap(t, find.byKey(const ValueKey('again-retry')));
    await _hold(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(path().revisited(_cafe), isFalse);
    expect(xp(), XpAmounts.episodeCompleted);

    // Left and opened again, even on the same day, it has come back: its first time is counted on its own.
    await _go(t, c, '/missions');
    await _go(t, c, '/episode/$_cafe?full=1');
    expect(find.text('Entrer dans la scène'), findsNothing);
    await _hold(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(path().revisited(_cafe), isTrue);
    expect(xp(), 2 * XpAmounts.episodeCompleted);
  });

  testWidgets('at the end of the route the conversations left come back one by one; Progress stays on the scene reached', (t) async {
    final c = await _app(t, journey: _basics);
    final app = c.read(appStateProvider.notifier);
    final route = _basics.itinerary(c.read(appStateProvider).activeCourse!);
    final talks = [
      for (final m in route)
        if (conversationAfter(c.read(learnPlanProvider(m.key))!, _basics) != null) m,
    ];
    expect(talks.length, greaterThan(10));
    Journey held(Iterable<String> keys, Journey from) => keys.fold(from, (j, key) => j.visit('episode/$key').visit('talk/$key'));
    Journey back(Iterable<String> keys, Journey from) => keys.fold(from, (j, key) => j.visit('again/$key'));
    String memory(String key) => 'ÉPISODE ${route.indexWhere((m) => m.key == key) + 1} · DE MÉMOIRE';
    final all = held([for (final m in route) m.key], _basics);
    final early = talks[3].key, last = talks.last.key;
    await _go(t, c, '/');

    // Every scene played, every conversation held, and all but two have come back: the older of the two is next.
    final rest = back([for (final m in talks) if (m.key != early && m.key != last) m.key], all);
    app.setJourney(rest);
    await _frames(t);
    expect(find.text(memory(early)), findsOneWidget);
    // Then the last one of the route: something has happened since it was held.
    app.setJourney(rest.visit('again/$early'));
    await _frames(t);
    expect(find.text(memory(last)), findsOneWidget);
    // Then nothing is left to bring back.
    app.setJourney(rest.visit('again/$early').visit('skip/$last'));
    await _frames(t);
    expect(find.textContaining('DE MÉMOIRE'), findsNothing);
    expect(find.byKey(const ValueKey('home-skip')), findsNothing);

    // Held last with nothing since, a conversation is too fresh to be a test of memory.
    final before = [for (final m in talks.take(talks.length - 1)) m.key];
    app.setJourney(held([last], back(before, held([for (final m in route) if (m.key != last) m.key], _basics))));
    await _frames(t);
    expect(find.textContaining('DE MÉMOIRE'), findsNothing);

    // Mid-route, the conversation that comes back is from the first chapter while the route has reached the second:
    // Progress shows the chapter reached.
    final first = c.read(appStateProvider).activeCourse!.chapters.firstWhere((ch) => ch.missions.any((m) => m.key == route.first.key));
    final played = route.takeWhile((m) => first.missions.any((other) => other.key == m.key)).toList();
    expect(played.length, greaterThan(2));
    expect(played.length, lessThan(route.length));
    app.setJourney(held([for (final m in played) m.key], _basics));
    await _frames(t);
    expect(find.text(memory(route.first.key)), findsOneWidget);
    await _go(t, c, '/progress');
    expect(find.text('Chapitre 2 sur 4'), findsOneWidget);
  });

  testWidgets('an independent speaker, whose scenes already are whole conversations, is not sent back to one', (t) async {
    const fluent = Journey(level: StartingLevel.conversational, goal: Goal.everyday);
    final c = await _app(t, journey: fluent);
    final route = fluent.itinerary(c.read(appStateProvider).activeCourse!);
    c.read(appStateProvider.notifier).setJourney([for (final m in route.take(3)) m.key].fold(fluent, (j, key) => j.visit('episode/$key').visit('talk/$key')));
    await _go(t, c, '/');
    expect(find.text('ÉPISODE 4'), findsOneWidget);
    expect(find.textContaining('DE MÉMOIRE'), findsNothing);
    expect(find.byKey(const ValueKey('home-skip')), findsNothing);
  });

  testWidgets('one level up, a reply with no first words to show is said alone: understood, it counts as known', (t) async {
    final checker = FakeChecker([]);
    final c = await _app(t, journey: const Journey(level: StartingLevel.basics, goal: Goal.everyday), checker: checker);
    Journey path() => c.read(appStateProvider).learner.journey!;
    final turns = Episode.of(c.read(learnPlanProvider(_greet))!, complete: true)!.turns;
    final starter = find.byKey(const ValueKey('reply-starter'));

    // The short scene is one reply of one word: there are no first words to show, so nothing helped.
    await _go(t, c, '/episode/$_greet');
    await _tap(t, find.text('Entrer dans la scène'));
    await _next(t);
    expect(find.byKey(const ValueKey('reply-goal')), findsOneWidget);
    expect(starter, findsNothing);
    checker.verdicts.add(_understood);
    await _say(t);
    await _next(t);
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(path().independent, {turns.first.model.id});
    expect(path().support, isEmpty);

    // In the conversation, that reply comes back the same way; a new one of several words shows its first words,
    // and counts as said with help.
    await _tap(t, find.byKey(const ValueKey('story-forward')));
    await _next(t);
    expect(starter, findsNothing);
    checker.verdicts.add(_understood);
    await _say(t);
    await _next(t);
    expect(starter, findsOneWidget);
    checker.verdicts.add(_understood);
    await _say(t);
    await _next(t);
    expect(path().independent, {turns.first.model.id});
    expect(path().support, {turns[1].model.id});
  });

  testWidgets('a conversation keeps the same row, one line of progress and the same end', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _played);
    await _go(t, c, '/episode/$_cafe?full=1');
    Finder progress(int step, int total) => find.bySemanticsLabel(RegExp('\\. Étape $step sur $total\$'));

    // Meeting the person and hearing the model come first, then one step for each reply.
    expect(find.text('Entrer dans la scène'), findsOneWidget);
    await _tap(t, find.text('Entrer dans la scène'));
    await _tap(t, find.text('Passer'));
    final turns = find.bySemanticsLabel(RegExp(r'\. Étape \d+ sur \d+$'));
    final label = t.getSemantics(turns).label;
    final total = int.parse(RegExp(r'sur (\d+)$').firstMatch(label)!.group(1)!);
    expect(total, greaterThanOrEqualTo(3));
    expect(progress(1, total), findsOneWidget);

    // Whatever the first screens are, the replies are asked with the three controls of every speaking step.
    for (var guard = 0; guard < 4 && find.byType(StorySideButton).evaluate().isEmpty; guard++) {
      await _tap(t, find.byType(LearnPrimaryButton).last);
    }
    expect(progress(3, total), findsOneWidget);
    for (final label in ['Écrire', 'Maintenir pour parler', 'Réponses']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Écrire plutôt'), findsOneWidget);
    expect(find.byTooltip('Afficher les réponses'), findsOneWidget);
    await _fits(t, 'a reply in the conversation');

    // The replies are picked in silence to the end.
    for (var reply = 3; reply <= total; reply++) {
      expect(progress(reply, total), findsOneWidget);
      await _tap(t, find.byTooltip('Afficher les réponses'));
      await _tap(t, find.text('S’entraîner en silence').last);
      await _frames(t);
    }

    // The end screen: no progress any more, the reward, what was said and how, then the two buttons.
    expect(find.byType(EpisodeRecap), findsOneWidget);
    expect(turns, findsNothing);
    expect(find.byType(EarnedLine), findsOneWidget);
    expect(find.byType(SaidBubble), findsWidgets);
    expect(find.descendant(of: find.byType(SaidNote), matching: find.text('Avec le modèle')), findsWidgets);
    expect(find.descendant(of: find.byKey(const ValueKey('story-forward')), matching: find.text('Continuer')), findsOneWidget);
    await _fits(t, 'the end of a conversation');
    await _tap(t, find.byTooltip('Rejouer cet épisode'));
    expect(find.text('Réessayer sans indice'), findsOneWidget);
    expect(find.text('Revoir l’échange'), findsOneWidget);
    await _fits(t, 'the end of a conversation, the ways to replay');

    // A second try starts at the replies: the line of progress counts them alone.
    await _tap(t, find.byKey(const ValueKey('again-retry')));
    expect(progress(1, total - 2), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('Réviser is a line of progress, one card and three grades that keep their place', (t) async {
    final semantics = t.ensureSemantics();
    final clock = TestClock();
    final players = <FakeClipPlayer>[];
    final c = await _app(t, journey: _basics, clock: clock, players: players);
    final app = c.read(appStateProvider.notifier);
    final lines = [for (final e in c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe).learnerExpressions.take(2)) e.id];
    app
      ..completeEpisode(Journey.basicsKey, {'beginner/russian-thanks': ReviewRating.hard})
      ..completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.good});
    clock.advance(const Duration(minutes: 12));
    await _go(t, c, '/review');

    Finder grade(String name) => find.byKey(ValueKey('grade-$name'));
    final show = find.widgetWithText(LearnPrimaryButton, 'Voir la réponse');
    var voiced = 0;
    Rect? asked, good;
    for (var card = 1; card <= 3; card++) {
      // The question: which card of how many, what to say, and one purple button.
      expect(find.bySemanticsLabel('Révision. Phrase $card sur 3'), findsOneWidget);
      expect(find.text('$card/3'), findsOneWidget);
      expect(find.text('COMMENT DIT-ON…'), findsOneWidget);
      expect(show, findsOneWidget);
      expect(grade('good'), findsNothing);
      expect(find.byTooltip('Écouter'), findsNothing, reason: 'the answer is not said before it is shown');
      asked ??= t.getRect(show);
      expect(t.getRect(show), asked, reason: 'the button waits at the same place on every card');
      await _fits(t, 'card $card, the question');

      // The answer: the phrase with its two voices, and three grades (no "Difficile").
      await _tap(t, show);
      expect(show, findsNothing);
      expect(find.text('COMMENT DIT-ON…'), findsNothing);
      for (final name in ['Encore', 'Bien', 'Facile']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('Difficile'), findsNothing);
      expect(find.text('À revoir'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('suggéré')), findsNothing, reason: 'nothing was checked: no grade is suggested');
      good ??= t.getRect(grade('good'));
      expect(t.getRect(grade('good')), good, reason: 'the grades stand at the same place on every card');
      expect(t.getRect(grade('again')).right, lessThan(good.left));
      expect(t.getRect(grade('easy')).left, greaterThan(good.right));
      expect(t.getRect(grade('good')).bottom, closeTo(asked.bottom, 24), reason: 'question or grades, the bottom of the screen is where the thumb goes');
      // The short phrase of the basics has its recording in the app: two round buttons say it, the second slowly.
      if (find.text('Merci !').evaluate().isNotEmpty) {
        voiced++;
        expect(find.byTooltip('Écouter'), findsOneWidget);
        await _tap(t, find.byTooltip('Écouter lentement'));
        expect(players.expand((p) => p.played).last, endsWith('beginner/russian-thanks.mp3'));
        expect(players.expand((p) => p.rates).last, lessThan(.7));
      }
      await _fits(t, 'card $card, the answer');

      // A phrase with a remark keeps it behind the light bulb.
      final note = find.byKey(const ValueKey('review-note'));
      if (note.evaluate().isNotEmpty) {
        final before = find.byType(Text).evaluate().length;
        await _tap(t, note);
        expect(find.byType(Text).evaluate().length, before + 1);
        await _fits(t, 'card $card, its remark');
        await _tap(t, note);
        expect(find.byType(Text).evaluate().length, before);
      }

      await _tap(t, grade(['again', 'good', 'easy'][card - 1]));
    }
    expect(voiced, 1);

    // Done: no progress line any more, one way home.
    expect(find.text('Tout est à jour pour aujourd’hui.'), findsOneWidget);
    expect(find.text('3/3'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Phrase . sur 3')), findsNothing);
    expect(find.byTooltip('Fermer'), findsOneWidget);
    await _fits(t, 'the review, done');
    // Three grades, three spacings: "Encore" comes back in a minute, "Bien" later in the sitting, "Facile" in days.
    final waits = [for (final card in c.read(appStateProvider).progress.cards.values) card.due.difference(clock.now)]..sort();
    expect(waits, hasLength(3));
    expect(waits[0], lessThanOrEqualTo(const Duration(minutes: 1)));
    expect(waits[1], greaterThan(waits[0]));
    expect(waits[1], lessThan(const Duration(hours: 1)));
    expect(waits[2], greaterThanOrEqualTo(const Duration(days: 1)));
    expect(c.read(appStateProvider).dueCards(clock.now), isEmpty);
    semantics.dispose();
  });

  testWidgets('Réviser aloud: the microphone is the purple action, the check suggests the grade', (t) async {
    final semantics = t.ensureSemantics();
    final clock = TestClock();
    final checker = FakeChecker([_missed, const SpeechVerdict(SpeechVerdictKind.unsure), _understood]);
    final c = await _app(t, journey: _basics, clock: clock, checker: checker);
    final lines = [for (final e in c.read(appStateProvider).activeCourse!.missions.firstWhere((m) => m.key == _cafe).learnerExpressions.take(2)) e.id];
    c.read(appStateProvider.notifier).completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.hard});
    clock.advance(const Duration(minutes: 12));
    await _go(t, c, '/review');

    final mic = find.byKey(const ValueKey('round-microphone'));
    final answer = find.widgetWithText(StorySideButton, 'Réponse');
    Finder grade(String name) => find.byKey(ValueKey('grade-$name'));

    // Saying the phrase is the purple action; seeing the answer waits beside it, as in a lesson.
    expect(mic, findsOneWidget);
    expect(answer, findsOneWidget);
    expect(find.byTooltip('Voir la réponse'), findsOneWidget);
    expect(find.byType(LearnPrimaryButton), findsNothing);
    await _fits(t, 'a card to say aloud');

    // Not understood: the answer comes with what was heard, and "Encore" is the suggested grade.
    await _say(t);
    expect(mic, findsNothing);
    expect(find.text('Pas tout à fait · J’ai entendu : « Чай »'), findsOneWidget);
    expect(find.bySemanticsLabel('Encore, suggéré'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Bien')), findsOneWidget);
    expect(find.bySemanticsLabel('Bien, suggéré'), findsNothing);
    await _fits(t, 'a card that was not understood');
    final place = t.getRect(grade('good'));
    // The learner still chooses.
    await _tap(t, grade('good'));

    // A take the check is not sure of suggests nothing: the row stays, and the answer is one tap away.
    expect(find.bySemanticsLabel('Révision. Phrase 2 sur 2'), findsOneWidget);
    await _say(t);
    expect(mic, findsOneWidget);
    expect(grade('good'), findsNothing);
    expect(answer, findsOneWidget);

    // Understood: "Bien" is suggested, at the same place.
    await _say(t);
    expect(find.text('Compris !'), findsOneWidget);
    expect(find.bySemanticsLabel('Bien, suggéré'), findsOneWidget);
    expect(find.bySemanticsLabel('Encore, suggéré'), findsNothing);
    expect(t.getRect(grade('good')), place);
    await _tap(t, grade('good'));
    expect(find.text('Tout est à jour pour aujourd’hui.'), findsOneWidget);
    expect(checker.checked, hasLength(3));
    semantics.dispose();
  });

  testWidgets('Progrès is the streak, two numbers, the chapter and the goal; what explains them waits behind a button', (t) async {
    final semantics = t.ensureSemantics();
    final clock = TestClock();
    final c = await _app(t, journey: _basics, clock: clock);
    final app = c.read(appStateProvider.notifier);
    final course = c.read(appStateProvider).activeCourse!;
    final lines = [for (final e in course.missions.firstWhere((m) => m.key == _cafe).learnerExpressions.take(2)) e.id];
    app
      ..setFirstName('Camille')
      ..completeEpisode(Journey.basicsKey, {'beginner/russian-thanks': ReviewRating.hard})
      ..completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.good});
    app.setJourney(c.read(appStateProvider).learner.journey!.visit('episode/$_cafe'));
    await _go(t, c, '/progress');

    final screen = find.byType(ProgressScreen);
    Finder key(String name) => find.byKey(ValueKey('progress-$name'));
    final chapters = course.chapters.where((c) => c.missions.isNotEmpty).length;
    final xp = c.read(appStateProvider).learner.xpTotal;
    expect(xp, greaterThan(0));

    // The page's name, the settings, and Melo in a few words.
    expect(find.descendant(of: screen, matching: find.text('Progrès')), findsOneWidget);
    expect(find.byTooltip('Réglages'), findsOneWidget);
    expect(find.text('Déjà 3 phrases !'), findsOneWidget);
    expect(find.text('Belle semaine, Camille.'), findsOneWidget);

    // The streak with the practice it counts, and the week day by day (the test's clock is a Tuesday).
    expect(find.text('1 jour'), findsOneWidget);
    expect(find.text('d’affilée'), findsOneWidget);
    expect(find.text('$xp XP'), findsOneWidget);
    expect(find.bySemanticsLabel('mardi : pratiqué'), findsOneWidget);
    expect(find.bySemanticsLabel('lundi'), findsOneWidget);
    expect(find.bySemanticsLabel('dimanche'), findsOneWidget);

    // Two numbers: the phrases in review and the episodes played.
    expect(find.bySemanticsLabel('Phrases. 3. 3 en cours, 0 solide'), findsOneWidget);
    expect(find.text('3 en cours'), findsOneWidget);
    expect(find.bySemanticsLabel('Épisodes. 1 épisode joué sur ${course.missions.length}. Chapitre 1 sur $chapters'), findsOneWidget);
    expect(find.text('Chapitre 1 sur $chapters'), findsOneWidget);
    // The chapter being played and the goal the route was built for.
    expect(find.descendant(of: key('chapter'), matching: find.text('Premiers jours à Moscou')), findsOneWidget);
    expect(find.text('Je débute · 10 min'), findsOneWidget);

    // Nothing is explained until asked, and nothing is offered that has nothing to show.
    expect(find.textContaining('Les XP mesurent'), findsNothing);
    expect(find.textContaining('calendrier de révision'), findsNothing);
    expect(key('more'), findsNothing);
    await _fits(t, 'Progrès');

    // What the numbers mean, from the button on the tile or from the XP themselves.
    for (final from in ['how', 'xp']) {
      await _tap(t, key(from));
      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Comment c’est mesuré')), findsOneWidget, reason: from);
      expect(find.descendant(of: sheet, matching: find.text('En apprentissage')), findsOneWidget);
      expect(find.textContaining('calendrier de révision'), findsOneWidget);
      expect(find.textContaining('Les XP mesurent votre pratique'), findsOneWidget);
      await t.tapAt(const Offset(20, 20));
      await _frames(t);
      expect(sheet, findsNothing, reason: from);
    }

    // Once something was said out loud and checked, the details are one tap away, closed until asked for.
    c.read(speakingStatsProvider.notifier).recordCheck(course.id, understood: true);
    await _frames(t);
    expect(find.text('À l’oral'), findsNothing);
    await t.ensureVisible(key('more'));
    await _tap(t, find.text('Plus de détails'));
    expect(find.text('À l’oral'), findsOneWidget);
    expect(find.text('1 sur 1'), findsOneWidget);
    await _fits(t, 'Progrès, details open');

    // The chapter opens the pathway; the goal opens the route's settings.
    await t.ensureVisible(key('chapter'));
    await _tap(t, key('chapter'));
    expect(find.byType(PathwayScreen), findsOneWidget);
    await _go(t, c, '/progress');
    await t.ensureVisible(key('goal'));
    await _tap(t, key('goal'));
    expect(find.byType(JourneyScreen), findsOneWidget);

    // Days later with nothing practised: the streak is paused, and Melo invites instead of praising.
    clock.advance(const Duration(days: 3));
    await _go(t, c, '/');
    await _go(t, c, '/progress');
    expect(find.text('0 jour'), findsOneWidget);
    expect(find.text('Série en pause'), findsOneWidget);
    expect(find.text('On s’y remet ?'), findsOneWidget);
    expect(find.text('Belle semaine, Camille.'), findsNothing);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Progrès before anything was played, on the smallest phone, with and without Melo', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, size: const Size(320, 568));
    await _go(t, c, '/progress');
    final screen = find.byType(ProgressScreen);

    expect(find.text('Votre histoire commence ici.'), findsOneWidget);
    expect(find.text('0 jour'), findsOneWidget);
    expect(find.text('d’affilée'), findsOneWidget);
    expect(find.text('Série en pause'), findsNothing, reason: 'nothing was practised: there is no streak to pause');
    expect(find.text('0 XP'), findsOneWidget);
    expect(find.bySemanticsLabel('Phrases. 0. 0 en cours, 0 solide'), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-more')), findsNothing);
    await _fits(t, 'Progrès, nothing played, 320 wide');

    // The week's seven days stay apart on the narrowest phone.
    final monday = t.getRect(find.bySemanticsLabel('lundi')), tuesday = t.getRect(find.bySemanticsLabel('mardi'));
    expect(tuesday.left, greaterThanOrEqualTo(monday.right));

    c.read(appStateProvider.notifier).setMascot(false);
    await _frames(t);
    expect(find.descendant(of: screen, matching: find.byType(MeloWidget)), findsNothing);
    expect(find.text('Votre histoire commence ici.'), findsNothing, reason: 'without Melo there is nobody to say it');
    expect(find.text('0 jour'), findsOneWidget);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Jouer is the city on top and a picture for each game; Melo says what is still to unlock', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _basics);
    final app = c.read(appStateProvider.notifier);
    final course = c.read(appStateProvider).activeCourse!;
    final router = c.read(appRouterProvider);
    await _go(t, c, '/play');
    final screen = find.byType(GamesHubScreen);
    Finder on(Finder what) => find.descendant(of: screen, matching: what);

    // The tab's name, the open-world game, then six pictures two by two.
    expect(on(find.text('Jouer')), findsOneWidget);
    expect(find.byType(MoscowGameCard), findsOneWidget);
    const names = ['Les ABC', 'Accent Lab', 'Nombres', 'Jours de la semaine', 'Couleurs', 'Directions'];
    for (final name in names) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    for (var i = 0; i < names.length; i += 2) {
      final left = t.getRect(find.bySemanticsLabel(RegExp('^${names[i]}\\.'))), right = t.getRect(find.bySemanticsLabel(RegExp('^${names[i + 1]}\\.')));
      expect(left.top, right.top, reason: names[i]);
      expect(left.size, right.size, reason: names[i]);
      expect(left.right, lessThan(right.left));
    }
    // A name and a picture: the counts are read out, not written, and nothing explains the tab.
    expect(find.bySemanticsLabel('Les ABC. 0 mots sur 30. Nombres'), findsOneWidget);
    expect(find.bySemanticsLabel('Nombres. 0 mots sur 11'), findsOneWidget);
    expect(find.bySemanticsLabel('Accent Lab. Entraînez-vous à former les sons. 0 / 12'), findsOneWidget);
    expect(find.textContaining(' / '), findsNothing);
    expect(find.textContaining('mots sur'), findsNothing);
    expect(find.text('Jeux de conversation'), findsNothing);
    expect(find.textContaining('Les jeux de phrases s’ouvrent'), findsNothing);
    expect(on(find.byType(LinearProgressIndicator)), findsNothing, reason: 'nothing is started');

    // The phrase games are not drawn before they can be played: Melo says how many phrases are missing.
    expect(c.read(gamePoolProvider), isEmpty);
    expect(find.text('Paires de lanternes'), findsNothing);
    expect(find.text('Encore 4 phrases : 2 nouveaux jeux !'), findsOneWidget);
    expect(on(find.byType(MeloWidget)), findsOneWidget);
    await _fits(t, 'Jouer, nothing practised');

    // A set that is started draws its line; a finished one gets its tick, and the ABC tile moves on to the next.
    final stats = c.read(gameStatsProvider.notifier);
    for (final (group, _) in AbcTopic.numbers.groups.indexed) {
      stats.finishAbc(course.id, AbcTopic.numbers, group, 5);
    }
    stats.finishAbc(course.id, AbcTopic.days, 0, 5);
    await _frames(t);
    expect(find.bySemanticsLabel('Nombres. 11 mots sur 11'), findsOneWidget);
    expect(find.bySemanticsLabel('Les ABC. 14 mots sur 30. Jours de la semaine'), findsOneWidget);
    expect(on(find.byType(LinearProgressIndicator)), findsNWidgets(2), reason: 'Les ABC and the days are under way');
    expect(on(find.byIcon(LucideIcons.check)), findsOneWidget, reason: 'the numbers are done');
    await _tap(t, find.text('Les ABC'));
    expect(router.state.matchedLocation, '/play/abc/days');
    await _go(t, c, '/play');

    // Three phrases practised: one more to go.
    final lines = [for (final e in course.missions.firstWhere((m) => m.key == _cafe).learnerExpressions.take(2)) e.id];
    app
      ..completeEpisode(Journey.basicsKey, {'beginner/russian-thanks': ReviewRating.hard})
      ..completeEpisode(_cafe, {lines[0]: ReviewRating.hard, lines[1]: ReviewRating.good});
    await _frames(t);
    expect(c.read(gamePoolProvider), hasLength(3));
    expect(find.text('Encore 1 phrase : 2 nouveaux jeux !'), findsOneWidget);
    expect(find.text('Paires de lanternes'), findsNothing);

    // Without Melo the hint stands on its own.
    app.setMascot(false);
    await _frames(t);
    expect(on(find.byType(MeloWidget)), findsNothing);
    expect(find.text('Encore 1 phrase : 2 nouveaux jeux !'), findsOneWidget);
    app.setMascot(true);

    // With enough phrases the games are there, as a row of lanterns, and the hint has nothing left to say.
    for (final m in c.read(appStateProvider).learner.journey!.itinerary(course).where((m) => m.key != _cafe).take(2)) {
      app.completeEpisode(m.key, {for (final e in m.learnerExpressions.take(2)) e.id: ReviewRating.good});
    }
    await _frames(t);
    expect(c.read(gamePoolProvider).length, greaterThanOrEqualTo(minGamePhrases));
    expect(find.byKey(const ValueKey('play-hint')), findsNothing);
    for (final name in ['Paires de lanternes', 'Du tac au tac']) {
      expect(find.text(name), findsOneWidget, reason: name);
      expect(find.bySemanticsLabel(RegExp('^$name\\. ')), findsOneWidget, reason: 'what the game asks is read out');
    }
    expect(find.textContaining('Chaque phrase et son sens'), findsNothing, reason: 'the pitch is not written under the lantern');
    expect(t.getCenter(find.text('Paires de lanternes')).dx, lessThan(t.getCenter(find.text('Du tac au tac')).dx), reason: 'side by side');
    await _fits(t, 'Jouer, games unlocked');
    await _tap(t, find.text('Du tac au tac'));
    expect(router.state.matchedLocation, '/play/quick');
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Jouer is one page on every phone, before and after the phrase games open, and every name is whole', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, size: const Size(320, 568), journey: _basics);
    final app = c.read(appStateProvider.notifier);
    final course = c.read(appStateProvider).activeCourse!;
    const sizes = [Size(320, 568), Size(360, 640), Size(393, 790), Size(390, 844)];
    Future<void> onePage(String when) async {
      for (final size in sizes) {
        t.view.physicalSize = size;
        await _go(t, c, '/');
        await _go(t, c, '/play');
        for (final scroll in t.stateList<ScrollableState>(find.descendant(of: find.byType(GamesHubScreen), matching: find.byType(Scrollable)))) {
          expect(scroll.position.maxScrollExtent, lessThan(.5), reason: '$when, $size: nothing to scroll');
        }
        for (final name in find.descendant(of: find.byType(GamesHubScreen), matching: find.byType(Text)).evaluate()) {
          expect((name.renderObject! as RenderParagraph).didExceedMaxLines, isFalse, reason: '$when, $size: ${(name.widget as Text).data}');
        }
        expect(t.takeException(), isNull, reason: '$when, $size');
      }
    }

    await onePage('nothing practised');
    t.view.physicalSize = sizes.first;
    await _go(t, c, '/play');
    expect(t.getRect(find.bySemanticsLabel(RegExp(r'^Nombres\.'))).size, t.getRect(find.bySemanticsLabel(RegExp(r'^Jours de la semaine\.'))).size);
    await _fits(t, 'Jouer, 320 wide');

    app.completeEpisode(Journey.basicsKey, {'beginner/russian-thanks': ReviewRating.hard});
    for (final m in c.read(appStateProvider).learner.journey!.itinerary(course).take(4)) {
      app.completeEpisode(m.key, {for (final e in m.learnerExpressions.take(2)) e.id: ReviewRating.good});
    }
    await _frames(t);
    expect(find.byKey(const ValueKey('play-lanterns')), findsOneWidget);
    await onePage('every game open');

    t.view.physicalSize = sizes.first;
    await _go(t, c, '/play');
    await _fits(t, 'Jouer, 320 wide, every game open');
    await _tap(t, find.text('Directions'));
    expect(c.read(appRouterProvider).state.matchedLocation, '/play/abc/directions');
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Écouter is the next lesson with the one purple button, the mixes as two tiles and the rest as a list', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _basics);
    final app = c.read(appStateProvider.notifier);
    final course = c.read(appStateProvider).activeCourse!;
    final route = c.read(appStateProvider).learner.journey!.itinerary(course);
    final page = find.byType(AudioLibraryScreen);
    Finder onPage(String text) => find.descendant(of: page, matching: find.text(text));
    await _go(t, c, '/audio');

    // The tab's name, whose voice reads as a badge, and no sentence explaining how a lesson goes.
    expect(onPage('Écouter'), findsOneWidget);
    expect(onPage('Voix IA'), findsOneWidget);
    expect(find.text('Leçons audio'), findsNothing);
    expect(find.text('Mélanges'), findsNothing);
    expect(find.textContaining('quatre temps'), findsNothing);
    expect(find.text('Lue par une voix IA'), findsNothing);
    expect(find.textContaining('environ'), findsNothing, reason: 'a length is "5 min"');

    // The first lesson of the route stands out, with the only filled purple button of the page.
    final first = route.first.titleIn('fr')!;
    expect(onPage('LEÇON 1'), findsOneWidget);
    expect(onPage(first), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('audio-next')), matching: find.text(first)), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Écouter : ${RegExp.escape(first)}\\. .*Leçon 1\$')), findsOneWidget);
    expect(
      find.descendant(of: page, matching: find.byWidgetPredicate((w) => w is Container && (w.decoration as BoxDecoration?)?.color == storyPurple)),
      findsOneWidget,
      reason: 'one screen, one action',
    );
    // Nothing was practised: the recall has nothing to ask, so it is not drawn. Every conversation at once is.
    expect(find.byKey(const ValueKey('audio-recall')), findsNothing);
    expect(onPage('Tout écouter'), findsOneWidget);
    expect(onPage(route[1].titleIn('fr')!), findsOneWidget, reason: 'the other lessons follow, in the order of the route');
    expect(t.getTopLeft(onPage(route[1].titleIn('fr')!)).dy, lessThan(t.getTopLeft(onPage(route[2].titleIn('fr')!)).dy));
    await _fits(t, 'Écouter, nothing heard');

    // What the badge means waits behind it.
    await _tap(t, find.byKey(const ValueKey('audio-voice')));
    expect(find.text('Les leçons sont lues par une voix IA.'), findsOneWidget);
    expect(find.textContaining('quatre temps'), findsOneWidget);
    await _fits(t, 'Écouter, about the voice');
    await _tap(t, find.text('Compris'));
    expect(find.text('Les leçons sont lues par une voix IA.'), findsNothing);

    await _tap(t, find.byKey(const ValueKey('audio-next')));
    expect(c.read(appRouterProvider).state.matchedLocation, '/audio/${route.first.key}');

    // Two lessons heard and a few phrases practised: the third lesson is next, the first two are ticked in the
    // list, and the recall has something to ask.
    for (final m in route.take(3)) {
      app.completeEpisode(m.key, {for (final e in m.learnerExpressions.take(2)) e.id: ReviewRating.good});
    }
    c.read(audioListenedProvider.notifier)
      ..markListened(course.id, route[0].key)
      ..markListened(course.id, route[1].key);
    await _go(t, c, '/');
    await _go(t, c, '/audio');
    expect(onPage('LEÇON 3'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('audio-next')), matching: find.text(route[2].titleIn('fr')!)), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Écouter : ${RegExp.escape(first)}\\. .*\\. Écoutée\$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Écouter : ${RegExp.escape(route[1].titleIn('fr')!)}\\. .*\\. Écoutée\$')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Écouter : ${RegExp.escape(route[3].titleIn('fr')!)}\\. [^É]*\$')), findsOneWidget, reason: 'not heard yet');
    expect(onPage('De mémoire'), findsOneWidget);
    expect(t.getCenter(onPage('De mémoire')).dx, lessThan(t.getCenter(onPage('Tout écouter')).dx), reason: 'side by side');
    expect(t.getSize(find.byKey(const ValueKey('audio-recall'))).height, t.getSize(find.byKey(const ValueKey('audio-all'))).height);
    await _fits(t, 'Écouter, two lessons heard');

    await _tap(t, onPage('De mémoire'));
    expect(c.read(appRouterProvider).state.matchedLocation, '/audio/mix/recall');
    await _go(t, c, '/audio');
    await _tap(t, onPage('Tout écouter'));
    expect(c.read(appRouterProvider).state.matchedLocation, '/audio/mix/conversations');

    // Every lesson heard: the first one is offered again, ticked.
    for (final m in course.missions) {
      c.read(audioListenedProvider.notifier).markListened(course.id, m.key);
    }
    await _go(t, c, '/audio');
    expect(onPage('LEÇON 1'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Écouter : ${RegExp.escape(first)}\\. .*\\. Écoutée\\. Leçon 1\$')), findsOneWidget);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Écouter on small phones, in the dark and without Melo: every name is whole and nothing overflows', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, size: const Size(320, 568), journey: _basics);
    final app = c.read(appStateProvider.notifier);
    final course = c.read(appStateProvider).activeCourse!;
    final route = c.read(appStateProvider).learner.journey!.itinerary(course);
    for (final m in route.take(3)) {
      app.completeEpisode(m.key, {for (final e in m.learnerExpressions.take(2)) e.id: ReviewRating.good});
    }
    c.read(audioListenedProvider.notifier).markListened(course.id, route[0].key);
    await _go(t, c, '/');
    app
      ..setDarkMode(true)
      ..setMascot(false);
    await _frames(t);
    for (final size in const [Size(320, 568), Size(360, 640), Size(390, 844)]) {
      t.view.physicalSize = size;
      await _go(t, c, '/');
      await _go(t, c, '/audio');
      // The whole list, down to its last lesson, without a layout error.
      await t.drag(find.descendant(of: find.byType(AudioLibraryScreen), matching: find.byType(Scrollable)).first, const Offset(0, -4000));
      await _frames(t);
      expect(t.takeException(), isNull, reason: '$size, at the end of the list');
      await _go(t, c, '/');
      await _go(t, c, '/audio');
      expect(find.byKey(const ValueKey('audio-recall')), findsOneWidget, reason: '$size');
      expect([
        for (final name in find.descendant(of: find.byType(AudioLibraryScreen), matching: find.byType(Text)).evaluate())
          if ((name.renderObject! as RenderParagraph).didExceedMaxLines) (name.widget as Text).data,
      ], isEmpty, reason: 'cut short at $size');
      await _fits(t, 'Écouter, $size');
    }
    semantics.dispose();
  });

  testWidgets('Bienvenue is Melo, one line and one purple button; the language is a switch of two letters', (t) async {
    final semantics = t.ensureSemantics();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    c.read(appStateProvider.notifier).setReduceMotion(true);
    await _frames(t);
    final page = find.byType(WelcomeScreen);
    bool selected(String name) => t.widget<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == name)).properties.selected!;

    expect(find.text('Apprenez une langue en la pratiquant'), findsOneWidget);
    expect(find.text('De vraies situations. Toujours gratuit.'), findsOneWidget);
    expect(find.descendant(of: page, matching: find.byType(MeloWidget)), findsOneWidget);
    // Nothing else to read and nothing to answer yet: three texts and a switch.
    expect(find.descendant(of: page, matching: find.byType(Text)), findsNWidgets(5), reason: 'the title, the line, the button, FR and EN');
    expect(find.text('Quelle forme utilisez-vous ?'), findsNothing, reason: 'asked with the first name');
    expect(find.descendant(of: page, matching: find.byType(SegmentedButton<String>)), findsNothing);
    expect(
      find.descendant(of: page, matching: find.byWidgetPredicate((w) => w is TactileButton && w.color == storyPurple)),
      findsOneWidget,
      reason: 'one screen, one action',
    );

    // The language: two letters each, the whole name for a screen reader, and a tap switches the app.
    expect(t.getTopLeft(find.text('FR')).dx, lessThan(t.getTopLeft(find.text('EN')).dx));
    expect(find.bySemanticsLabel('Langue de l’application'), findsOneWidget);
    expect(selected('Français'), isTrue);
    expect(selected('English'), isFalse);
    await _fits(t, 'Bienvenue');
    await _tap(t, find.byKey(const ValueKey('language-en')));
    expect(c.read(appStateProvider).uiLanguage, 'en');
    expect(find.text('Learn a language by using it'), findsOneWidget);
    expect(find.text('Real situations. Always free.'), findsOneWidget);
    expect(find.text('Choose a course'), findsOneWidget);
    expect(find.bySemanticsLabel('App language'), findsOneWidget);
    expect(selected('English'), isTrue);
    expect(t.getTopLeft(find.text('FR')).dx, lessThan(t.getTopLeft(find.text('EN')).dx), reason: 'the letters keep their places');
    await _tap(t, find.byKey(const ValueKey('language-fr')));
    expect(find.text('Choisir un cours'), findsOneWidget);

    await _tap(t, find.text('Choisir un cours'));
    expect(c.read(appRouterProvider).state.matchedLocation, '/welcome/courses');
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('Bienvenue on the smallest phone, at twice the text size, in the dark and without Melo', (t) async {
    final semantics = t.ensureSemantics();
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    final app = c.read(appStateProvider.notifier)..setReduceMotion(true);
    await _frames(t);
    final page = find.byType(WelcomeScreen);
    Future<void> whole(String when) async {
      expect([
        for (final text in find.descendant(of: page, matching: find.byType(Text)).evaluate())
          if ((text.renderObject! as RenderParagraph).didExceedMaxLines) (text.widget as Text).data,
      ], isEmpty, reason: 'cut short, $when');
      expect(find.text('Choisir un cours').hitTestable(), findsOneWidget, reason: when);
      await _fits(t, 'Bienvenue, $when');
    }

    await whole('320 by 568');
    // One line under the title where the phone allows it.
    t.view.physicalSize = const Size(390, 844);
    await _frames(t);
    expect(t.getSize(find.text('De vraies situations. Toujours gratuit.')).height, lessThan(30));
    t.view.physicalSize = const Size(320, 568);
    app.setDarkMode(true);
    await _frames(t);
    await whole('in the dark');
    app.setMascot(false);
    await _frames(t);
    expect(find.descendant(of: page, matching: find.byType(DecoratedBox)).evaluate().where((e) => (e.widget as DecoratedBox).decoration is BoxDecoration && ((e.widget as DecoratedBox).decoration as BoxDecoration).shape == BoxShape.circle), isEmpty, reason: 'no empty disc where Melo stood');
    await whole('without Melo');
    app.setMascot(true);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    await _frames(t);
    // The page scrolls rather than overflow; the button is reached by scrolling.
    expect(t.takeException(), isNull, reason: 'twice the text size');
    await t.ensureVisible(find.text('Choisir un cours'));
    await _frames(t);
    await _tap(t, find.text('Choisir un cours'));
    expect(c.read(appRouterProvider).state.matchedLocation, '/welcome/courses');
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the name step of a first run asks the form too, under the first name, and saves it', (t) async {
    final semantics = t.ensureSemantics();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(await testApp(adventure: true));
    final c = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
    final app = c.read(appStateProvider.notifier)
      ..setReduceMotion(true)
      ..enroll('russian', 'fr');
    c.read(appRouterProvider).go(arrivalRoute(state: c.read(appStateProvider), firstRun: true, next: '/'));
    await _frames(t);
    final name = t.getTopLeft(find.text('Comment vous appelez-vous ?')).dy;
    final form = t.getTopLeft(find.text('Quelle forme utilisez-vous ?')).dy;
    final script = t.getTopLeft(find.text('Comment l’écrire ?')).dy;
    expect(name, lessThan(form));
    expect(form, lessThan(script));
    expect(find.text('Ce choix règle les accords des phrases où vous parlez de vous.'), findsOneWidget);
    await _fits(t, 'the name step');
    await _tap(t, find.text('Masculin'));
    expect(c.read(appStateProvider).learner.speakerForm, SpeakerForm.masculine);
    await t.enterText(find.byType(TextField), 'Alex');
    await _frames(t);
    await _tap(t, find.text('C’est parti'));
    expect(c.read(appStateProvider).learner.firstName, 'Alex');
    expect(c.read(appStateProvider).learner.speakerForm, SpeakerForm.masculine);
    expect(c.read(appRouterProvider).state.matchedLocation, '/journey');

    // A course added later asks only what is new (how it is written): the form was answered once.
    app.enroll('arabic-moroccan', 'fr');
    c.read(appRouterProvider).go(arrivalRoute(state: c.read(appStateProvider), firstRun: false, next: '/'));
    await _frames(t);
    if (find.byType(ArrivalScreen).evaluate().isNotEmpty) {
      expect(find.text('Quelle forme utilisez-vous ?'), findsNothing);
      expect(find.text('Comment vous appelez-vous ?'), findsNothing);
    }
    expect(t.takeException(), isNull);
    semantics.dispose();
  });
}
