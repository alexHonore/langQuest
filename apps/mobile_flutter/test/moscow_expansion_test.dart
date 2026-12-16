@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/features/games/moscow/stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'moscow_test.dart' show enter, frames, press;

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  Future<CityBook> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return CityBook(LearnerStore(await SharedPreferences.getInstance(), adventure: true), today: DateTime.utc(2026, 3, 15));
  }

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
    Future<void> choose(String label) => press(t, label);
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
    world.player.pos = a.target;
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    await choose('Retour au quartier');
    await choose(a.action);
    world.approach(a.who);
    await t.tap(find.byTooltip('Détails de la mission'));
    await frames(t);
    await t.tap(find.text('Relever le défi').hitTestable().last);
    await frames(t);
    await choose('Olga');
    for (final s in a.ru.split(' ')) {
      await choose(s);
    }
    await choose('Valider');
    expect(CityBook(store).done, {10});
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
    await choose('Un dessin dans le ciel');
    await choose('Лису!');
    await choose('Montrer ma carte à Zoya');
    await choose('Кита, пожалуйста.');
    await choose('Le dessin de ma carte');
    await choose('Retrouver Marina');
    await t.enterText(find.byType(TextField).last, 'лиса');
    await choose('Répondre');
    await choose('Retour au quai');
    final book = CityBook(app.read(learnerStoreProvider));
    expect(book.patch, 'fox');
    expect(book.memo['sky'], 'fox');
    expect(book.zone, 8);
    expect(book.light, 2);
    expect(book.active, isNull);
    expect(find.text('Quitter'), findsOneWidget);
  });
  testWidgets('Visit two neighborhoods, try an interior, start a named business and serve a local order', (t) async {
    final app = await enter(t);
    final store = app.read(learnerStoreProvider);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    Future<void> choose(String label) async {
      final f = find.text(label).last;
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
    await choose('1 · Parc Orbite');
    expect(world.zone, 4);
    await openMap();
    await choose('Entrer · Planétarium');
    expect(world.inside, true);
    expect(world.nearest, Neighbor.inga);
    await choose('Sortir');
    await openMap();
    await choose('4 · Étangs propres');
    for (final t1 in ['Дай лапу!', 'Прыгай!', 'Апорт!', 'Прыгай!']) {
      if (find.text('Parler à Olga').evaluate().isNotEmpty) await choose('Parler à Olga');
      await choose('Activités');
      await choose('Jouer avec Ryzhik');
      await choose(t1);
    }
    expect(world.trick, 'jump');
    await choose('Repartir');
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
    for (int i = 0; i < 3; i++) {
      b.advance();
    }
    b.finish(ending: 'Séance privée');
    expect(b.hasFinal(0), true);
    b.start(a, replaying: true);
    for (int i = 0; i < 3; i++) {
      b.advance();
    }
    b.finish(ending: 'Autre fin');
    expect(b.memo['ending'], 'Séance privée');
    expect(b.suggestions, everyElement(isNot(a)));
    for (int level = 0; level < 5; level++) {
      b.band = level;
      expect(b.suggestions, hasLength(level == 4 ? 71 : 72));
    }
  });
}
