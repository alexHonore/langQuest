@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:langquest_mobile/core/backend/api_client.dart';
import 'package:langquest_mobile/core/backend/moscow_usage.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/games/moscow/apartment.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/city_controls.dart';
import 'package:langquest_mobile/features/games/moscow/journal.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/features/games/moscow/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'moscow_test.dart' show enter, frames, freedom, named, press;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  Future<CityBook> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return CityBook(LearnerStore(await SharedPreferences.getInstance(), adventure: true), today: DateTime.utc(2026, 3, 15));
  }

  test('Furniture persists, can be switched free and cannot be bought twice or on credit', () async {
    final b = await fresh();
    expect(b.furnish(Fixture.sofa, 1), isTrue);
    expect(b.balance, 205);
    expect(b.furnish(Fixture.sofa, 1), isFalse);
    expect(b.furnish(Fixture.books, 3), isFalse);
    expect(b.furnish(Fixture.sofa, 99), isFalse);
    expect(b.furnish(Fixture.sofa, 0), isTrue);
    expect(b.furnish(Fixture.sofa, 1), isTrue);
    // Simulate a pre-editor save using the alternate preset.
    b.memo.removeWhere((key, _) => key.startsWith('flat.pos.'));
    b.memo['flat.layout'] = '1';
    await b.checkpoint();
    final restored = CityBook(b.store);
    expect(restored.installed(Fixture.sofa), 1);
    expect(restored.roomPlan, 1);
    expect(restored.loadRoom().pieces[Fixture.sofa]!.center, const Offset(-3.46, 1.3));
    expect(restored.balance, 205);
    expect(restored.installed(Fixture.books), 0);
    restored.memo['flat.carpet'] = '3';
    expect(restored.installed(Fixture.carpet), 0);
    for (final f in Fixture.values) {
      expect(f.options.first.price, 0);
      expect(f.options.skip(1).every((o) => o.price > 0), isTrue);
    }
  });

  test('Room coordinates, collision, delivery and old furniture saves use the same floor plan', () async {
    final b = await fresh();
    b.balance = 5000;
    for (final f in Fixture.values) {
      expect(b.furnish(f, 1), true);
    }
    final room = b.loadRoom();
    expect(room.pieces.length, 8);
    for (final e in room.pieces.entries) {
      expect(room.fits(e.key, e.value), true, reason: e.key.name);
      if (HomeLayout.solid(e.key)) expect(room.canStand(e.value.center), false);
    }
    expect(room.fits(Fixture.sofa, const Piece(HomeLayout.entry)), false);
    expect(room.fits(Fixture.bed, room.pieces[Fixture.sofa]!), false);
    final moved = const Piece(Offset(1.81, -1.71), 1);
    expect(room.fits(Fixture.table, moved), true);
    room.pieces[Fixture.table] = moved;
    b.saveRoom(room);
    await b.checkpoint();
    final restored = CityBook(b.store).loadRoom();
    expect(restored.pieces[Fixture.table]!.encode(), moved.encode());
    expect(restored.canStand(HomeLayout.entry), true);
    expect(restored.canStand(moved.center), false);
    expect(restored.canStand(const Offset(-.97, .1)), true);
    final world = Neighborhood()..enterRoom(restored);
    expect(world.inside, true);
    expect(world.people, isEmpty);
    expect(world.residentsHere, isEmpty);
    world.grab(Offset.zero);
    world.drag(const Offset(0, -50));
    for (int i = 0; i < 80; i++) {
      world.tick(.05);
    }
    expect(world.player.pos.dy, greaterThan(2));
    expect(world.player.pos.dy, lessThan(4));
    world.stop();
    world.leaveRoom();
    expect(world.nearbyShop, StreetShop.home);
    expect(world.flat, isNull);
    world.dispose();
  });

  // The reduced-motion test harness only ticks while the stick is held.
  Future<void> approach(WidgetTester t, Neighborhood world, Offset pos) async {
    world.player.pos = pos;
    final gesture = await t.startGesture(t.getCenter(find.byType(StreetStage).first));
    await gesture.moveBy(const Offset(0, -15));
    await t.pump();
    await t.pump(const Duration(milliseconds: 65));
    await gesture.up();
    await frames(t);
  }

  testWidgets('Walk home, interact with a lamp, drag furniture, save and return to the door', (t) async {
    final app = await enter(t);
    final store = app.read(learnerStoreProvider);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    await press(t, 'Carnet');
    await t.ensureVisible(find.text('Mon appartement'));
    await press(t, 'Mon appartement');
    await press(t, 'Me guider chez moi');
    expect(world.inside, false);
    expect(world.nearbyShop, isNull);
    await approach(t, world, StreetShop.home.pos - const Offset(1.3, 0));
    await press(t, 'Mon appartement');
    expect(world.flat, isNotNull);
    await approach(t, world, const Offset(-2.3, 2.31));
    await press(t, 'Выключить · Éteindre');
    expect(find.textContaining('Я выключаю свет.'), findsOneWidget);
    expect(CityBook(store).loadRoom().lit, false);
    await t.pump(const Duration(seconds: 5));
    await frames(t);
    await press(t, 'Aménager');
    final plan = find.byKey(const ValueKey('home-plan'));
    final start = world.flat!.pieces[Fixture.sofa]!;
    final k = HomePlan.scale(t.getSize(plan));
    await t.dragFrom(t.getCenter(plan) + Offset(start.center.dx * k, -start.center.dy * k), Offset(1.89 * k, 0));
    await frames(t);
    await t.tap(find.byTooltip('Tourner'));
    await frames(t);
    await press(t, 'Enregistrer');
    final saved = CityBook(store).loadRoom().pieces[Fixture.sofa]!;
    expect(saved.center.dx, greaterThan(start.center.dx + 1));
    expect(saved.turns, 2);
    expect(world.flat!.pieces[Fixture.sofa]!.encode(), saved.encode());
    await press(t, 'Aménager');
    await t.tap(find.byTooltip('Tourner'));
    await frames(t);
    await t.tap(find.byType(BackButton).last);
    await frames(t);
    expect(world.flat!.pieces[Fixture.sofa]!.encode(), saved.encode());
    await approach(t, world, const Offset(0, 3.18));
    await press(t, 'Закрыть · Fermer les rideaux');
    expect(CityBook(store).loadRoom().curtains, true);
    await approach(t, world, const Offset(2, .35));
    await press(t, 'Лечь · S’allonger');
    expect(world.resting, Fixture.bed);
    await press(t, 'Встать · Se lever');
    expect(world.resting, isNull);
    await press(t, 'Sortir');
    expect(world.nearbyShop, StreetShop.home);
    expect(world.inside, false);
  });

  testWidgets('the first shop order teaches one noun then verifies the amount', (t) async {
    final app = await enter(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    await press(t, 'Carnet');
    await press(t, 'Mon appartement');
    await press(t, 'Me guider au magasin');
    await approach(t, world, StreetShop.furniture.pos + const Offset(1.25, 0));
    await press(t, StreetShop.furniture.label);
    await press(t, 'Velours bleu');
    await press(t, 'Commander en russe · 95 ₽');
    expect(find.textContaining('Что вы хотите'), findsNothing);
    Future<void> pick(String s) async {
      await t.tap(find.widgetWithText(OutlinedButton, s).last);
      await frames(t);
    }

    await pick('Ковёр');
    expect(find.text('Réessayez !'), findsOneWidget);
    await pick('Диван');
    await pick('135 ₽');
    expect(CityBook(store).balance, 300);
    await pick('95 ₽');
    expect(CityBook(store).balance, 205);
    expect(CityBook(store).installed(Fixture.sofa), 1);
  });

  testWidgets('A Russian order requires the model and price before one charge and delivery', (t) async {
    final app = await enter(t);
    await freedom(t, 3);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    await press(t, 'Carnet');
    await t.ensureVisible(find.text('Mon appartement'));
    await press(t, 'Mon appartement');
    await press(t, 'Me guider au magasin');
    expect(world.zone, 2);
    expect(world.nearbyShop, isNull);
    await approach(t, world, StreetShop.furniture.pos + const Offset(1.25, 0));
    await press(t, StreetShop.furniture.label);
    await press(t, 'Velours bleu');
    await press(t, 'Commander en russe · 95 ₽');
    await press(t, 'Écrire');
    await t.enterText(find.byType(TextField), 'Я хочу купить синий диван!');
    await press(t, 'Répondre');
    expect(find.textContaining('С вас девяносто пять рублей.'), findsOneWidget);
    await t.tap(find.byTooltip('Annuler'));
    await frames(t);
    expect(CityBook(store).balance, 300);
    await press(t, 'Commander en russe · 95 ₽');
    await press(t, 'Мне, пожалуйста, зелёный диван.');
    expect(find.textContaining('Не совсем'), findsOneWidget);
    expect(CityBook(store).balance, 300);
    await press(t, 'Мне, пожалуйста, синий диван.');
    await press(t, 'Вот сто тридцать пять рублей.');
    expect(CityBook(store).balance, 300);
    await press(t, 'Вот девяносто пять рублей.');
    expect(CityBook(store).balance, 205);
    expect(CityBook(store).installed(Fixture.sofa), 1);
    expect(find.text('En place · Velours bleu'), findsOneWidget);
    await t.tap(find.byType(BackButton).last);
    await frames(t);
    expect(world.nearbyShop, StreetShop.furniture);
  });

  testWidgets('Monthly usage strip shows a real percentage and distinguishes unavailable from uncapped', (t) async {
    final reset = DateTime.now().toUtc().add(const Duration(days: 6));
    final client = MockClient((req) async {
      expect(req.url.path, '/usage');
      return http.Response(jsonEncode({'percent': 73, 'resumesAt': reset.toIso8601String()}), 200);
    });
    final data = await readMoscowAllowance(client, Uri.https('example.test'));
    expect(data?.percent, 73);
    Future<void> show(MoscowAllowance? value) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: UsageStrip(Future.value(value)))));
      await t.pump();
    }

    await show(data);
    expect(t.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, .73);
    await show((percent: null, reset: reset));
    expect(find.text('Sans plafond'), findsOneWidget);
    await show(null);
    expect(find.text('Suivi indisponible'), findsOneWidget);
  });
  test('Each district has 40 distinct stories, 5 residents, an indoor host and bidirectional pedestrian exits', () {
    final world = Neighborhood();
    final voices = jsonDecode(File('../api/moscow-pilot/city.json').readAsStringSync());
    expect(cityGrid.toSet(), Set.of(List.generate(9, (i) => i)));
    expect(Neighbor.values.length, 45);
    expect(Neighbor.values.map((v) => v.profile.bio).toSet(), hasLength(45));
    expect(adventures.map((v) => v.title).toSet(), hasLength(360));
    expect(adventures.map((v) => v.ru).toSet(), hasLength(360));
    expect(adventures.map((v) => v.fr).toSet(), hasLength(360));
    expect(adventures.map((v) => v.kind).toSet(), modes.keys.toSet());
    expect(adventures.map((v) => v.who).toSet(), Neighbor.values.toSet());
    for (final z in cityGrid) {
      world.visit(z);
      expect(world.people, hasLength(5));
      for (int i = 0; i < 4; i++) {
        final other = neighborZone(z, i);
        if (other != null) expect(neighborZone(other, (i + 2) % 4), z);
      }
      for (final n in world.people.keys) {
        expect(n.district, z);
        expect(voices['roles'][n.name], isNotNull);
        expect(voices['audio'][introductions[n.slot]], isNotNull);
        world.approach(n);
        expect(world.reachable(n), isTrue, reason: n.label);
      }
      for (int i = 0; i < 5; i++) {
        expect(adventures.where((a) => a.zone == z && a.band == i), hasLength(8));
      }
      world.visit(z, interior: true);
      expect(world.nearest, hosts[z]);
    }
    for (final (j, a) in adventures.indexed) {
      expect(a.id, j + 1);
      expect(a.correct, isNot(a.wrong));
      expect(a.correct, isNotEmpty);
      expect(voices['audio'][a.ru], isNotNull);
      expect(a.action, isNotEmpty);
      world.visit(a.zone, visitor: a.who);
      world.approach(a.who);
      expect(world.reachable(a.who), isTrue, reason: '${a.id} ${a.who.label}');
      expect(world.limits.any((r) => r.contains(a.target)), isFalse, reason: '${a.id} ${a.target}');
    }
    world.dispose();
  });

  test('Free roam resumes without losing a task, completed stories are opt-in and recall waits until the next day', () async {
    final b = await fresh(), a = adventures.first;
    b.start(a);
    b.advance();
    b.advance();
    final resumed = CityBook(b.store, today: DateTime.utc(2026, 3, 15));
    expect(resumed.active, isNull);
    expect(resumed.paused, {1: 2});
    expect(resumed.suggestions, isNot(contains(a)));
    resumed.start(a);
    expect(resumed.step, 2);
    expect(resumed.finish(), 0);
    resumed.advance();
    expect(resumed.finish(), a.reward);
    expect(resumed.paused, isEmpty);
    expect(resumed.reviews, isEmpty);
    expect(resumed.available, isNot(contains(a)));
    resumed.start(a);
    expect(resumed.active, isNull);
    resumed.start(a, replaying: true);
    for (int j = 0; j < 3; j++) {
      resumed.advance();
    }
    expect(resumed.finish(), 0);
    expect(resumed.balance, 300 + a.reward);
    final tomorrow = CityBook(b.store, today: DateTime.utc(2026, 3, 16));
    expect(tomorrow.reviews, [a]);
    tomorrow.learn(a, independent: true);
    expect(tomorrow.due[1], tomorrow.day + 3);
    expect(tomorrow.done, {1});
  });
  test('Project names, prices, local sales, upgrades and orders persist', () async {
    final b = await fresh();
    expect(b.build(0, 'A'), false);
    b.earn(Neighbor.dima, 80);
    expect(b.build(1, 'B'), false);
    expect(b.build(0, 'Chez moi'), true);
    expect(b.balance, 0);
    expect(b.serve(0, (b.order(0) + 1) % 3), 0);
    expect(b.serve(0, b.order(0)), 60);
    b.earn(Neighbor.dima, 5000);
    expect(b.build(0, ''), false);
    expect(b.serve(0, b.order(0)), 60);
    expect(b.build(0, ''), true);
    expect(b.serve(0, b.order(0)), 85);
    expect(b.serve(0, b.order(0)), 85);
    expect(b.build(0, ''), true);
    expect(b.build(0, ''), false);
    final next = CityBook(b.store);
    expect(next.balance, b.balance);
    expect(next.signs.first, 'Chez moi');
    expect(next.shops, [3, 0, 0]);
    next.zone = 6;
    expect(next.serve(0, next.order(0)), 0);
  });
  testWidgets('small screen journal, on-foot mission, claim, and user-initiated replay', (t) async {
    final app = await enter(t);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final store = app.read(learnerStoreProvider);
    // The sheet lies over the street, whose card can carry the same words.
    Future<void> choose(String label) async {
      final target = named(label).last;
      await t.ensureVisible(target);
      await t.tap(target);
      await frames(t);
    }

    final a = adventures[9];
    await choose('Carnet');
    await choose('Missions');
    await choose(a.title);
    await choose('Accepter');
    await choose('Écouter Olga');
    await choose(a.wrong);
    expect(find.text(a.fr), findsOneWidget);
    await choose(a.correct);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    final main = find.byKey(const ValueKey('moscow-main'));
    // Away from the ball, the main button is still about whoever is near.
    expect(find.descendant(of: main, matching: find.text(a.action)), findsNothing);
    world.player.pos = a.target;
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    expect(find.text('Étape 2 sur 3'), findsOneWidget);
    await choose('Retour au quartier');
    // At the ball, the main button picks it up. This step had no button.
    expect(find.descendant(of: main, matching: find.text(a.action)), findsOneWidget);
    await t.tap(main);
    await frames(t);
    expect(CityBook(store).paused, {10: 2});
    world.approach(a.who);
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    await t.tap(find.text('Répondre à Olga').hitTestable().last);
    await frames(t);
    await choose('Olga');
    expect(find.text('Mot 1 sur 3'), findsOneWidget);
    await choose('Écrire');
    await t.enterText(find.byType(TextField), 'wrong');
    await choose('Valider ce mot');
    expect(find.text('Mot 1 sur 3'), findsOneWidget);
    // A wrong word is told in the colour of « try again », not of success.
    expect(find.byKey(const ValueKey('moscow-retry')), findsOneWidget);
    expect(find.byKey(const ValueKey('moscow-ok')), findsNothing);
    await choose('Mots');
    for (final s in a.ru.split(' ')) {
      await t.tap(find.widgetWithText(FilledButton, s).last);
      await frames(t);
    }
    await choose('Valider');
    expect(CityBook(store).done, {10});
    // The mission ends on its own screen, with what it gave.
    expect(find.text('Mission terminée'), findsOneWidget);
    expect(find.text('+${a.reward} ₽'), findsOneWidget);
    expect(find.text('+30 XP'), findsOneWidget);
    // A first mission opens a district: it used to open without a word.
    expect(find.text('Ouvert · ${zones[3]}'), findsOneWidget);
    expect(find.text(a.ru), findsOneWidget);
    expect(find.text('Continuer la balade'), findsOneWidget);
    await t.tap(find.byTooltip('Carnet').last);
    await frames(t);
    await choose('Missions');
    expect(find.text(a.title), findsNothing);
    await choose('Terminées');
    await choose(a.title);
    expect(find.text('Rejouer'), findsOneWidget);
  });
  testWidgets('the constellation links three districts and keeps a backpack and a postcard', (t) async {
    final app = await enter(t);
    Future<void> choose(String label) async {
      await press(t, label);
      await frames(t);
    }

    await choose('Carnet');
    final b = t.widget<CityJournal>(find.byType(CityJournal)).book;
    for (final id in [2, 3, 4, 161, 30, 5, 6, 7, 169, 321]) {
      finish(b, adventures[id - 1]);
    }
    await choose('Un dessin dans le ciel');
    await choose('Лису!');
    await choose('Montrer ma carte à Zoya');
    await choose('Кита, пожалуйста.');
    await choose('Le dessin de ma carte');
    await choose('Aller au quai de Marina');
    await t.enterText(find.byType(TextField).last, 'лиса');
    await choose('Répondre');
    await choose('Retour au quai');
    final book = CityBook(app.read(learnerStoreProvider));
    expect(book.patch, 'fox');
    expect(book.memo['sky'], 'fox');
    expect(book.zone, 8);
    expect(book.light, CityBook(book.store).light);
    expect(book.active, isNull);
    expect(find.byTooltip('Quitter'), findsOneWidget);
  });
  testWidgets('Visit two neighborhoods, try an interior, start a named business and serve a local order', (t) async {
    final app = await enter(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<void> choose(String label) async {
      final f = named(label).last;
      await t.ensureVisible(f);
      await t.tap(f);
      await frames(t);
      await frames(t);
    }

    Future<void> openMap() async {
      await t.tap(find.byTooltip('Plan de Moscou'));
      await frames(t);
    }

    await openMap();
    expect(find.text('Retrouver quelqu’un'), findsNothing);
    expect(find.text('Tous les quartiers'), findsNothing);
    await t.tap(find.byTooltip(zones[4]));
    await frames(t);
    expect(find.text('Quartier verrouillé'), findsOneWidget);
    expect(find.text('Voyager ici · Gratuit'), findsNothing);
    final b1 = t.widget<CityJournal>(find.byType(CityJournal)).book;
    for (final id in [2, 3, 4, 161]) {
      finish(b1, adventures[id - 1]);
    }
    await t.tap(find.byTooltip(zones[4]));
    await frames(t);
    await choose('Voyager ici · Gratuit');
    expect(world.zone, 4);
    world.player.pos = world.door;
    await choose('Carnet');
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    await choose('Entrer · Planétarium');
    expect(world.inside, true);
    expect(world.nearest, Neighbor.inga);
    await choose('Sortir');
    await openMap();
    await t.tap(find.byTooltip(zones[1]));
    await frames(t);
    await choose('Voyager ici · Gratuit');
    for (final t1 in ['Дай лапу!', 'Прыгай!', 'Апорт!', 'Прыгай!']) {
      if (find.text('Parler à Olga').evaluate().isNotEmpty) await choose('Parler à Olga');
      await choose('Activités');
      await choose('Jouer avec Ryzhik');
      await choose(t1);
    }
    expect(world.trick, 'jump');
    // A trick steps back from the close-up so Ryzhik is in view, and the
    // outcome is said on the street instead of in the sheet that just closed.
    expect(find.byTooltip('Repartir'), findsNothing);
    expect(find.byKey(const ValueKey('moscow-notice')), findsOneWidget);
    expect(find.textContaining('Un saut de joie'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await choose('Carnet');
    await choose('Mes projets');
    await choose('Café des étangs');
    await t.enterText(find.byType(TextField).last, 'Chez Olga');
    await choose('Négocier mon premier stock');
    final target = find.textContaining('Demandez ').evaluate().map((e) => (e.widget as Text).data!).first;
    await choose(
      target.contains('cartons')
          ? 'Я беру две коробки.'
          : target.contains('livraison')
          ? 'Доставьте завтра, пожалуйста.'
          : 'Можно дешевле?',
    );
    await choose('Confirmer · −380 ₽');
    final b = CityBook(store);
    expect(b.signs.first, 'Chez Olga');
    expect(b.shops.first, 1);
    await choose(projectAnswers[0][b.order(0)]);
    expect(CityBook(store).balance, b.balance + 60);
    await choose('Voir mon enseigne');
    expect(world.signs.first, 'Chez Olga');
    expect(find.text('Chez Olga'), findsOneWidget);
  });

  test('Completed stories always remain reachable by explicit selection and no scripted visit overrides a prior ending', () async {
    final b = await fresh();
    final a = adventures[128];
    b.start(a);
    expect(b.active, isNull);
    while (b.available.isNotEmpty) {
      final next = b.available.first;
      finish(b, next);
    }
    expect(b.done, hasLength(360));
    expect(b.band, 4);
    expect(b.hasFinal(0), true);
    b.start(a, replaying: true);
    for (int i = 0; i < 3; i++) {
      b.advance();
    }
    expect(b.finish(ending: 'Autre fin'), 0);
    expect(b.memo['ending'], 'Séance privée');
    expect(b.suggestions, isEmpty);
  });

  test('Eight distinct missions advance the level. Replays, chats and manual legacy settings cannot skip it', () async {
    final b = await fresh();
    b.chat(Neighbor.inga);
    expect(b.known(Neighbor.inga), false);
    expect(b.placeLock(4), isNotNull);
    expect(b.missionLock(adventures[8]), contains(adventures.first.title));
    finish(b, adventures.first);
    expect(b.missionLock(adventures[8]), isNull);
    b.start(adventures.first, replaying: true);
    for (int i = 0; i < 3; i++) {
      b.advance();
    }
    b.finish();
    for (int i = 1; i < 7; i++) {
      finish(b, adventures[i]);
    }
    expect(b.band, 0);
    expect(b.placeLock(4), isNull);
    expect(b.doorLock(4), isNotNull);
    expect(b.missionLock(adventures[33]), isNotNull);
    finish(b, adventures[7]);
    expect(b.band, 1);
    expect(b.missionLock(adventures[33]), isNull);
    expect(CityBook(b.store).band, 1);
    await b.store.writeHistory(CityBook.key, '{"band":4,"paused":{"129":2}}');
    final legacy = CityBook(b.store);
    expect(legacy.band, 0);
    legacy.start(adventures[128]);
    expect(legacy.step, 2);
  });

  test('Moscow clock, local weather and safe purchases, savings, paid shifts and daily invitations', () async {
    final b = await fresh();
    b.updateClock(DateTime.utc(2026, 6, 2, 15));
    expect(b.light, 1);
    b.updateClock(DateTime.utc(2026, 6, 2, 19));
    expect(b.light, 2);
    expect(b.weather, isNot(2));
    b.zone = 0;
    expect(b.transfer(350), false);
    expect(b.transfer(100), true);
    expect(b.transfer(-101), false);
    expect(CityBook(b.store).savings, 100);
    b.zone = 2;
    expect(b.purchase(StreetShop.bags, 3), false);
    expect(b.purchase(StreetShop.hats, 3), true);
    expect(b.purchase(StreetShop.hats, 3), false);
    expect(b.balance, 20);
    b.zone = 5;
    expect(b.finishJob(1), false);
    expect(b.finishJob(0), true);
    expect(b.finishJob(0), false);
    expect(b.invite(2), true);
    b.closeInvite(solved: true);
    b.closeInvite(solved: true);
    expect(b.balance, 130);
    expect(b.invite(1), false);
    b.updateClock(DateTime.utc(2026, 6, 2, 21));
    expect(b.invite(1), true);
    expect(b.finishJob(0), true);
    for (final s in StreetShop.values) {
      final w = Neighborhood()..visit(s.zone);
      w.player.pos = s.pos + (s.side ? Offset(-s.pos.dx.sign * 1.4, 0) : const Offset(0, -1));
      expect(w.nearbyShop, s);
      expect(w.limits.any((r) => r.contains(w.player.pos)), false);
      w.dispose();
    }
  });

  testWidgets('Bank, agency and separate stores operate only at their street counters on a small screen', (t) async {
    final app = await enter(t);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<void> close() async {
      await t.tap(find.byTooltip('Fermer'));
      await frames(t);
    }

    Future<void> arrive(StreetShop place) async {
      await t.tap(find.byTooltip('Plan de Moscou'));
      await frames(t);
      await t.tap(find.byTooltip(zones[place.zone]));
      await frames(t);
      expect(find.textContaining('Entrer ·'), findsNothing);
      await press(t, 'Voyager ici · Gratuit');
      expect(world.zone, place.zone);
      expect(world.nearbyShop, isNull);
      world.player.pos = place.pos + (place.side ? Offset(-place.pos.dx.sign * 1.2, 0) : const Offset(0, -1.1));
      await press(t, 'Carnet');
      expect(find.text('Plan de Moscou'), findsNothing);
      expect(find.text('Heure et météo'), findsNothing);
      await close();
      await press(t, place.label);
    }

    await arrive(StreetShop.bank);
    await press(t, '100 ₽');
    expect(CityBook(store).savings, 100);
    await close();
    await arrive(StreetShop.work);
    expect(find.textContaining('Niveau requis'), findsNWidgets(4));
    await press(t, 'Au café');
    await press(t, 'Deux thés');
    expect(CityBook(store).balance, 265);
    await close();
    await arrive(StreetShop.hats);
    await press(t, 'Acheter et équiper · 180 ₽');
    expect(CityBook(store).collection, contains(3));
    expect(CityBook(store).balance, 85);
    // What is worn says so. The stall used to offer to equip it again.
    expect(find.text('Équipé'), findsOneWidget);
    expect(find.textContaining('Équiper'), findsNothing);
    await close();
    await press(t, 'Carnet');
    await press(t, 'Mes projets');
    expect(find.textContaining('Il manque 295 ₽'), findsNWidgets(2));
    expect(find.text('Quartier verrouillé'), findsOneWidget);
    await close();
  });

  testWidgets('The catalogue shows all missions on day one, locks sequels and keeps the story level automatic', (t) async {
    await enter(t);
    await press(t, 'Carnet');
    final book = t.widget<CityJournal>(find.byType(CityJournal)).book;
    await press(t, 'Missions');
    expect(find.text('360 histoires'), findsOneWidget);
    await press(t, 'C1');
    expect(book.band, 0);
    await t.enterText(find.byType(TextField).last, adventures[128].ru);
    await frames(t);
    await press(t, adventures[128].title);
    expect(find.text('Mission verrouillée'), findsOneWidget);
    expect(find.text('Accepter'), findsNothing);
  });

  testWidgets('A monthly pause saves the current mission step, shows remaining days and allows free roam', (t) async {
    final app = await enter(t);
    await press(t, 'Carnet');
    final b = t.widget<CityJournal>(find.byType(CityJournal)).book;
    await t.tap(find.byTooltip('Fermer'));
    await frames(t);
    b.start(adventures[9]);
    b.step = 2;
    app.read(moscowUsageProvider).value = DateTime.now().toUtc().add(const Duration(hours: 30));
    await frames(t);
    expect(find.textContaining('Revenez dans 2 jours'), findsOneWidget);
    expect(CityBook(b.store).paused[10], 2);
    await press(t, 'Continuer la balade');
    expect(find.byTooltip('Quitter'), findsOneWidget);
    expect(daysUntilReset(DateTime.utc(2027), DateTime.utc(2026, 12, 31, 23, 59)), 1);
  });

  test('Only Moscow on the first-party host receives auth and monthly rests are distinct from burst throttles', () async {
    final rest = ValueNotifier<DateTime?>(null);
    final api = LangQuestApi(baseUrl: '', accessToken: () async => 'test-token', installationId: 'test-key');
    final reset = DateTime.now().toUtc().add(const Duration(days: 3));
    final client = MoscowClient(
      MockClient((req) async {
        final trusted = req.url.host.startsWith('langquest-') && !req.body.contains('word');
        expect(req.headers['Authorization'], trusted ? 'Bearer test-token' : null);
        expect(req.headers['X-Installation-Id'], trusted ? 'test-key' : null);
        if (req.url.path == '/chat') {
          return http.Response(
            jsonEncode({
              'error': {
                'code': 'rate_limited',
                'details': {'reason': 'ai_monthly_rest', 'resumesAt': reset.toIso8601String()},
              },
            }),
            429,
          );
        }
        return http.Response('{"error":"limit"}', 429);
      }),
      api,
      rest,
    );
    final host = Uri.parse('https://langquest-moscow-pilot.langquest-nsh.workers.dev/');
    await client.post(host.resolve('/voice'));
    await client.post(host.resolve('/course-audio'), body: '{"kind":"word"}');
    await client.post(Uri.parse('https://preview.example/chat'));
    expect(rest.value, isNull);
    await client.post(host.resolve('/chat'));
    expect(rest.value, reset);
  });
}

void finish(CityBook b, Adventure a) {
  b.start(a);
  expect(b.active, a, reason: a.title);
  for (int i = 0; i < 3; i++) {
    b.advance();
  }
  b.finish(ending: a.id == 129 ? 'Séance privée' : null);
}
