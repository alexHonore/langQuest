@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/features/games/moscow/dialogue.dart';
import 'package:langquest_mobile/features/games/moscow/guest.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';

import 'call_fakes.dart';
import 'moscow_test.dart' show enter, frames, freedom, press, russian, send, settings;

/// What counts as the right answer in Balade à Moscou, said or typed.
void main() {
  bool hears(String expected, String transcript) => Reply(cityPhrase(expected, ''), 'end').accepts(spokenWords(transcript));

  test('a number heard in figures is the number that was said', () {
    expect(hears('До метро идти десять минут.', 'До метро идти 10 минут'), isTrue);
    expect(hears('Следующий в десять пятнадцать.', 'Следующий в 10:15.'), isTrue);
    expect(hears('Мне нужен размер сорок.', 'Мне нужен размер 40'), isTrue);
    expect(hears('Счёт два — один.', 'Счёт 2:1'), isTrue);
    expect(hears('Третий ряд, места пять и шесть.', '3-й ряд, места 5 и 6'), isTrue);
    expect(hears('Обход добавит к пути метров триста.', 'Обход добавит к пути метров 300'), isTrue);
    expect(hears('десять', '10'), isTrue);
    expect(figures('сто двадцать пять рублей'), '125 рублей');
    expect(figures('двадцать пять и десять пятнадцать'), '25 и 10 15');
    // Another number is still another answer.
    expect(hears('До метро идти десять минут.', 'До метро идти 12 минут'), isFalse);
    // Written out in full, the words are compared as words.
    expect(hears('Один номер на две ночи.', 'Одна номер на два ночи'), isFalse);
  });

  test('every mission sentence with a number accepts it in figures', () {
    var withNumbers = 0;
    for (final a in adventures) {
      final words = spokenWords(a.ru), digits = figures(words);
      if (digits == words) continue;
      withNumbers++;
      expect(hears(a.ru, digits), isTrue, reason: '${a.id} ${a.ru} / $digits');
    }
    expect(withNumbers, greaterThan(25));
  });

  test('a Latin answer counts with or without its soft-sign apostrophes', () {
    const reply = Reply(Phrase('Маленький, пожалуйста.', "Malen'kiy, pozhaluysta.", ''), 'end');
    expect(reply.accepts(spokenWords('Malenkiy, pozhaluysta')), isTrue);
    expect(reply.accepts(spokenWords("malen'kiy pozhaluysta")), isTrue);
    expect(reply.accepts(spokenWords('Bolshoy, pozhaluysta')), isFalse);
    expect(sameWords("Dobryy den'!", 'dobryy den'), isTrue);
  });

  test('level 2 accepts whichever listed choice is said, not only the highlighted one', () {
    final d = StreetDialogue(Neighbor.dima, russian, level: 2);
    final replies = d.exchange.replies;
    expect(replies.length, greaterThan(1));
    expect(d.respond(replies[1].phrase.ru, level: 2), isTrue);
    expect(d.retry, isFalse);
  });

  test('a mission said word by word takes the rest of the sentence at any point, and keeps a bare preposition with its word', () {
    final phrase = cityPhrase('Мне нравится пирог с вишней.', '');
    expect(missionWords(phrase.ru), ['Мне', 'нравится', 'пирог', 'с вишней.']);
    expect(missionWords('В шесть утра, пожалуйста.'), ['В шесть', 'утра,', 'пожалуйста.']);
    var d = StreetDialogue(Neighbor.olga, russian, practice: phrase, level: 1);
    expect(d.parts, 4);
    expect(d.respond('Мне', level: 1), isTrue);
    expect(d.part, 1);
    // The whole sentence, heard in the bubble, after the first word.
    expect(d.respond('Мне нравится пирог с вишней', level: 1), isTrue);
    expect(d.exchange.finished, isTrue);

    d = StreetDialogue(Neighbor.olga, russian, practice: phrase, level: 1);
    d.respond('мне', level: 1);
    // The next two words in one take.
    expect(d.respond('нравится пирог', level: 1), isTrue);
    expect(d.part, 3);
    expect(d.exchange.finished, isFalse);
    // A word that is not next is still refused.
    expect(d.respond('пирог', level: 1), isFalse);
    expect(d.respond('с вишней', level: 1), isTrue);
    expect(d.exchange.finished, isTrue);
  });

  test('choosing to speak half-way goes on from the word reached in the Carnet', () {
    final phrase = cityPhrase('Мне нравится пирог с вишней.', '');
    final d = StreetDialogue(Neighbor.olga, russian, practice: phrase, level: 1)..resume(2);
    expect(d.stepLabel, '3/4');
    expect(d.exchange.replies.single.phrase.ru, 'пирог');
    expect(d.respond('пирог', level: 1), isTrue);
    expect(d.respond('с вишней', level: 1), isTrue);
    expect(d.exchange.finished, isTrue);
    // Never past the last word, and nothing to carry into a free answer.
    expect((StreetDialogue(Neighbor.olga, russian, practice: phrase, level: 1)..resume(9)).stepLabel, '4/4');
    expect((StreetDialogue(Neighbor.olga, russian, practice: phrase, level: 3)..resume(2)).part, 0);
  });

  testWidgets('a typed answer is never captioned as heard', (t) async {
    final guest = GuestPractice(Uri.https('pilot.test'), MockClient((r) async => http.Response('', 500)));
    await enter(t, guest: guest);
    await freedom(t, 5);
    await press(t, 'Parler à Olga');
    await press(t, 'Activités');
    await press(t, 'Jouer avec Ryzhik');
    await t.tap(find.byTooltip('Prononcer cet ordre').first);
    await frames(t);
    expect(find.byKey(const ValueKey('moscow-reply')), findsOneWidget);
    await send(t, 'Привет');
    expect(find.textContaining('Entendu'), findsNothing);
  });

  testWidgets('a signed-in reply that came as text asks no voice for it and shows no audio error', (t) async {
    final player = FakeClipPlayer(instant: true);
    final live = FakeConversationServer(turns: const [ScriptedTurn(reply: 'Я часто здесь гуляю.')]);
    await enter(t, live: live, player: player);
    await press(t, 'Parler à Olga');
    await freedom(t, 5);
    // The opening line is one of the game's own: it has a voice.
    expect(find.text('Lent'), findsOneWidget);
    final before = player.played.length;
    await send(t, 'Вы часто здесь гуляете?');
    expect(find.text('Я часто здесь гуляю.'), findsOneWidget);
    expect(player.played, hasLength(before));
    expect(find.textContaining('indisponible'), findsNothing);
    expect(find.text('Lent'), findsNothing);
    expect(find.byTooltip('Réécouter'), findsNothing);
  });

  testWidgets('a line that arrives while Réglages is open is spoken when it closes', (t) async {
    final player = FakeClipPlayer(instant: true);
    final reply = Completer<http.Response>();
    final guest = GuestPractice(
      Uri.https('pilot.test'),
      MockClient(
        (r) async => r.url.path == '/chat' ? reply.future : http.Response.bytes(List.filled(4800, 1), 200, headers: {'content-type': 'audio/pcm;rate=24000'}),
      ),
    );
    await enter(t, guest: guest, player: player);
    await freedom(t, 5);
    await press(t, 'Parler à Olga');
    await t.enterText(find.byKey(const ValueKey('moscow-reply')), 'Привет');
    await t.testTextInput.receiveAction(TextInputAction.send);
    await t.pump(const Duration(milliseconds: 100));
    await settings(t);
    expect(find.text('Liberté de parole'), findsOneWidget);
    final before = player.played.length;
    reply.complete(
      http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'ru': 'Его зовут Рыжик.',
            'fr': 'Il s’appelle Ryjik.',
            'latin': 'Yego zovut Ryzhik.',
            'speech': {'role': 'olga'},
          }),
        ),
        200,
      ),
    );
    await frames(t);
    // Nothing is said behind the sheet.
    expect(player.played, hasLength(before));
    await t.tap(find.byTooltip('Fermer les réglages'));
    await frames(t);
    expect(find.text('Его зовут Рыжик.'), findsOneWidget);
    expect(player.played.length, greaterThan(before));
  });
}
