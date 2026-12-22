@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/journal.dart' show count;
import 'package:langquest_mobile/features/games/moscow/stage.dart';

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
    expect(find.textContaining('Glissez le doigt pour marcher'), findsOneWidget);
    expect(find.textContaining('Parler à…'), findsOneWidget);
    expect(find.textContaining('quoi faire ensuite'), findsOneWidget);
    await press(t, 'Commencer');
    expect(find.text('Bienvenue à Moscou'), findsNothing);
    expect(CityBook(app.read(learnerStoreProvider)).memo['intro'], '1');
    await press(t, 'Quitter');
    await press(t, 'Balade à Moscou');
    expect(find.text('Quitter'), findsOneWidget);
    expect(find.text('Bienvenue à Moscou'), findsNothing);
  });

  testWidgets('free roam always shows a next step, and a finished exchange leads back to the walk', (t) async {
    await enter(t);
    final card = find.byKey(const ValueKey('moscow-next-step'));
    expect(card, findsOneWidget);
    expect(find.text('Pour commencer'), findsOneWidget);
    await press(t, 'Parlez à Olga');
    expect(find.text('Repartir'), findsOneWidget);
    expect(card, findsNothing);
    await send(t, 'Привет');
    await send(t, 'пока');
    // The way on is the main button. Starting again stays one tap away.
    expect(find.text('Continuer la balade'), findsOneWidget);
    expect(find.text('Recommencer'), findsOneWidget);
    await press(t, 'Continuer la balade');
    expect(find.text('Quitter'), findsOneWidget);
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
    expect(find.text('Repartir'), findsOneWidget, reason: 'Enter talks to the nearest resident');
    await send(t, 'Привет');
    await press(t, 'Repartir');
    final f = world.player.pos;
    await t.sendKeyDownEvent(LogicalKeyboardKey.keyS);
    final g = await after(300);
    await t.sendKeyUpEvent(LogicalKeyboardKey.keyS);
    expect((g - f).distance, greaterThan(.3), reason: 'keys walk again after a typed reply');
  });
}
