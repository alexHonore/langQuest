@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/games/moscow/apartment.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/journal.dart' show CityJournal, count;
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/features/games/moscow/stage.dart';
import 'package:langquest_mobile/features/mascot/melo_widget.dart';

import 'moscow_expansion_test.dart' show finish;
import 'moscow_test.dart' show enter, frames, press, send;

/// What a new player is told, and what keeps working while they play: the
/// welcome, the next-step card, street notices and the keyboard.
void main() {
  test('French counts agree with their number', () {
    expect(count(0, 'rencontre'), '0 rencontre');
    expect(count(1, 'rencontre'), '1 rencontre');
    expect(count(2, 'phrase'), '2 phrases');
    expect(count(360, 'histoire'), '360 histoires');
  });

  testWidgets('the first visit explains the goal and the controls, once', (t) async {
    final app = await enter(t, welcome: true);
    expect(find.text('Bienvenue à Moscou'), findsOneWidget);
    // Four short lines, each beside the icon it is about.
    expect(find.text('Glissez le doigt pour marcher.'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('Parler')), findsOneWidget);
    expect(find.text('Le Carnet garde vos missions.'), findsOneWidget);
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.byIcon(Icons.menu_book_rounded)), findsOneWidget);
    expect(find.byType(MeloWidget), findsOneWidget);
    await press(t, 'Commencer');
    expect(find.text('Bienvenue à Moscou'), findsNothing);
    expect(CityBook(app.read(learnerStoreProvider)).memo['intro'], '1');
    await press(t, 'Quitter');
    await press(t, 'Balade à Moscou');
    expect(find.byTooltip('Quitter'), findsOneWidget);
    expect(find.text('Bienvenue à Moscou'), findsNothing);
  });

  testWidgets('free roam always shows a next step, and a finished exchange leads back to the walk', (t) async {
    await enter(t);
    final card = find.byKey(const ValueKey('moscow-next-step'));
    expect(card, findsOneWidget);
    expect(find.text('Pour commencer'), findsOneWidget);
    await press(t, 'Parlez à Olga');
    expect(find.byTooltip('Repartir'), findsOneWidget);
    expect(card, findsNothing);
    await send(t, 'Привет');
    await send(t, 'пока');
    // The way on is the main button. Starting again stays one tap away.
    expect(find.text('Continuer la balade'), findsOneWidget);
    expect(find.text('Recommencer'), findsOneWidget);
    await press(t, 'Continuer la balade');
    expect(find.byTooltip('Quitter'), findsOneWidget);
    expect(find.text('Pour commencer'), findsNothing);
    expect(find.textContaining('Idée de mission'), findsOneWidget);
    await t.tap(card);
    await frames(t);
    expect(find.text('Accepter'), findsOneWidget);
  });

  testWidgets('a street notice stays clear of the talk button, says where a paused mission went and leaves', (t) async {
    await enter(t);
    await press(t, 'Carnet');
    await press(t, 'Missions');
    await press(t, 'La balle de Ryzhik');
    await press(t, 'Accepter');
    await press(t, 'Mettre en pause');
    final notice = find.byKey(const ValueKey('moscow-notice'));
    expect(notice, findsOneWidget);
    expect(find.textContaining('est en pause'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(t.getRect(notice).overlaps(t.getRect(find.text('Parler à Olga'))), isFalse);
    expect(t.getRect(notice).overlaps(t.getRect(find.byKey(const ValueKey('moscow-next-step')))), isFalse);
    await t.pump(const Duration(seconds: 7));
    await frames(t);
    expect(notice, findsNothing);
    // The paused story is the next step on offer, one tap from resuming.
    expect(find.textContaining('Mission en pause'), findsOneWidget);
    await press(t, 'La balle de Ryzhik');
    expect(find.text('Reprendre'), findsOneWidget);
  });

  testWidgets('two held keys walk together, releasing one keeps walking and the keys survive a sheet and a typed reply', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<Offset> after(int ms) async {
      for (var i = 0; i < ms ~/ 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      return world.player.pos;
    }

    final start = world.player.pos;
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    final a = await after(300);
    expect(a.dy, lessThan(start.dy - .3), reason: 'the down arrow walks toward the camera');
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    final b = await after(300);
    expect(b.dx, lessThan(a.dx - .1), reason: 'a second key bends the walk');
    expect(b.dy, lessThan(a.dy - .1), reason: 'the first key still counts');
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
    final c = await after(300);
    expect((c - b).distance, greaterThan(.3), reason: 'the key still held keeps walking');
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
    final d = await after(300);
    expect(await after(300), d, reason: 'no key, no walk');

    // A sheet takes the focus while it is open.
    await press(t, 'Carnet');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    final e = await after(300);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    expect((e - d).distance, greaterThan(.3), reason: 'keys walk again after the notebook');

    // So does the reply field of a conversation.
    await after(300);
    await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(find.byTooltip('Repartir'), findsOneWidget, reason: 'Enter talks to the nearest resident');
    await send(t, 'Привет');
    await press(t, 'Repartir');
    final f = world.player.pos;
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    final g = await after(300);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    expect((g - f).distance, greaterThan(.3), reason: 'keys walk again after a typed reply');
  });

  testWidgets('the main button runs the mission step, the person it names waits, and saying the phrase ends the mission', (t) async {
    final app = await enter(t);
    app.read(appStateProvider.notifier).setReduceMotion(false);
    await t.pump();
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    Finder says(String label) => find.descendant(of: main, matching: find.text(label));
    Future<void> wait(int seconds) async {
      for (var i = 0; i < seconds * 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    final a = adventures[9];
    final olga = world.people[Neighbor.olga]!;
    // Olga is on the button, so she stays to be talked to. Her round used to
    // start after four seconds and take her out of reach.
    expect(says('Parler à Olga'), findsOneWidget);
    final spot = olga.pos;
    await wait(8);
    expect(olga.pos, spot);
    expect(says('Parler à Olga'), findsOneWidget);

    await press(t, 'Carnet');
    await press(t, 'Missions');
    await press(t, a.title);
    await press(t, 'Accepter');
    // The card stays in view above the sheet and follows it. It used to go
    // on showing what was there before the mission was accepted.
    final card = find.byKey(const ValueKey('moscow-next-step'));
    Finder shows(String words) => find.descendant(of: card, matching: find.textContaining(words));
    expect(find.text('Étape 1 sur 3'), findsOneWidget);
    expect(shows('Écouter Olga'), findsOneWidget);
    expect(shows(a.title), findsOneWidget);
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    // One person, one button: the mission, not small talk.
    expect(world.awaited, Neighbor.olga);
    expect(says('Écouter Olga'), findsOneWidget);
    expect(find.text('Parler à Olga'), findsNothing);
    await t.tap(main);
    await frames(t);
    expect(find.text('Que faire ?'), findsOneWidget);
    await press(t, a.correct);

    // The errand. Nobody is waited on, and the ball has a button of its own.
    expect(world.awaited, isNull);
    world.player.pos = a.target;
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    await press(t, 'Retour au quartier');
    expect(says(a.action), findsOneWidget);
    // Enter presses the main button, whatever it says.
    await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(CityBook(app.read(learnerStoreProvider)).paused, {10: 2});

    // Back with Olga, who waits again, however long the player takes.
    expect(world.awaited, Neighbor.olga);
    final waiting = olga.pos;
    await wait(8);
    expect(olga.pos, waiting);
    world.approach(a.who);
    await frames(t);
    expect(says('Répondre à Olga'), findsOneWidget);
    await t.tap(main);
    await frames(t);
    await press(t, 'Olga');
    expect(find.text('Mot 1 sur 3'), findsOneWidget);
    await press(t, 'Parler');
    for (final word in a.ru.split(' ')) {
      await send(t, word);
    }
    await frames(t);
    // Saying the phrase was the last thing asked: no extra « Terminer ».
    expect(find.text('Mission terminée'), findsOneWidget);
    expect(find.text('+${a.reward} ₽'), findsOneWidget);
    expect(CityBook(app.read(learnerStoreProvider)).done, {10});
    // Behind the reward, the card no longer asks for the answer just given.
    expect(shows('Répondre à Olga'), findsNothing);
    expect(shows(a.title), findsNothing);
    await press(t, 'Continuer la balade');
    expect(find.text('Mission terminée'), findsNothing);
    expect(find.byTooltip('Quitter'), findsOneWidget);
    expect(world.awaited, isNull);
    expect(says('Parler à Olga'), findsOneWidget);
  });

  testWidgets('a locked door is never the main button, and an open one is', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    world.player.pos = world.door;
    await press(t, 'Carnet');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    final enter1 = find.text('Entrer · ${venues[world.zone]}');
    expect(enter1, findsOneWidget);
    // Nobody stands at this door, so going in is the one thing to do.
    if (world.nearest == null) expect(find.descendant(of: main, matching: enter1), findsOneWidget);
    await t.tap(enter1);
    await frames(t);
    expect(world.inside, isTrue);
    expect(find.text('Sortir'), findsOneWidget);
  });

  // Puts the player somewhere and lets the screen notice, as a step does.
  Future<void> stand(WidgetTester t, Neighborhood world, Offset pos) async {
    world.player.pos = pos;
    final gesture = await t.startGesture(t.getCenter(find.byType(StreetStage).first));
    await gesture.moveBy(const Offset(0, -15));
    await t.pump();
    await t.pump(const Duration(milliseconds: 65));
    await gesture.up();
    await frames(t);
  }

  testWidgets('the keys under the left hand walk on a French keyboard, and Shift runs', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<Offset> after(int ms) async {
      for (var i = 0; i < ms ~/ 50; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      return world.player.pos;
    }

    // Z sits where W does on a QWERTY keyboard, Q where A does.
    final start = world.player.pos;
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyZ, physicalKey: PhysicalKeyboardKey.keyW);
    final a = await after(300);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyZ, physicalKey: PhysicalKeyboardKey.keyW);
    expect(a.dy, greaterThan(start.dy + .3), reason: 'Z walks forward');
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyQ, physicalKey: PhysicalKeyboardKey.keyA);
    final b = await after(300);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyQ, physicalKey: PhysicalKeyboardKey.keyA);
    expect((b - a).distance, greaterThan(.3), reason: 'Q walks to the side');
    // The letter W, wherever that keyboard puts it, is not a walking key.
    final still = await after(200);
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyW, physicalKey: PhysicalKeyboardKey.keyZ);
    expect(await after(300), still);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyW, physicalKey: PhysicalKeyboardKey.keyZ);

    world.player.pos = const Offset(0, 1);
    await t.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
    await after(400);
    final w0 = world.player.pos, w1 = await after(500);
    await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await after(400);
    final r0 = world.player.pos, r1 = await after(500);
    expect((r1 - r0).distance, greaterThan((w1 - w0).distance * 1.3), reason: 'Shift runs');
    await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await after(400);
    final s0 = world.player.pos, s1 = await after(500);
    expect((s1 - s0).distance, lessThan((r1 - r0).distance * .85), reason: 'letting go of Shift walks again');
    await t.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
  });

  testWidgets('the way on is offered at the end of a street, even beside a door', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    Finder says(String label) => find.descendant(of: main, matching: find.text(label));
    // Mission 1 opens the cinema of Place Iskra.
    await press(t, 'Carnet');
    finish(t.widget<CityJournal>(find.byType(CityJournal)).book, adventures.first);
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    await stand(t, world, Offset(.4, world.south + .4));
    expect(says('Traverser · ${zones[0]}'), findsOneWidget);
    await t.tap(main);
    await frames(t);
    expect(world.zone, 0);
    // Walking down the middle of the street arrives at the cinema door.
    expect(world.entering, isTrue);
    final door = find.text('Entrer · ${venues[0]}'), way = find.text('Traverser · ${zones[1]}');
    expect(door, findsOneWidget);
    expect(way, findsNothing);
    // Straight back up the street: the door's reach covers its whole
    // middle, and used to be the only thing on offer there.
    await stand(t, world, Offset(0, world.north - .2));
    expect(world.entering, isTrue);
    expect(way, findsOneWidget);
    expect(door, findsOneWidget);
    // With nobody to talk to there, going on is the main button.
    if (world.nearest == null) expect(says('Traverser · ${zones[1]}'), findsOneWidget);
    await t.tap(way);
    await frames(t);
    expect(world.zone, 1);
  });

  testWidgets('a closed district never takes the main button from an open door', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    // The north end of the ponds leads to Parc Orbite, closed at first.
    await stand(t, world, Offset(6, world.north - .2));
    expect(world.nearest, isNull);
    final way = find.text('Traverser · ${zones[4]}');
    expect(way, findsOneWidget);
    expect(find.descendant(of: main, matching: way), findsNothing);
    await t.tap(way);
    await frames(t);
    expect(world.zone, 1);
    expect(find.textContaining('Terminez 3 missions'), findsOneWidget);
  });

  testWidgets('at home, Enter leaves by the door and does nothing in the middle of the room', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<void> key() async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await frames(t);
    }

    await stand(t, world, StreetShop.home.pos - const Offset(1.3, 0));
    await key();
    expect(world.flat, isNotNull);
    // Away from the door and from any furniture. It used to leave through
    // a hidden exit and land in the middle of the district.
    final room = world.flat!;
    final free = [
      for (double x = -2.5; x <= 2.5; x += .25)
        for (double y = -2; y <= 2.5; y += .25) Offset(x, y),
    ].firstWhere((p) => room.canStand(p) && room.nearest(p) == null && (p - HomeLayout.entry).distance > 1.4 && (p - HomeLayout.window).distance > 1.5);
    world.player.pos = free;
    await key();
    expect(world.flat, isNotNull);
    expect(world.player.pos, free);
    // At the door, the key that came in goes back out, onto the doorstep.
    world.player.pos = HomeLayout.entry;
    await key();
    expect(world.flat, isNull);
    expect(world.inside, isFalse);
    expect(world.nearbyShop, StreetShop.home);
  });

  testWidgets('a press on the main button may slide like on any button, and a second finger can press it while walking', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    expect(find.descendant(of: main, matching: find.text('Parler à Olga')), findsOneWidget);
    final here = world.player.pos;
    // A thumb rarely lands and lifts on the same pixel. Six were enough to
    // lose the press, with a twitch of the avatar instead.
    final thumb = await t.startGesture(t.getCenter(main));
    await thumb.moveBy(const Offset(9, 7));
    await t.pump(const Duration(milliseconds: 60));
    await thumb.up();
    await frames(t);
    expect(find.byTooltip('Repartir'), findsOneWidget);
    expect(world.player.pos, here);
    await press(t, 'Repartir');

    // A longer slide from the button still steers.
    final slide = await t.startGesture(t.getCenter(main));
    await slide.moveBy(const Offset(0, 30));
    await slide.moveBy(const Offset(0, 30));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await slide.up();
    await frames(t);
    expect((world.player.pos - here).distance, greaterThan(.2));
    expect(find.byTooltip('Repartir'), findsNothing);

    // One thumb walks on the street, the other presses the button.
    world.approach(Neighbor.olga);
    await frames(t);
    final left = await t.startGesture(t.getCenter(find.byType(StreetStage).first) + const Offset(-120, 60), pointer: 7);
    await left.moveBy(const Offset(0, -4));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.descendant(of: main, matching: find.text('Parler à Olga')), findsOneWidget);
    final right = await t.startGesture(t.getCenter(main), pointer: 8);
    await t.pump(const Duration(milliseconds: 50));
    await right.up();
    await frames(t);
    expect(find.byTooltip('Repartir'), findsOneWidget);
    await left.up();
    await frames(t);
  });
}
