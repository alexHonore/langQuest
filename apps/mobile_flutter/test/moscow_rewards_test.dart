@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/account/account_screen.dart';
import 'package:langquest_mobile/features/games/moscow/city_book.dart';
import 'package:langquest_mobile/features/games/moscow/journal.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'moscow_expansion_test.dart' show finish;
import 'moscow_test.dart' show enter, frames, press;
import 'support.dart';

/// What Balade à Moscou gives and keeps: gifts, festivals, the phrases to
/// recall, the objects of a mission and the save itself.
void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  // Noon in Moscow: only the two districts of the day celebrate.
  final noon = DateTime.utc(2026, 3, 15, 9);
  Future<CityBook> fresh() async {
    SharedPreferences.setMockInitialValues({});
    return CityBook(LearnerStore(await SharedPreferences.getInstance(), adventure: true), today: noon);
  }

  test('a resident gives one gift a day, and something made does not use it up', () async {
    final b = await fresh();
    expect(b.gift(Neighbor.olga), isTrue);
    expect(b.gift(Neighbor.olga), isFalse);
    expect(b.gifted(Neighbor.olga), isTrue);
    // A finished embroidery or postcard is its own reward that day.
    expect(b.gift(Neighbor.olga, 'made'), isTrue);
    expect(b.gift(Neighbor.olga, 'made'), isFalse);
    expect(b.gift(Neighbor.dima), isTrue);
    await b.checkpoint();
    // Leaving and coming back the same day does not hand it out again.
    expect(CityBook(b.store, today: noon).gift(Neighbor.olga), isFalse);
    b.updateClock(noon.add(const Duration(days: 1)));
    expect(b.gifted(Neighbor.olga), isFalse);
    expect(b.gift(Neighbor.olga), isTrue);
  });

  test('a festival is joined once and its souvenir stays after midnight', () async {
    final b = await fresh();
    final here = b.day % 9, quiet = (b.day + 1) % 9;
    expect(b.festival(here), isTrue);
    expect(b.festival(quiet), isFalse);
    expect(b.join(quiet), isFalse);
    expect(b.join(here), isTrue);
    expect(b.join(here), isFalse);
    expect(b.parties, {here});
    await b.checkpoint();
    final later = CityBook(b.store, today: noon.add(const Duration(days: 3)));
    expect(later.events, isEmpty);
    expect(later.parties, {here});
    // A damaged record never names a district that does not exist.
    later.memo['parties'] = '4,99,x,-1';
    expect(later.parties, {4});
  });

  test('a helped review keeps its step, an unaided one moves on, and the album says which', () async {
    final b = await fresh(), a = adventures.first;
    finish(b, a);
    expect(b.recall[1], 1);
    expect(b.mastery(1), 'Découverte');
    b.learn(a, independent: true);
    expect(b.due[1], b.day + 3);
    expect(b.mastery(1), 'En autonomie');
    // With the word tiles: no step forward, and no fall back to tomorrow.
    b.learn(a, independent: false);
    expect(b.recall[1], 2);
    expect(b.due[1], b.day + 3);
    b.learn(a, independent: true);
    expect(b.due[1], b.day + 7);
    expect(b.mastery(1), 'Réutilisée');
    b.learn(a, independent: false);
    expect(b.due[1], b.day + 7);

    final next = adventures[1];
    b.start(next);
    b.assisted = true;
    for (int i = 0; i < 3; i++) {
      b.advance();
    }
    b.finish();
    expect(b.mastery(2), 'Avec aide');
    b.learn(next, independent: true);
    expect(b.mastery(2), 'En autonomie');
  });

  test('the phrase that has waited longest is offered first', () async {
    final b = await fresh();
    b.done.addAll([1, 2, 3, 4, 5, 6]);
    b.due.addAll({1: b.day, 2: b.day - 3, 3: b.day - 9, 4: b.day + 2, 5: b.day - 3, 6: b.day - 1});
    expect(b.reviews.map((a) => a.id), [3, 2, 5, 6, 1]);
    // The four shown in the album are the four most overdue, not 1 to 4.
    expect(b.reviews.take(4).map((a) => a.id), isNot(contains(1)));
  });

  test('a mission that gives an object adds it, or pays it back when it was bought before', () async {
    final cap = adventures[312];
    expect(cap.id, 313);
    expect(missionGifts[313], 3);
    final b = await fresh();
    b
      ..active = cap
      ..step = 3;
    expect(b.finish(), cap.reward);
    expect(b.collection, contains(3));
    expect(b.balance, 300 + cap.reward);

    final owner = await fresh();
    owner.collection.add(3);
    owner
      ..active = cap
      ..step = 3;
    owner.finish();
    expect(owner.collection, contains(3));
    expect(owner.balance, 300 + cap.reward + prices[3]);
    // Every such mission names an object that exists and has a price.
    for (final e in missionGifts.entries) {
      expect(adventures[e.key - 1].id, e.key);
      expect(prices[e.value], greaterThan(0));
      expect(perks[e.value], isNotEmpty);
    }
  });

  test('one unreadable field does not empty the rest of the save', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LearnerStore(await SharedPreferences.getInstance(), adventure: true);
    await store.writeHistory(
      CityBook.key,
      jsonEncode({
        'balance': 900,
        'xp': 80,
        // Lists that are not lists, a memo that is not a map.
        'done': {'1': true},
        'items': 'cap',
        'memo': ['a'],
        'days': 7,
        'events': 'x',
        'friends': {'3': 4},
        'recall': {'2': 2},
        'due': {'2': 12},
        'stages': {'1': 2},
      }),
    );
    final b = CityBook(store, today: noon);
    expect(b.balance, 900);
    expect(b.xp, 80);
    expect(b.done, isEmpty);
    expect(b.collection, isEmpty);
    // Everything after the first bad field used to come back empty, and the
    // next save wrote that over the record.
    expect(b.friends, {3: 4});
    expect(b.recall, {2: 2});
    expect(b.due, {2: 12});
    expect(b.shops, [2, 0, 0]);
  });

  test('a save that cannot be read is kept aside, and a full reset forgets the city', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LearnerStore(await SharedPreferences.getInstance(), adventure: true);
    const broken = '{"balance": 1250, "done": [1, 2';
    await store.writeHistory(CityBook.key, broken);
    final b = CityBook(store, today: noon);
    expect(b.balance, 300);
    await pumpEventQueue();
    expect(store.readHistory('${CityBook.key}.bak'), broken);
    // A new city is not a broken save: nothing is set aside for it.
    SharedPreferences.setMockInitialValues({});
    final clean = LearnerStore(await SharedPreferences.getInstance(), adventure: true);
    CityBook(clean, today: noon);
    await pumpEventQueue();
    expect(clean.readHistory('${CityBook.key}.bak'), isNull);

    b.earn(Neighbor.olga, 40);
    await b.checkpoint();
    await store.writeHistory('${CityBook.key}.portrait', 'AAAA');
    await CityBook.reset(store);
    expect(store.readHistory(CityBook.key), isNull);
    expect(store.readHistory('${CityBook.key}.portrait'), isNull);
    expect(store.readHistory('${CityBook.key}.bak'), isNull);
    expect(CityBook(store, today: noon).balance, 300);
  });

  testWidgets('« Tout réinitialiser » in Réglages also forgets the city, and says so', (t) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(780, 1688);
    addTearDown(t.view.reset);
    final overrides = await testOverrides(device: 'fr', adventure: true);
    final store = LearnerStore(await SharedPreferences.getInstance(), adventure: true);
    final city = CityBook(store, today: noon)..earn(Neighbor.olga, 500);
    await city.checkpoint();
    await store.writeHistory('${CityBook.key}.portrait', 'AAAA');
    await t.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AccountScreen(),
        ),
      ),
    );
    await frames(t);
    final l10n = AppLocalizations.of(t.element(find.byType(AccountScreen)));
    await t.scrollUntilVisible(find.text(l10n.resetAll), 300, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text(l10n.resetAll));
    await frames(t);
    expect(find.textContaining('Balade à Moscou'), findsOneWidget);
    await t.tap(find.text(l10n.resetConfirm));
    await frames(t);
    expect(store.readHistory(CityBook.key), isNull);
    expect(store.readHistory('${CityBook.key}.portrait'), isNull);
    expect(CityBook(store, today: noon).balance, 300);
  });

  testWidgets('Ryzhik’s tricks pay once a day, however often the choice changes', (t) async {
    await enter(t);
    final main = find.byKey(const ValueKey('moscow-main'));
    // An order closes the sheet and the talk: walk back to Olga each time.
    Future<void> ryzhik() async {
      expect(find.descendant(of: main, matching: find.textContaining('Olga')), findsOneWidget);
      await t.tap(main);
      await frames(t);
      await press(t, 'Activités');
      await press(t, 'Jouer avec Ryzhik');
    }

    await t.tap(main);
    await frames(t);
    await press(t, 'Activités');
    final b = t.widget<CityJournal>(find.byType(CityJournal)).book;
    // A noon without a festival at the ponds, whose host is Olga: it would
    // add its own 45 ₽ to the first order.
    var day = noon;
    b.updateClock(day);
    while (b.festival(1)) {
      b.updateClock(day = day.add(const Duration(days: 1)));
    }
    await press(t, 'Jouer avec Ryzhik');
    final before = b.balance, bond = b.bond(Neighbor.olga);
    await press(t, 'Дай лапу!');
    expect(b.balance, before + 25);
    expect(b.bond(Neighbor.olga), bond + 1);
    // Alternating two orders used to pay 25 ₽, 10 XP and a friendship point
    // on every tap, without end.
    for (final order in ['Прыгай!', 'Дай лапу!', 'Апорт!']) {
      await ryzhik();
      await press(t, order);
    }
    expect(b.balance, before + 25);
    expect(b.bond(Neighbor.olga), bond + 1);
    // The dog still answers every order.
    expect(b.memo['visit${Neighbor.olga.slot}'], 'La balle rouge');
  });

  testWidgets('the festival can be joined at its host whatever was made before, and drawing the same animal keeps the postcard', (t) async {
    await enter(t);
    Future<void> choose(String label) async {
      await press(t, label);
      await frames(t);
    }

    await choose('Carnet');
    final b = t.widget<CityJournal>(find.byType(CityJournal)).book;
    // A day on which neither the park nor the quay celebrates at noon.
    var day = DateTime.utc(2026, 6, 1, 9);
    for (int i = 0; i < 9; i++) {
      b.updateClock(day);
      if (!b.festival(4) && !b.festival(8) && !b.festival(3)) break;
      day = day.add(const Duration(days: 1));
    }
    expect(b.festival(4) || b.festival(8), isFalse);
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
    expect(b.memo['sky'], 'fox');
    expect(b.events, isEmpty);
    await choose('Retour au quai');

    // Evening: every district celebrates. Marina's postcard is already
    // made, which used to leave her festival with no way to join it.
    b.updateClock(day.add(const Duration(hours: 10)));
    expect(b.festival(8), isTrue);
    final quay = '${eventTitles[8]} · +45 ₽';
    await choose('Carnet');
    await choose('Mon ciel de Moscou');
    var before = b.balance;
    await choose(quay);
    expect(b.balance, before + 45);
    expect(b.parties, {8});
    expect(find.text(quay), findsNothing);
    expect(b.memo['sky'], 'fox');

    // Inga's only ended in a gift by drawing again, which erased the
    // embroidery and the postcard.
    await choose('Retour au quai');
    await choose('Carnet');
    await choose('Messages et invitations');
    await choose(eventTitles[4]);
    before = b.balance;
    await choose('${eventTitles[4]} · +45 ₽');
    expect(b.balance, before + 45);
    expect(b.parties, {4, 8});
    await choose('Лису!');
    expect(b.memo['sky'], 'fox');
    expect(b.memo['sewn'], 'fox');
    expect(b.patch, 'fox');
  });
}
