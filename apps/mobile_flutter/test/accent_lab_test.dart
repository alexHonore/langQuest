@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/backend/pronunciation_report.dart';
import 'package:langquest_mobile/core/backend/pronunciation_coach.dart';
import 'package:langquest_mobile/core/audio/word_clips.dart';
import 'package:langquest_mobile/features/accent_lab/mouth_diagram.dart';
import 'package:langquest_mobile/features/accent_lab/lab_clips.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';
import 'package:langquest_mobile/features/accent_lab/accent_catalog.dart';
import 'package:langquest_mobile/features/accent_lab/accent_choice.dart';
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

// Each screen owns and disposes its player. Share only the observations.
class _Playback {
  final played = <String>[];
  final rates = <double>[];
  FakeClipPlayer make() => _Player(this);
}

class _Player extends FakeClipPlayer {
  _Player(this.log) : super(instant: true);
  final _Playback log;

  @override
  Future<void> play(String url, {double rate = 1}) {
    log.played.add(url);
    log.rates.add(rate);
    return super.play(url, rate: rate);
  }
}

class _FailOnce extends FakeClipPlayer implements CheckedClipPlayer, ClipPreloader {
  final prepared = <String>[];

  @override
  void preload(String url) => prepared.add(url);

  @override
  Future<bool> playChecked(String url, {double rate = 1}) async {
    played.add(url);
    rates.add(rate);
    return played.length > 1;
  }
}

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

