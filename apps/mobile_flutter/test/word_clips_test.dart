@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/features/adventure/scene_words.dart';
import 'package:langquest_mobile/features/adventure/word_bank.dart';
import 'package:langquest_mobile/features/adventure/word_clips.g.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'support.dart';

/// Every picture word of every course must be heard, whatever voices the device has: «Меня» and «Меня зовут» were once
/// silent, because no course line says them alone and the device had no Russian voice.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  final tracks = {...sceneVocabulary.keys, 'chinese-mandarin'};

  testWidgets('the Russian name cards «Меня» and «Меня зовут» play their own recordings', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final players = <FakeClipPlayer>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          ...await testOverrides(adventure: true),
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
      ..setJourney(Journey(level: StartingLevel.beginner, goal: Goal.everyday));
    c.read(appRouterProvider).go('/episode/russian_greet_and_introduce?continued=1');
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Меня зовут'), findsOneWidget);
    for (final (i, word) in ['Меня', 'Меня зовут'].indexed) {
      await t.tap(find.byKey(ValueKey('word-card-$i')));
      await t.pump();
      expect(players.expand((p) => p.played).last, endsWith(wordClip('russian', word)!.substring('assets/'.length)), reason: word);
    }
    expect(t.takeException(), isNull);
  });

  test('every word of every deck, reply chunk and feminine form has a bundled recording', () {
    final missing = <String>[];
    for (final track in tracks) {
      for (final form in SpeakerForm.values) {
        for (final word in SceneWords.glossary(track, form)) {
          if (wordClip(track, word.text) == null) missing.add('$track «${word.text}» (${form.name})');
        }
      }
    }
    expect(missing, isEmpty, reason: 'run `pnpm --filter @langquest/scripts synthesize-word-audio`');
  });

  test('each deck card resolves to a recording, the Russian name words included', () {
    for (final track in tracks) {
      final bank = sceneVocabulary[track == 'chinese-mandarin' ? 'chinese-simplified' : track]!;
      for (final form in SpeakerForm.values) {
        for (final blueprint in bank.keys.where((k) => !k.contains('/'))) {
          for (final deck in SceneWords.forScene(track, blueprint, basics: blueprint == 'foundations', full: true, form: form)) {
            for (var i = 0; i < deck.words.length; i++) {
              expect(deck.clipFor(track, i) ?? deck.recordingFor(track, i), isNotNull, reason: '$track ${deck.key} «${deck.words[i].text}»');
            }
          }
        }
      }
    }
    final greet = SceneWords.forScene('russian', 'greet_and_introduce').single;
    expect([for (var i = 0; i < greet.words.length; i++) greet.words[i].text], ['Меня', 'Меня зовут']);
    expect([for (var i = 0; i < greet.words.length; i++) greet.recordingFor('russian', i)], everyElement(startsWith('assets/sounds/words/')));
  });

  test('every mapped clip is a bundled file and every bundled clip is mapped', () {
    final mapped = {for (final words in wordClips.values) ...words.values};
    for (final file in mapped) {
      expect(File(file).existsSync(), isTrue, reason: file);
      expect(File(file).lengthSync(), greaterThan(1000), reason: file);
    }
    final bundled = Directory('assets/sounds/words').listSync().whereType<File>().where((f) => f.path.endsWith('.mp3') && !f.path.endsWith('.take.mp3')).map((f) => 'assets/sounds/words/${f.uri.pathSegments.last}');
    expect(bundled.toSet().difference(mapped), isEmpty);
  });

  test('a word is found despite punctuation or case, and the mainland Mandarin course shares the Simplified clips', () {
    final clip = wordClip('russian', 'Меня');
    expect(clip, isNotNull);
    expect(wordClip('russian', 'меня!'), clip);
    expect(wordClip('chinese-mandarin', '拿铁'), wordClip('chinese-simplified', '拿铁'));
    expect(wordClip('klingon', 'Меня'), isNull);
    expect(wordClip('russian', '…'), isNull);
  });
}
