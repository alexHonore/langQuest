@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/games/moscow/apartment.dart';
import 'package:langquest_mobile/features/games/moscow/bubble.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/dialogue.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/features/games/moscow/stage.dart';

import 'moscow_test.dart' show closeSettings, enter, frames, freedom, press, send, settings;

final _cyrillic = RegExp('[\u0400-\u04FF]');

/// Every piece of text on screen: labels, rich text, field hints and tooltips.
Iterable<String> _shown(WidgetTester t) sync* {
  for (final text in t.widgetList<RichText>(find.byType(RichText))) {
    yield text.text.toPlainText();
  }
  for (final tip in t.widgetList<Tooltip>(find.byType(Tooltip))) {
    yield tip.message ?? '';
  }
}

void _latinOnly(WidgetTester t, String where) => expect(_shown(t).where(_cyrillic.hasMatch).toList(), isEmpty, reason: 'Cyrillic left $where');

/// The card behind the notebook can name the same thing: press the one on top.
Future<void> _top(WidgetTester t, String label) async {
  final found = find.text(label);
  expect(found, findsWidgets, reason: label);
  await t.ensureVisible(found.last);
  await t.tap(found.last);
  await frames(t);
}

/// Russian in the city is written the way the learner chose for the course in
/// the app: Cyrillic, Latin letters, or both with one leading.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('Latin letters keep capitals and spell Russian the way the course does', () {
    // The same table as tool/moscow/shapes.test.js, which paints the 3D signs.
    const spellings = {
      'КАФЕ': 'KAFE',
      'МОЙ ДОМ': 'MOY DOM',
      'МЕБЕЛЬ': 'MEBEL',
      'ШЛЯПЫ': 'SHLYAPY',
      'ПЛАНЕТАРИЙ': 'PLANETARIY',
      'ПРЕМЬЕРА': 'PREMYERA',
      'АТЕЛЬЕ': 'ATELYE',
      'ТЕПЛОХОД': 'TEPLOKHOD',
      'ПРИЧАЛ  3': 'PRICHAL  3',
      'М': 'M',
      'Доброе утро!': 'Dobroye utro!',
      'Его зовут Рыжик! А я Ольга.': 'Yego zovut Ryzhik! A ya Olga.',
      'Что-нибудь ещё?': 'Chto-nibud yeshchyo?',
      'Chez Camille': 'Chez Camille',
    };
    for (final MapEntry(key: russian, value: latin) in spellings.entries) {
      expect(romanize(russian), latin);
    }
    // The readings the course gives for its own lines are spelt the same.
    for (final p in [StreetDialogue.coffee, StreetDialogue.thanks, StreetDialogue.pet, StreetDialogue.dog, StreetDialogue.teaServed]) {
      expect(romanize(p.ru), p.latin);
    }
    expect(plainLatin('Доброе утро!'), 'dobroe utro!');
    expect(hasCyrillic('5 ₽ · Merci'), isFalse);
  });

  test('a line is written as the app says, and a label takes the letters that lead', () {
    const ru = 'Мяч под скамейкой.', latin = 'Myach pod skameykoy.';
    expect(cityLine(ScriptDisplay.nativeFirst, ru), (lead: ru, under: latin));
    expect(cityLine(ScriptDisplay.latinFirst, ru), (lead: latin, under: ru));
    expect(cityLine(ScriptDisplay.nativeOnly, ru), (lead: ru, under: null));
    expect(cityLine(ScriptDisplay.latinOnly, ru), (lead: latin, under: null));
    // The course's own reading is kept when it has one.
    expect(cityLine(ScriptDisplay.latinOnly, 'Очень приятно.', 'Ochen priyatno.').lead, 'Ochen priyatno.');
    // Nothing to write twice when there is no Russian in it.
    expect(cityLine(ScriptDisplay.latinFirst, '95 ₽'), (lead: '95 ₽', under: null));
    expect(cityLabel(ScriptDisplay.latinFirst, 'Мебель · Meubles'), 'Mebel · Meubles');
    expect(cityLabel(ScriptDisplay.latinOnly, 'Я встаю. · Je me lève.'), 'Ya vstayu. · Je me lève.');
    expect(cityLabel(ScriptDisplay.nativeFirst, 'Мебель · Meubles'), 'Мебель · Meubles');
    expect(cityLabel(ScriptDisplay.nativeOnly, 'Мебель · Meubles'), 'Мебель · Meubles');
  });

  test('an answer may be typed in Cyrillic or in either Latin spelling', () {
    expect(saysRussian('Доброе утро', 'Доброе утро!'), isTrue);
    expect(saysRussian('dobroye utro', 'Доброе утро!'), isTrue);
    expect(saysRussian('Dobroe utro!', 'Доброе утро!'), isTrue);
    expect(saysRussian('dobry vecher', 'Доброе утро!'), isFalse);
    final reply = Reply(cityPhrase('Доброе утро!', 'Bonjour !'), 'end');
    expect(reply.accepts('dobroe utro'), isTrue);
    expect(reply.accepts('dobroye utro'), isTrue);
    expect(reply.accepts('dobroe'), isFalse);
    // A name asked for in a mission, typed either way.
    expect(saysRussian('ilya', 'илья'), isTrue);
    expect(saysRussian('Илья', 'илья'), isTrue);
    expect(saysRussian('anton', 'илья'), isFalse);
  });

  testWidgets('with Latin letters alone, no Cyrillic is left on the street, in a talk, in the notebook or in a mission', (t) async {
    final app = await enter(t, script: ScriptDisplay.latinOnly);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    // The signs painted on the street, and those sent to the 3D scene.
    expect(world.latin, isTrue);
    expect(world.sign('КАФЕ'), 'KAFE');
    expect(world.sign(StreetShop.home.sign), 'MOY DOM');
    _latinOnly(t, 'on the street');

    await press(t, 'Parlez à Olga');
    final bubble = find.byType(SpeechBubble);
    expect(find.descendant(of: bubble, matching: find.textContaining(RegExp('[A-Za-z]{3}'))), findsWidgets);
    _latinOnly(t, 'in a talk');
    // Typed in Latin letters, the answers are the ones the game expects.
    await send(t, 'privet');
    _latinOnly(t, 'in the second line of a talk');
    await send(t, 'poka');
    expect(find.text('Continuer la balade'), findsOneWidget);
    _latinOnly(t, 'at the end of a talk');
    await press(t, 'Continuer la balade');

    await press(t, 'Carnet');
    _latinOnly(t, 'in the notebook');
    final a = adventures[9];
    for (final panel in ['Mon appartement', 'Mes projets', 'Messages et invitations', 'Souvenirs et amitiés', 'Collection', 'Missions']) {
      await t.ensureVisible(find.text(panel));
      await press(t, panel);
      _latinOnly(t, 'in « $panel »');
      if (panel != 'Missions') {
        await t.tap(find.byTooltip('Carnet').last);
        await frames(t);
      }
    }
    await _top(t, a.title);
    _latinOnly(t, 'in the mission card');
    await press(t, 'Accepter');
    _latinOnly(t, 'with the mission accepted');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    // With motion on, the street is drawn again on every frame, as on a phone.
    app.read(appStateProvider.notifier).setReduceMotion(false);
    await t.pump();
    world.approach(a.who);
    await frames(t);
    final main = find.byKey(const ValueKey('moscow-main'));
    await t.tap(main);
    await frames(t);
    // The clue is readable at once: its reading used to wait for « Traduire ».
    expect(find.text('Que faire ?'), findsOneWidget);
    expect(find.text('Myach pod skameykoy.'), findsOneWidget);
    expect(find.text(a.ru), findsNothing);
    _latinOnly(t, 'in the clue');
    await press(t, a.correct);
    _latinOnly(t, 'after the clue');

    world.player.pos = a.target;
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    _latinOnly(t, 'in the errand');
    await press(t, 'Retour au quartier');
    await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(CityBook(app.read(learnerStoreProvider)).paused, {10: 2});
    world.approach(a.who);
    await frames(t);
    await t.tap(main);
    await frames(t);
    await press(t, 'Olga');
    // One word at a time: shown, then pressed, in Latin letters.
    expect(find.text('Mot 1 sur 3'), findsOneWidget);
    for (final word in ['Myach', 'pod', 'skameykoy.']) {
      _latinOnly(t, 'before the word « $word »');
      await _top(t, word);
    }
    expect(find.text('Myach pod skameykoy.'), findsOneWidget);
    _latinOnly(t, 'with the sentence complete');
    await press(t, 'Valider');
    expect(find.text('Mission terminée'), findsOneWidget);
    _latinOnly(t, 'on the reward');
    expect(CityBook(app.read(learnerStoreProvider)).done, {10});
  });

  testWidgets('left to the app’s own default, the city leads with Latin letters and writes Cyrillic under them', (t) async {
    final app = await enter(t, script: null);
    expect(app.read(appStateProvider).scriptDisplay, ScriptDisplay.latinFirst);
    await press(t, 'Carnet');
    await press(t, 'Missions');
    await press(t, adventures[9].title);
    await press(t, 'Accepter');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    await t.tap(find.byKey(const ValueKey('moscow-main')));
    await frames(t);
    final latin = find.text('Myach pod skameykoy.'), cyrillic = find.text(adventures[9].ru);
    expect(latin, findsOneWidget);
    expect(cyrillic, findsOneWidget);
    expect(t.getTopLeft(latin).dy, lessThan(t.getTopLeft(cyrillic).dy));
    expect(t.widget<Text>(latin).style!.fontSize, greaterThan(t.widget<Text>(cyrillic).style!.fontSize!));
  });

  testWidgets('the city’s settings offer the app’s four writings, save the choice in the app, and the street follows at once', (t) async {
    final app = await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    ScriptDisplay chosen() => app.read(appStateProvider).learner.scriptFor('russian');
    expect(chosen(), ScriptDisplay.nativeFirst);
    expect(world.latin, isFalse);
    final revision = world.sceneRevision;

    await settings(t);
    // The switch the city kept for itself is gone: one choice, the app's.
    expect(find.text('Lecture en alphabet latin'), findsNothing);
    expect(find.text('Écriture du russe'), findsOneWidget);
    for (final display in ScriptDisplay.values) {
      expect(find.byKey(ValueKey('moscow-script-${display.name}')), findsOneWidget);
    }
    expect(find.text('Privet!  ·  Привет!'), findsOneWidget);
    final latin = find.byKey(const ValueKey('moscow-script-latinOnly'));
    await t.ensureVisible(latin);
    await t.tap(latin);
    await frames(t);
    expect(chosen(), ScriptDisplay.latinOnly);
    await closeSettings(t);
    // The district is drawn again with its signs in Latin letters.
    expect(world.latin, isTrue);
    expect(world.sceneRevision, greaterThan(revision));
    await press(t, 'Parlez à Olga');
    final bubble = find.byType(SpeechBubble);
    final russian = find.descendant(of: bubble, matching: find.textContaining(_cyrillic));
    int lines() => t.widgetList(find.descendant(of: bubble, matching: find.byType(Text))).length;
    expect(russian, findsNothing);
    final one = lines();

    // Changed in the app's own settings, the city follows as well.
    Future<void> choose(ScriptDisplay display) async {
      app.read(appStateProvider.notifier).setScriptDisplay('russian', display);
      await frames(t);
    }

    await choose(ScriptDisplay.nativeOnly);
    expect(world.latin, isFalse);
    // Cyrillic alone: the line, and no reading under it.
    expect(russian, findsOneWidget);
    expect(lines(), one);
    // Both writings: one more line, and the one chosen first is on top.
    await choose(ScriptDisplay.nativeFirst);
    expect(russian, findsOneWidget);
    expect(lines(), one + 1);
    expect(world.latin, isFalse);
    final cyrillicTop = t.getTopLeft(russian).dy;
    await choose(ScriptDisplay.latinFirst);
    expect(russian, findsOneWidget);
    expect(lines(), one + 1);
    expect(world.latin, isTrue);
    expect(t.getTopLeft(russian).dy, greaterThan(cyrillicTop));
  });

  testWidgets('a furniture order is read, typed and paid for in Latin letters', (t) async {
    final app = await enter(t, script: ScriptDisplay.latinOnly);
    await freedom(t, 3);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    await press(t, 'Carnet');
    await t.ensureVisible(find.text('Mon appartement'));
    await press(t, 'Mon appartement');
    _latinOnly(t, 'in the address');
    await press(t, 'Me guider au magasin');
    world.player.pos = StreetShop.furniture.pos + const Offset(1.25, 0);
    final gesture = await t.startGesture(t.getCenter(find.byType(StreetStage).first));
    await gesture.moveBy(const Offset(0, -15));
    await t.pump();
    await t.pump(const Duration(milliseconds: 65));
    await gesture.up();
    await frames(t);
    await press(t, StreetShop.furniture.label);
    expect(find.text('Mebel · Meubles'), findsOneWidget);
    _latinOnly(t, 'in the shop');
    await press(t, 'Velours bleu');
    await press(t, 'Commander en russe · 95 ₽');
    expect(find.text('Zdravstvuyte! Chto vy khotite kupit?'), findsOneWidget);
    _latinOnly(t, 'at the counter');
    await press(t, 'Écrire');
    // Only Cyrillic used to be read: an order typed in Latin letters was refused.
    await t.enterText(find.byType(TextField), 'Ya khochu kupit siniy divan!');
    await press(t, 'Répondre');
    expect(find.text('S vas devyanosto pyat rubley.'), findsOneWidget);
    _latinOnly(t, 'at the till');
    await press(t, 'Vot sto tridtsat pyat rubley.');
    expect(CityBook(store).balance, 300);
    expect(find.textContaining('Ne sovsem'), findsOneWidget);
    await press(t, 'Vot devyanosto pyat rubley.');
    expect(CityBook(store).balance, 205);
    expect(CityBook(store).installed(Fixture.sofa), 1);
    _latinOnly(t, 'after the delivery');
  });
}