Future<ProviderContainer> _open(
  WidgetTester t, {
  _Playback? player,
  FakeTake? take,
  _Device? device,
  FakeChecker? checker,
  FakeReporter? reporter,
  bool adventure = true,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(adventure: adventure),
        speechServiceProvider.overrideWithValue(device ?? _Device()),
        clipPlayerFactoryProvider.overrideWithValue(player?.make),
        takeRecorderFactoryProvider.overrideWithValue(take == null ? null : () => FakeRecorder(take: take)),
        if (reporter != null) pronunciationReporterProvider.overrideWithValue(reporter),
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

  test('prepare both recordings, recover with the same regional voice and respect cancellation', () async {
    final accent = accentsFor('english', 'fr').last;
    final clips = LabClips(accent, accent.sounds.first);
    final player = _FailOnce();
    final speech = SpeechService();
    clips.prepare(player);
    expect(player.prepared, [clips.normal, clips.slow]);
    expect(player.played, isEmpty);
    expect(await clips.play(player, speech, slowly: true), isTrue);
    expect(player.played, [clips.slow, clips.normal]);
    expect(player.rates, [1, 0.72]);
    final cancelled = _FailOnce();
    final attempt = clips.play(cancelled, speech, slowly: false);
    await speech.stop();
    expect(await attempt, isTrue);
    expect(cancelled.played, [clips.normal]);
    player.dispose();
    cancelled.dispose();
  });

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
        final rounds = model.rounds(track);
        expect(rounds, hasLength(3));
        expect(rounds.expand((s) => s).map(model.keyFor).toSet(), hasLength(12));
        expect(rounds.expand((s) => s).map((s) => s.line).toSet(), hasLength(12));
        for (final sounds in rounds) {
          expect(sounds, hasLength(4));
          for (final items in [sounds.map((s) => s.ipa), sounds.map((s) => s.gesture), sounds.map((s) => s.line)]) {
            expect(items.toSet(), hasLength(4), reason: model.locale);
          }
          for (final s in sounds) {
            expect(s.line, contains(s.focus));
            if (course.track.primaryScript != 'Latn') expect(s.reading, contains(s.latinFocus!));

            final line = course.missions.expand((m) => m.expressions).where((e) => e.text == s.line && testBundle.voices.clipOf(e.id) != null);
            expect(line, isNotEmpty, reason: '$track: ${s.line}');
            expect(File(testBundle.voices.clipOf(line.first.id)!).lengthSync(), greaterThan(0));
          }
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
    final player = _Playback();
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
    expect(player.played.single, endsWith('-slow.mp3'));
    expect(player.rates.single, 1);
    await t.ensureVisible(find.byType(HoldButton));
    await t.pumpAndSettle();
    await t.longPress(find.byType(HoldButton));
    await t.pumpAndSettle();
    expect(checker.checked, isEmpty);
    await _tap(t, find.byTooltip('Écouter votre enregistrement'));
    expect(take.plays, 1);
    await _tap(t, find.text('Suivant'));
    expect(take.disposed, isTrue);
    expect(find.text('1 / 4'), findsOneWidget);
    expect(find.text('[θ]'), findsOneWidget);
    await _tap(t, find.text('États-Unis'));
    await _tap(t, find.text('Sud de l’Angleterre'));
    expect(find.text('0 / 4'), findsOneWidget);
    expect(find.text('[ɑː]'), findsOneWidget);
    await _tap(t, find.text('Écouter'));
    expect(device.calls, isEmpty);
    expect(player.played, hasLength(2));
    expect(player.played.last, endsWith(labClip('en-GB', 'Is it far?', slow: false)));
    expect(c.read(appStateProvider).activeCourse!.track.voiceLocale, original);
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
  });

  testWidgets('Play opens real speech practice. Review all takes once and retry only the flagged phrase', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    PronunciationReport report(String key, List<KeptTake> takes, bool redo) => PronunciationReport(
      missionKey: key,
      score: null,
      band: PronunciationBand.clearAccent,
      at: DateTime.now(),
      lines: [
        for (final (i, take) in takes.indexed)
          ReportLine(
            phraseId: take.phraseId,
            feedback: PronunciationFeedback(
              score: null,
              band: i == 1 ? PronunciationBand.hardToUnderstand : PronunciationBand.nativeLike,
              matchesTarget: i != 1,
              tip: i == 1 ? 'Reprenez le début du mot.' : '',
            ),
          ),
      ],
    );
    final reporter = FakeReporter([report, report]);
    final c = await _open(t, player: _Playback(), take: FakeTake(), reporter: reporter);
    c.read(appStateProvider.notifier)
      ..enroll('russian', 'fr')
      ..setJourney(_journey);
    c.read(appRouterProvider).go('/play');
    await t.pumpAndSettle();
    await _tap(t, find.text('Accent Lab'));
    expect(find.byType(MouthDiagram), findsOneWidget);
    final sounds = c.read(appStateProvider).lab!.sounds;
    expect(find.text('Suivant'), findsNothing);
    Future<void> record(bool last) async {
      await t.longPress(find.byType(HoldButton));
      await t.pumpAndSettle();
      await _tap(t, find.text(last ? 'Vérifier mes prises' : 'Suivant'));
    }

    for (var i = 0; i < 4; i++) {
      await record(i == 3);
    }
    expect(reporter.calls, isEmpty);
    await _tap(t, find.text('Envoyer pour analyse'));
    expect(reporter.calls.single.takes, hasLength(4));
    expect(reporter.calls.single.missionKey, accentLabReportKey);
    expect(find.text('Réussi'), findsNWidgets(3));
    expect(find.text('À reprendre'), findsOneWidget);
    await _tap(t, find.text('À reprendre'));
    expect(find.text('Reprenez le début du mot.'), findsOneWidget);
    await _tap(t, find.text('Bilan de la série'));
    await _tap(t, find.text('Reprendre les sons manqués'));
    expect(find.text('[${sounds[1].ipa}]'), findsOneWidget);
    await record(true);
    await _tap(t, find.text('Envoyer pour analyse'));
    expect(reporter.calls.last.takes.single.phraseId, reporter.calls.first.takes[1].phraseId);
    expect(find.text('Réussi'), findsNWidgets(4));
    await _tap(t, find.text('Série suivante'));
    expect(find.text('Série 2 sur 3'), findsOneWidget);
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
    expect(c.read(appStateProvider).learner.journey!.visits, isEmpty);
    expect(c.read(gameStatsProvider), isEmpty);
    expect(c.read(missionTakesProvider), isEmpty);
  });

  testWidgets('an unavailable check keeps all four recordings for local comparison and never guesses a result', (t) async {
    final player = _Playback();
    final reporter = FakeReporter([(key, takes, redo) => null]);
    final c = await _open(t, player: player, take: FakeTake(), reporter: reporter);
    c.read(appStateProvider.notifier)
      ..enroll('lingala', 'fr')
      ..setJourney(_journey);
    c.read(appRouterProvider).go('/accent-lab');
    await t.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await t.longPress(find.byType(HoldButton));
      await t.pumpAndSettle();
      await _tap(t, find.text(i == 3 ? 'Vérifier mes prises' : 'Suivant'));
    }
    await _tap(t, find.text('Envoyer pour analyse'));
    expect(find.textContaining('Analyse indisponible'), findsOneWidget);
    await _tap(t, find.text('Comparer sur cet appareil'));
    for (var i = 0; i < 4; i++) {
      await _tap(t, find.text('Ma voix'));
      expect(player.played.last, startsWith('data:audio/wav'));
      await _tap(t, find.text(i == 2 ? 'À reprendre' : 'Réussi'));
    }
    expect(find.text('Mon autoévaluation'), findsOneWidget);
    expect(find.text('Réussi'), findsNWidgets(3));
    expect(reporter.calls, hasLength(1));
  });

  testWidgets('phone layouts and speaker controls work with no installed Russian voice', (t) async {
    final player = _Playback();
    final c = await _open(t, player: player, take: FakeTake());
    c.read(appStateProvider.notifier)
      ..enroll('russian', 'fr')
      ..setJourney(_journey);
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    for (final size in [const Size(393, 790), const Size(360, 640), const Size(320, 568)]) {
      t.view.physicalSize = size;
      for (final route in ['/', '/play', '/play/abc/numbers', '/play/abc/days', '/play/abc/colors', '/play/abc/directions', '/accent-lab']) {
        c.read(appRouterProvider).go(route);
        await t.pumpAndSettle();
        for (final s in t.stateList<ScrollableState>(find.byType(Scrollable))) {
          if (s.position.axis == Axis.vertical) expect(s.position.maxScrollExtent, lessThan(.5), reason: '$size $route');
        }
        if (route.startsWith('/play/abc/')) {
          await _tap(t, find.byTooltip('Écouter le mot').first);
          expect(player.played.last, contains('assets/sounds/words/russian-'));
          if (route.endsWith('numbers')) expect(player.played.last, endsWith(wordClip('russian', 'ноль')));
          if (route.endsWith('days')) expect(player.played.last, endsWith(wordClip('russian', 'понедельник')));
          for (var i = 1; i < (route.endsWith('numbers') ? 3 : 2); i++) {
            await _tap(t, find.byTooltip('Série suivante'));
            for (final scroll in t.stateList<ScrollableState>(find.byType(Scrollable))) {
              if (scroll.position.axis == Axis.vertical) expect(scroll.position.maxScrollExtent, lessThan(.5), reason: 'next $size $route');
            }
            await _tap(t, find.byTooltip('Écouter le mot').last);
          }
        }
      }
    }
  });

  testWidgets('all 84 pilot phrases can be practised without page movement', (t) async {
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 640);
    final c = await _open(t, player: _Playback(), take: FakeTake());
    final overflow = <String>[];
    for (final track in _tracks) {
      c.read(appStateProvider.notifier)
        ..enroll(track, 'fr')
        ..setJourney(_journey);
      c.read(appRouterProvider).go('/accent-lab');
      await t.pumpAndSettle();
      final rounds = c.read(appStateProvider).lab!.rounds(track);
      for (final (i, round) in rounds.indexed) {
        if (i > 0) await _tap(t, find.byTooltip('Série suivante'));
        for (final sound in round) {
          await _tap(t, find.byKey(ValueKey('drill-${sound.ipa}')));
          expect(find.byType(MouthDiagram), findsOneWidget);
          expect(find.text('Écouter'), findsOneWidget);
          expect(find.byType(HoldButton), findsOneWidget);
          for (final scroll in t.stateList<ScrollableState>(find.byType(Scrollable))) {
            if (scroll.position.axis == Axis.vertical && scroll.position.maxScrollExtent > .5) {
              overflow.add('$track ${sound.line} ${scroll.position.maxScrollExtent.round()}');
            }
          }
        }
      }
    }
    expect(overflow, isEmpty);
  });

  testWidgets('a silent recording cannot advance or be submitted', (t) async {
    final reporter = FakeReporter([]);
    final c = await _open(t, player: _Playback(), take: FakeTake(peakLevelDb: -60), reporter: reporter);
    c.read(appStateProvider.notifier)
      ..enroll('english', 'fr')
      ..setJourney(_journey);
    c.read(appRouterProvider).go('/accent-lab');
    await t.pumpAndSettle();
    await t.longPress(find.byType(HoldButton));
    await t.pumpAndSettle();
    expect(find.textContaining('Je n’ai rien entendu'), findsOneWidget);
    expect(find.text('Suivant'), findsNothing);
    expect(c.read(appStateProvider).learner.activeEnrollment!.labPractice, isEmpty);
    expect(reporter.calls, isEmpty);
  });

  testWidgets('both lab entry points are hidden and guarded for another source or target', (t) async {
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

  testWidgets('Classic plays both local takes at full speed for each accent, even with matching device voices', (t) async {
    final player = _Playback();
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
      for (final accent in accentsFor(track, 'fr')) {
        if (!accent.courseAudio) {
          await _tap(t, find.text(c.read(appStateProvider).lab!.fr));
          await _tap(t, find.byKey(ValueKey('accent-${accent.locale}')));
        }
        expect(find.text('0 / 4'), findsOneWidget);
        for (final sound in accent.sounds) {
          await _tap(t, find.byKey(ValueKey('drill-${sound.ipa}')));
          expect(find.text('[${sound.ipa}]'), findsOneWidget);
          for (final slow in [false, true]) {
            await _tap(t, find.text(slow ? 'Lentement' : 'Écouter'));
            expect(player.played.last, endsWith(labClip(accent.locale, sound.line, slow: slow)));
            expect(player.rates.last, 1);
          }
        }
        expect(find.text('0 / 4'), findsOneWidget);
        expect(c.read(learnerStoreProvider).load().activeEnrollment!.labPractice, isEmpty);
      }
    }
    expect(player.played.toSet(), hasLength(112));
    expect(device.calls, isEmpty);
    expect(c.read(appStateProvider).learner.courses, isEmpty);
    expect(c.read(appStateProvider).learner.xpTotal, 0);
  });

  testWidgets('large text on a narrow device, all pilot courses, script choices and accessible controls', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = await _open(t, player: _Playback());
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
