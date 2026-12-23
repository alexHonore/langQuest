// The simplified Adventure screens, as the learner meets them: Home with one purple action, the pathway that holds
// every replay, three ways to answer that never change place, a verdict in a few words, and an end screen with what
// was earned, what was said and what comes next.
@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/theme/glass.dart';
import 'package:langquest_mobile/features/adventure/episode_cards.dart';
import 'package:langquest_mobile/features/adventure/pathway_screen.dart';
import 'package:langquest_mobile/features/adventure/story_widgets.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/features/learn/mission_path_screen.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/features/mascot/melo_widget.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'recording_fakes.dart';
import 'support.dart';

const _cafe = 'russian_cafe_order_drink';
const _fresh = Journey(level: StartingLevel.beginner, goal: Goal.everyday);
final _basics = _fresh.visit('first/${Journey.basicsKey}/done');
final _played = _basics.visit('episode/$_cafe');

const _missed = SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'Чай');
const _understood = SpeechVerdict(SpeechVerdictKind.understood);

Future<void> _frames(WidgetTester t) async {
  for (var i = 0; i < 11; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The app for an Adventure learner of Russian from French, on a phone of [size].
Future<ProviderContainer> _app(WidgetTester t, {Size size = const Size(390, 844), Journey journey = _fresh, SpeechChecker? checker}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: true),
        speechCheckerProvider.overrideWithValue(checker),
        takeRecorderFactoryProvider.overrideWithValue(() => FakeRecorder(take: FakeTake())),
        clipPlayerFactoryProvider.overrideWithValue(() => FakeClipPlayer(instant: true)),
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

  testWidgets('the pathway names each episode once and holds every way to play one again', (t) async {
    final semantics = t.ensureSemantics();
    final c = await _app(t, journey: _played);
    await _go(t, c, '/missions');
    expect(find.byType(PathwayScreen), findsOneWidget);
    expect(find.byTooltip('Retour à l’accueil'), findsOneWidget);
    expect(find.byKey(const ValueKey('path-basics')), findsOneWidget);
    expect(find.bySemanticsLabel('Rejouer : Commander au café'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Continuer : .+')), findsOneWidget);
    await _fits(t, 'pathway');

    // An episode already played is not replayed at once: the learner picks how.
    await _tap(t, find.text('Commander au café'));
    expect(find.text('Rejouer la scène'), findsOneWidget);
    expect(find.text('Conversation complète'), findsOneWidget);
    expect(find.byType(StoryWay), findsNWidgets(2));
    await _fits(t, 'pathway, the ways to replay');
    await _tap(t, find.byKey(const ValueKey('again-whole')));
    expect(find.byType(PathwayScreen), findsNothing);
    expect(find.byType(MissionPathScreen), findsOneWidget);
    semantics.dispose();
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
    expect(find.bySemanticsLabel(RegExp(r'^Ensuite · Épisode 2\. .+')), findsOneWidget);
    expect(find.descendant(of: forward, matching: find.text('Continuer')), findsOneWidget);
    expect((t.getRect(forward), t.getRect(back)), place);
    expect(find.byTooltip('Fermer'), findsOneWidget);
    expect(find.byTooltip('Son'), findsNothing);
    await _fits(t, 'the end of an episode');

    // The square button opens the ways to go back over the episode.
    await _tap(t, find.byTooltip('Rejouer cet épisode'));
    expect(find.text('Façons de rejouer'), findsOneWidget);
    expect(find.text('Essayer de mémoire'), findsOneWidget);
    expect(find.text('Essayer le dialogue complet'), findsOneWidget);
    await _fits(t, 'the end of an episode, the ways to replay');
    semantics.dispose();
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
}
