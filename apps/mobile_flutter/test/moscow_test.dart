@TestOn('vm')
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/clip_player_provider.dart';
import 'package:langquest_mobile/core/audio/course_speech.dart';
import 'package:langquest_mobile/core/audio/word_clips.dart';
import 'package:langquest_mobile/core/backend/account.dart';
import 'package:langquest_mobile/core/backend/api_client.dart';
import 'package:langquest_mobile/core/backend/curriculum_ids.dart';
import 'package:langquest_mobile/core/backend/server_course.dart';
import 'package:langquest_mobile/core/backend/speech_check.dart';
import 'package:langquest_mobile/core/learning/journey.dart';
import 'package:langquest_mobile/core/services/app_state.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/features/call/call_screen.dart';
import 'package:langquest_mobile/features/games/moscow/bubble.dart';
import 'package:langquest_mobile/features/games/moscow/dialogue.dart';
import 'package:langquest_mobile/features/games/moscow/guest.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';
import 'package:langquest_mobile/features/games/moscow/preferences.dart';
import 'package:langquest_mobile/features/games/moscow/stage.dart';
import 'package:langquest_mobile/features/learn/record_take.dart';
import 'package:langquest_mobile/main.dart';
import 'package:langquest_mobile/navigation/app_router.dart';

import 'call_fakes.dart';
import 'recording_fakes.dart';
import 'support.dart';

final russian = testBundle.course('russian', 'fr')!;

http.Response _sound() => http.Response.bytes(List.filled(4800, 1), 200, headers: {'content-type': 'audio/pcm;rate=24000'});

class _RouteSwitch extends FakeClipPlayer implements CheckedClipPlayer {
  _RouteSwitch() : super(instant: true);
  final attempts = <String>[];
  @override
  Future<bool> playChecked(String url, {double rate = 1}) async {
    if (url.startsWith('data:')) {
      attempts.add(url);
      if (attempts.length == 1) return false;
    }
    await play(url, rate: rate);
    return true;
  }
}

Future<void> frames(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<ProviderContainer> enter(
  WidgetTester t, {
  String from = 'fr',
  FakeConversationServer? live,
  GuestPractice? guest,
  FakeChecker? check,
  FakeRecorder Function()? factory,
  FakeClipPlayer? player,
  bool welcome = false,
  // The live conversation speaks (the server makes a voice for each reply).
  bool liveVoice = false,
  // How the learner reads Russian. These tests name buttons in Cyrillic, so
  // they choose it; null leaves the app's own default (Latin letters first).
  ScriptDisplay? script = ScriptDisplay.nativeFirst,
}) async {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = const Size(780, 1688);
  addTearDown(t.view.reset);
  // Each screen owns and disposes its player. Hand the spy only to the game.
  FakeClipPlayer? nextPlayer;
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        ...await testOverrides(
          device: from,
          adventure: true,
          speech: CourseSpeech(Uri.https('course.test'), MockClient((r) async => jsonDecode(r.body)['kind'] == 'moscow' ? _sound() : http.Response('', 404))),
        ),
        clipPlayerFactoryProvider.overrideWithValue(() {
          final next = nextPlayer;
          nextPlayer = null;
          return next ?? FakeClipPlayer();
        }),
        takeRecorderFactoryProvider.overrideWithValue(factory),
        if (check != null) speechCheckerProvider.overrideWithValue(check),
        if (guest != null) moscowGuestProvider.overrideWithValue(guest),
        if (live != null) ...[
          apiProvider.overrideWithValue(LangQuestApi(baseUrl: 'https://api.test', accessToken: () async => 't', client: live.client)),
          liveCallCourseProvider.overrideWithValue(
            ServerCourse(enrollmentId: 'learner', targetVarietyId: 'ru', liveConversation: true, voiceConversation: liveVoice),
          ),
        ],
      ],
      child: const LangQuestApp(),
    ),
  );
  final container = ProviderScope.containerOf(t.element(find.byType(LangQuestApp)));
  container.read(appStateProvider.notifier)
    ..setReduceMotion(true)
    ..enroll('russian', from);
  if (script != null) container.read(appStateProvider.notifier).setScriptDisplay('russian', script);
  container.read(appRouterProvider).go('/play');
  await frames(t);
  nextPlayer = player;
  if (from == 'fr') {
    await press(t, 'Balade à Moscou');
    // A first visit opens on the welcome. Most tests start once it is read.
    if (!welcome && find.text('Bienvenue à Moscou').evaluate().isNotEmpty) await press(t, 'Commencer');
  }
  return container;
}

/// The icon buttons of the top bar are named by their tooltip.
Finder named(String title) => find.byWidgetPredicate((w) => (w is Text && w.data == title) || (w is Tooltip && w.message == title));

Future<void> press(WidgetTester t, String title) async {
  final finder = named(title);
  expect(finder, findsWidgets, reason: title);
  await t.ensureVisible(finder.first);
  await t.tap(finder.first);
  await frames(t);
}

Future<void> send(WidgetTester t, String words) async {
  await t.enterText(find.byKey(const ValueKey('moscow-reply')), words);
  await t.testTextInput.receiveAction(TextInputAction.send);
  await frames(t);
}

Future<void> settings(WidgetTester t) async {
  await t.tap(find.byTooltip('Réglages'));
  await frames(t);
}

Future<void> closeSettings(WidgetTester t) async {
  await t.tap(find.byTooltip('Fermer les réglages'));
  await frames(t);
}

Future<void> freedom(WidgetTester t, int n) async {
  expect(find.text('Liberté de parole'), findsNothing);
  await settings(t);
  await press(t, '$n');
  await closeSettings(t);
  expect(find.text('Liberté de parole'), findsNothing);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });
  test('walking speed, joystick gain and camera turn rate adjust independently', () {
    Neighborhood walk({int speed = 100, int sensitivity = 100, int camera = 100, double travel = 28, bool right = false, bool key = false}) {
      final prefs = MovementSettings()
        ..speed = speed
        ..sensitivity = sensitivity
        ..camera = camera;
      final world = Neighborhood(movement: prefs);
      addTearDown(world.dispose);
      world.grab(Offset.zero);
      world.drag(right ? Offset(travel, 0) : Offset(0, -travel), digital: key);
      world.tick(.1);
      return world;
    }

    // 100% now matches the former 160% gain, with the same tap zone.
    for (final radius in [6.0, 17.0, 28.0, 33.5, 50.0, 90.0]) {
      final previous = ((radius - 6) / 44 * 1.6).clamp(0, 1);
      expect(walk(travel: radius).player.pos.dy, closeTo(.305 * previous, .0001));
    }
    expect(walk(speed: 150).player.pos.dy, closeTo(.366, .0001));
    expect(walk(sensitivity: 50).player.pos.dy, closeTo(.122, .0001));
    expect(walk(sensitivity: 200).player.pos.dy, closeTo(.305, .0001));
    expect(walk(sensitivity: 200, travel: 5).walking, isFalse);
    expect(walk(sensitivity: 50, travel: 50, key: true).player.pos.dy, closeTo(.305, .0001));
    expect(walk(camera: 50).player.pos.dy, closeTo(.244, .0001));
    final rate = walk(right: true).yaw;
    expect(walk(right: true, camera: 150).yaw, closeTo(rate * 1.5, .0001));
    expect(walk(right: true, speed: 50).yaw, closeTo(rate, .0001));
    expect(walk(right: true, travel: 90, sensitivity: 50).yaw, closeTo(rate / .8, .0001));
    final turn = walk(right: true, travel: 60);
    for (var i = 0; i < 10; i++) {
      turn.tick(.1);
    }
    final before = turn.yaw;
    turn.tick(.1);
    expect((turn.yaw - before) / .1, closeTo(1.92 * 1.10, .0001));
  });

  test('a long drag eases into a capped run and returns to a walk from the same contact', () {
    const contact = Offset(148, 603);
    for (final sensitivity in [50, 100, 200]) {
      final world = Neighborhood()..movement.sensitivity = sensitivity;
      addTearDown(world.dispose);
      world.grab(contact);
      double pace(double radius, {bool key = false}) {
        final before = world.player.pos;
        world.drag(contact - Offset(0, radius), digital: key);
        world.tick(1 / 60);
        return (world.player.pos.dy - before.dy) * 60;
      }

      expect(pace(65), closeTo(3.05, .0001));
      expect(pace(90), closeTo(3.05, .0001));
      final rising = [for (var r = 95; r <= 150; r += 5) pace(r.toDouble())];
      for (var i = 1; i < rising.length; i++) {
        expect(rising[i], greaterThan(rising[i - 1]));
      }
      expect(rising[5], closeTo(3.05 * 1.3, .0001));
      expect(rising.last, closeTo(3.05 * 1.6, .0001));
      expect(pace(500), closeTo(rising.last, .0001));
      expect(pace(120), closeTo(rising[5], .0001));
      expect(pace(80), closeTo(3.05, .0001));
      world.movement.speed = 150;
      expect(pace(170), closeTo(3.05 * 1.6 * 1.5, .0001));
      expect(pace(170, key: true), closeTo(3.05 * 1.5, .0001));
      expect(pace(0), 0);
      expect(world.player.stride, 0);
    }
  });

  test('running changes distance without amplifying steering or the reverse camera', () {
    const screen = Size(390, 844);
    for (final direction in [const Offset(1, 0), const Offset(-.8, .6), const Offset(0, 1)]) {
      Neighborhood held(double radius) {
        final world = Neighborhood();
        addTearDown(world.dispose);
        world.grab(Offset.zero);
        world.drag(direction * radius);
        for (var i = 0; i < 18; i++) {
          world.tick(1 / 60);
        }
        return world;
      }

      final walk = held(70), run = held(180);
      expect(run.yaw, closeTo(walk.yaw, .00001));
      expect(StreetCamera(screen, run).distance, closeTo(StreetCamera(screen, walk).distance, .00001));
      expect((run.player.pos - walk.player.pos * 1.6).distance, lessThan(.00001));
      expect(run.player.step, inExclusiveRange(walk.player.step, walk.player.step * 1.6));
      run.stop();
      final end = run.player.pos;
      run.tick(.1);
      expect(run.player.pos, end);
      expect(run.player.stride, 0);
    }
  });

  test('old looks are preserved and invalid wardrobe and movement values are bounded', () {
    final old = Look.from({'hair': 2, 'color': 4, 'jacket': 3, 'hat': 4, 'skin': 1, 'glasses': true});
    expect([old.hair, old.color, old.jacket, old.skin], [2, 4, 3, 1]);
    expect(old.hasHat, isFalse);
    expect(old.sex, AvatarSex.neutral);
    expect(old.outfit, Outfit.hoodie);
    expect(old.backpack, isTrue);
    expect(old.glasses, isTrue);
    expect(Look.from({'sex': '?', 'outfit': '?', 'pants': -3, 'hair': 100}).toJson(), Look().toJson());
    expect(MovementSettings.from({}, quick: false).camera, 75);
    expect(MovementSettings.from({'speed': -3, 'camera': 800, 'sensitivity': 'unknown'}).toJson(), {'speed': 50, 'camera': 150, 'sensitivity': 100});
    for (final sex in AvatarSex.values) {
      for (final outfit in Outfit.values) {
        for (var i = 0; i < hairStyles.length; i++) {
          final look = Look()
            ..sex = sex
            ..outfit = outfit
            ..hair = i
            ..pants = 4
            ..backpack = false;
          expect(Look.from(jsonDecode(jsonEncode(look))).toJson(), look.toJson());
        }
      }
    }
  });

  testWidgets('sliders on a small phone apply to walking and survive reopening, reset preserves other choices', (t) async {
    final app = await enter(t);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    await settings(t);
    await press(t, '3');
    final store = app.read(learnerStoreProvider);
    expect(find.byType(Slider), findsNWidgets(3));
    for (final key in ['speed', 'sensitivity', 'camera']) {
      final slider = find.byKey(ValueKey('moscow-$key'));
      await t.ensureVisible(slider);
      await frames(t);
      await t.dragFrom(t.getCenter(slider), Offset(key == 'camera' ? -92 : 79, 0));
      await frames(t);
    }
    final saved = CitySettings.load(store).movement;
    expect(saved.speed, greaterThan(100));
    expect(saved.sensitivity, greaterThan(100));
    expect(saved.camera, lessThan(100));
    await closeSettings(t);
    expect(t.widget<StreetStage>(find.byType(StreetStage)).world!.movement.toJson(), saved.toJson());
    await press(t, 'Quitter');
    await press(t, 'Balade à Moscou');
    expect(t.widget<StreetStage>(find.byType(StreetStage)).world!.movement.toJson(), saved.toJson());
    await settings(t);
    await press(t, 'Réinitialiser');
    expect(CitySettings.load(store).movement.toJson(), MovementSettings().toJson());
    expect(CitySettings.load(store).level, 3);
    await closeSettings(t);
  });

  testWidgets('avatar choices are previewed, saved on the street and restored after reopening', (t) async {
    final app = await enter(t);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    await settings(t);
    await press(t, 'Modifier mon avatar');
    await press(t, 'Femme');
    await press(t, 'Cheveux');
    await press(t, 'Tresses');
    await press(t, 'Bonnet');
    await press(t, 'Tenue');
    await press(t, 'Manteau');
    await press(t, 'Bas');
    final khaki = find.bySemanticsLabel('Pantalon · Kaki');
    await t.ensureVisible(khaki);
    await t.tap(khaki);
    await frames(t);
    t.view.physicalSize = const Size(1376, 640);
    await frames(t);
    await press(t, 'Accessoires');
    await press(t, 'Sac à dos');
    await press(t, 'Visage');
    await press(t, 'Homme');
    final draft = t.widget<StreetStage>(find.byType(StreetStage)).look;
    expect(draft.sex, AvatarSex.male);
    expect(draft.hair, 3);
    expect(draft.hasHat, isFalse);
    expect(draft.outfit, Outfit.coat);
    expect(draft.pants, 3);
    expect(draft.backpack, isFalse);
    await press(t, 'Enregistrer');
    await closeSettings(t);
    expect(t.widget<StreetStage>(find.byType(StreetStage)).look.toJson(), draft.toJson());
    expect(CitySettings.load(app.read(learnerStoreProvider)).look.toJson(), draft.toJson());
    await settings(t);
    await press(t, 'Modifier mon avatar');
    await press(t, 'Femme');
    await t.tap(find.byTooltip('Annuler'));
    await frames(t);
    await closeSettings(t);
    expect(t.widget<StreetStage>(find.byType(StreetStage)).look.sex, AvatarSex.male);
  });

  test('legacy hidden hats and new black hats round-trip without changing other colours', () {
    final old = Look.from({'hat': 4, 'hair': 5, 'outfit': 'coat'});
    expect(old.hasHat, isFalse);
    expect(old.hair, 5);
    expect(old.outfit, Outfit.coat);
    expect(Look.from(old.toJson()).hasHat, isFalse);
    final black = Look.from({'hat': 4, 'hasHat': true, 'shoeColor': 12, 'frames': -1});
    expect(black.hasHat, isTrue);
    expect(black.hat, 4);
    expect(black.shoeColor, isNull);
    expect(black.frames, Look().frames);
    expect(Look.from(black.toJson()).toJson(), black.toJson());
  });

  testWidgets('new wardrobe and independent accessory colours persist across a game restart', (t) async {
    final app = await enter(t);
    Future<void> pick(String label) async {
      final option = find.bySemanticsLabel(label);
      await t.ensureVisible(option);
      await frames(t);
      await t.tap(option);
      await frames(t);
    }

    await settings(t);
    await press(t, 'Modifier mon avatar');
    await press(t, 'Homme');
    await press(t, 'Barbe courte');
    await press(t, 'Cheveux');
    await press(t, 'Deux chignons');
    await pick('Élastiques · Rose');
    await press(t, 'Tenue');
    await press(t, 'Manteau');
    await pick('Écharpe · Kaki');
    await press(t, 'Costume');
    await pick('Cravate · Marine');
    await press(t, 'Bas');
    await press(t, 'Cargo');
    await press(t, 'Chaussures');
    await press(t, 'Derbies');
    await pick('Chaussures · Cognac');
    await press(t, 'Accessoires');
    await pick('Couleur du bonnet · Noir');
    await press(t, 'Lunettes');
    await pick('Monture · Rouge');
    await pick('Couleur du sac · Violet');
    await press(t, 'Sac à dos');
    await press(t, 'Enregistrer');
    await closeSettings(t);
    final saved = CitySettings.load(app.read(learnerStoreProvider)).look;
    expect(saved.sex, AvatarSex.male);
    expect(saved.facialHair, FacialHair.beard);
    expect(saved.hair, 13);
    expect(saved.bands, 8);
    expect(saved.outfit, Outfit.suit);
    expect(saved.scarf, 9);
    expect(saved.tie, 6);
    expect(saved.bottom, Bottom.cargo);
    expect(saved.shoes, Footwear.derby);
    expect(saved.shoeColor, 10);
    expect(saved.hasHat, isTrue);
    expect(saved.hat, 4);
    expect(saved.glasses, isTrue);
    expect(saved.frames, 3);
    expect(saved.backpack, isFalse);
    expect(saved.bag, 7);
    await press(t, 'Quitter');
    await press(t, 'Balade à Moscou');
    expect(t.widget<StreetStage>(find.byType(StreetStage)).look.toJson(), saved.toJson());
    await settings(t);
    await press(t, 'Modifier mon avatar');
    await press(t, 'Accessoires');
    await press(t, 'Sac à dos');
    expect(find.text('Couleur du sac · Violet'), findsOneWidget);
    await press(t, 'Enregistrer');
    await closeSettings(t);
    expect(CitySettings.load(app.read(learnerStoreProvider)).look.backpack, isTrue);
  });

  test('a single held side input keeps turning and completes a circle in either direction', () {
    for (final sign in [-1.0, 1.0]) {
      final world = Neighborhood()..reduced = true;
      addTearDown(world.dispose);
      const origin = Offset(145, 621);
      world.grab(origin);
      world.drag(origin + Offset(sign * 90, 0));
      var farthest = 0.0;
      for (int i = 0; i < 300 && sign * world.yaw < 2 * math.pi; i++) {
        final before = world.player.pos;
        final yaw = world.yaw;
        world.tick(1 / 60);
        final step = world.player.pos - before;
        final view = (yaw + world.yaw) / 2;
        expect(sign * (world.yaw - yaw), inExclusiveRange(0, .04));
        expect(sign * (step.dx * math.cos(view) - step.dy * math.sin(view)), closeTo(3.05 / 60, .0001));
        farthest = math.max(farthest, world.player.pos.distance);
      }
      expect(sign * world.yaw, greaterThanOrEqualTo(2 * math.pi));
      expect(farthest, greaterThan(2.5));
      expect(world.player.pos.distance, lessThan(.3));
      final stop = world.player.pos, angle = world.yaw;
      world.stop();
      world.tick(.1);
      expect(world.player.pos, stop);
      expect(world.yaw, angle);
      expect(world.moving, isFalse);
    }
  });

  test('the original contact controls every bearing and speed, even beyond the stick radius', () {
    for (int i = 0; i < 32; i++) {
      final world = Neighborhood()..yaw = .9;
      final direction = i * math.pi / 16;
      const at = Offset(120, 550);
      final push = Offset(math.sin(direction), -math.cos(direction));
      world.grab(at);
      world.drag(at + push * 4.9);
      world.tick(.1);
      expect(world.player.pos, Offset.zero);
      final initial = world.yaw;
      world.drag(at + push * 160);
      world.tick(1 / 60);
      final bearing = direction + (initial + world.yaw) / 2;
      expect(world.player.pos.dx, closeTo(4.88 / 60 * math.sin(bearing), .00001));
      expect(world.player.pos.dy, closeTo(4.88 / 60 * math.cos(bearing), .00001));
      final pos = world.player.pos;
      world.drag(at);
      world.tick(.1);
      expect(world.player.pos, pos);
      world.drag(at - push * 28);
      world.tick(1 / 60);
      expect((world.player.pos - pos).distance, closeTo(3.05 * .8 / 60, .00001));
      world.dispose();
    }
  });

  test('sweeping the same thumb through forward and left immediately changes the walk relative to the view', () {
    final world = Neighborhood();
    addTearDown(world.dispose);
    const origin = Offset(83, 491);
    world.grab(origin);
    world.drag(origin + const Offset(55, 0));
    for (int i = 0; i < 50; i++) {
      world.tick(1 / 60);
    }
    expect(world.yaw, inExclusiveRange(1.63, 1.65));
    final corner = world.player.pos;
    world.drag(origin + const Offset(0, -55));
    for (int i = 0; i < 15; i++) {
      world.tick(1 / 60);
    }
    expect(world.player.pos.dx - corner.dx, greaterThan(.74));
    final start = world.player.pos;
    final heading = world.yaw;
    world.drag(origin + const Offset(-55, 0));
    world.tick(.1);
    expect(world.player.pos.dy - start.dy, greaterThan(.29));
    expect(world.yaw, lessThan(heading));
  });

  test('reverse keeps its bearing, opens the foreground smoothly and settles without turning on release', () {
    const size = Size(390, 844);
    final world = Neighborhood()..yaw = .8;
    addTearDown(world.dispose);
    final start = StreetCamera(size, world);
    world.grab(Offset.zero);
    world.drag(const Offset(0, 54));
    world.tick(.04);
    final early = StreetCamera(size, world);
    for (int i = 0; i < 50; i++) {
      world.drag(Offset(i.isEven ? 2 : -2, 54));
      world.tick(1 / 60);
    }
    final reverse = StreetCamera(size, world);
    expect(reverse.heading, start.heading);
    expect(early.distance, inExclusiveRange(start.distance, reverse.distance));
    expect(reverse.point(world.player.pos, 0).dy, lessThan(start.point(Offset.zero, 0).dy - 30));
    expect(world.player.pos.dx, lessThan(-1.7));
    expect(world.player.pos.dy, lessThan(-1.7));
    expect(angleDelta(world.player.yaw, start.heading + math.pi).abs(), lessThan(.05));
    final end = world.player.pos;
    world.stop();
    for (int i = 0; i < 60; i++) {
      world.tick(1 / 60);
    }
    expect(world.player.pos, end);
    expect(world.yaw, start.heading);
    expect(StreetCamera(size, world).distance, start.distance);
    expect(world.moving, isFalse);
  });

  test('diagonal steering agrees across frame rates, with gentler turns when reversing or on slow follow', () {
    Neighborhood follow(int fps, {int camera = 100, bool reverse = false}) {
      final world = Neighborhood()..movement.camera = camera;
      addTearDown(world.dispose);
      world.grab(Offset.zero);
      world.drag(Offset(36, reverse ? 36 : -36));
      for (int i = 0; i < fps; i++) {
        world.tick(1 / fps);
      }
      return world;
    }

    final fast = follow(60);
    for (final fps in [30, 120]) {
      final other = follow(fps);
      expect(other.yaw, closeTo(fast.yaw, .002));
      expect((other.player.pos - fast.player.pos).distance, lessThan(.005));
    }
    expect(follow(60, camera: 75).yaw, inExclusiveRange(0, fast.yaw));
    expect(follow(60, reverse: true).yaw, inExclusiveRange(0, fast.yaw));
  });

  test('walking and running at top speed stop at the same pond edge at different frame rates', () {
    for (final fps in [30, 60, 120]) {
      for (final radius in [55.0, 180.0]) {
        final world = Neighborhood()
          ..yaw = math.pi / 2
          ..movement.speed = 150;
        addTearDown(world.dispose);
        world.player.pos = const Offset(2.5, 10);
        world.grab(Offset.zero);
        world.drag(Offset(0, -radius));
        for (int i = 0; i < fps; i++) {
          world.tick(1 / fps);
          expect(Neighborhood.clear(world.player.pos), isTrue);
        }
        expect(world.player.pos.dx, closeTo(pond.left - .3, .001));
        expect(world.player.stride, 0);
      }
    }
  });

  test('all four encounters ease into a two-person view and return to the same spot', () {
    for (final visitor in [Neighbor.olga, Neighbor.dima, Neighbor.valentina, Neighbor.dmitri]) {
      final world = Neighborhood();
      final npc = world.people[visitor]!;
      if (visitor == Neighbor.valentina) world.player.pos = const Offset(1.5, 3.4);
      if (visitor == Neighbor.dmitri) world.player.pos = const Offset(0, 11);
      final p = world.player.pos, q = npc.pos;
      const size = Size(390, 844);
      final start = StreetCamera(size, world);
      world.converse(visitor);
      world.tick(.1);
      expect(world.focusAmount, inExclusiveRange(0, .2));
      for (int i = 0; i < 12; i++) {
        world.tick(.05);
      }
      final zoom = StreetCamera(size, world);
      expect(zoom.focal / zoom.depth(q), greaterThan(start.focal / start.depth(q)));
      expect(zoom.point(q, 1.6).dx, inExclusiveRange(90, 300));
      expect(zoom.point(q, 1.6).dy, inExclusiveRange(240, 430));
      expect(zoom.point(p, 1.5).dx, inExclusiveRange(5, 385));
      expect((zoom.point(q, 1.6).dx - zoom.point(p, 1.5).dx).abs(), greaterThan(100));
      expect(npc.pos, q);
      expect(angleDelta(world.poseYaw(world.player), world.poseYaw(npc)).abs(), closeTo(math.pi, .001));
      world.converse(null);
      world.tick(.1);
      expect(world.focusAmount, inExclusiveRange(.6, 1));
      for (int i = 0; i < 10; i++) {
        world.tick(.05);
      }
      final end = StreetCamera(size, world);
      expect(end.focal, start.focal);
      expect(end.heading, start.heading);
      expect(end.target, p);
      expect(world.focus, isNull);
      world.dispose();
    }
  });

  test('every resident offers one-word practice, then short choices with playable Russian prompts', () {
    final public = jsonDecode(File('../api/moscow-pilot/city.json').readAsStringSync())['audio'] as Map;
    for (final level in [1, 2]) {
      void check(Phrase p) {
        expect(p.ru.trim().split(RegExp(r'\s+')).length, lessThanOrEqualTo(level), reason: p.ru);
        expect(p.fr, isNotEmpty);
        expect(p.latin, isNotEmpty, reason: p.ru);
        if (p.word != null) {
          expect(File(wordClip('russian', p.word!)).existsSync(), isTrue, reason: p.ru);
        } else if (p.clip != null) {
          expect(File('assets/sounds/beginner/${p.clip}.mp3').existsSync(), isTrue);
        } else if (p.id == null) {
          expect(public.containsKey(p.ru), isTrue, reason: p.ru);
        }
      }

      for (final who in Neighbor.values) {
        final d = StreetDialogue(who, russian, level: level);
        for (var step = 0; step < 4; step++) {
          check(d.prompt);
          if (d.exchange.finished) break;
          final replies = d.exchange.replies;
          expect(replies.length, level, reason: '$who level $level ${d.stage}');
          for (final r in replies) {
            check(r.phrase);
          }
          final cue = d.prompt.ru;
          expect(d.respond('нет нет', level: level), isFalse);
          expect(d.prompt.ru, cue);
          expect(
            d.respond(replies.last.phrase.latin, level: level, choice: replies.length - 1),
            isTrue,
            reason: '$who $step',
          );
        }
        expect(d.exchange.finished, isTrue);
      }
    }
  });

  test('every mission can be spoken one word at a time without skipping or losing a step', () {
    for (final a in adventures) {
      final d = StreetDialogue(a.who, russian, practice: cityPhrase(a.ru, a.fr), level: 1);
      // A preposition without a vowel (« в », « с », « к ») stays with the
      // word it leads: nobody says it alone.
      final words = missionWords(a.ru);
      expect(words.join(' '), a.ru.split(' ').where((s) => spokenWords(s).isNotEmpty).join(' '));
      for (final s in words) {
        expect(spokenWords(s), matches(RegExp('[аеёиоуыэюя]')), reason: a.ru);
        expect(d.exchange.finished, isFalse);
        expect(d.exchange.replies.single.phrase.ru, s);
        expect(d.respond('wrong answer', level: 1), isFalse);
        expect(d.exchange.replies.single.phrase.ru, s);
        expect(d.respond(s, level: 1), isTrue, reason: a.ru);
      }
      expect(d.exchange.finished, isTrue);
    }
  });

  test('all district residents have complete, reachable French and Russian branches', () {
    for (final who in Neighbor.values) {
      final dialogue = StreetDialogue(who, russian);
      void visit(String stage, bool tea) {
        dialogue.stage = stage;
        dialogue.tea = tea;
        final exchange = dialogue.exchange;
        expect(exchange.line.fr, isNotEmpty);
        expect(exchange.line.ru, isNotEmpty);
        if (exchange.finished) {
          expect(stage, 'end');
          return;
        }
        for (final (i, reply) in exchange.replies.indexed) {
          dialogue.stage = stage;
          dialogue.tea = tea;
          expect(reply.phrase.fr, isNotEmpty);
          expect(dialogue.respond(reply.phrase.ru, level: 2, choice: i), isTrue);
          visit(dialogue.stage, dialogue.tea);
        }
      }

      visit('start', false);
    }
  });

  test('a negative is not an order and tea stays tea', () {
    final d = StreetDialogue(Neighbor.dima, russian);
    expect(d.respond('Я не хочу чай', level: 4), isFalse);
    expect(d.prompt, StreetDialogue.repeatMale);
    expect(d.respond('Чай, пожалуйста!', level: 4), isTrue);
    expect(d.respond('большой', level: 3), isTrue);
    expect(d.prompt, StreetDialogue.teaServed);
  });

  testWidgets('one thumb can walk, run and return to walking on a small phone', (t) async {
    await enter(t);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage)).world!;
    const origin = Offset(110, 430);
    final finger = await t.startGesture(origin);
    await finger.moveTo(origin - const Offset(0, 55));
    await t.pump();
    for (final (travel, pace) in [(55.0, 3.05), (160.0, 4.88), (120.0, 3.965), (80.0, 3.05)]) {
      final start = world.player.pos;
      await finger.moveTo(origin - Offset(0, travel));
      await t.pump(const Duration(milliseconds: 100));
      expect((world.player.pos - start).dy, closeTo(pace * .1, .0001));
    }
    await finger.up();
    final stop = world.player.pos;
    await frames(t);
    expect(world.player.pos, stop);
    expect(world.engaged, isFalse);
  });

  testWidgets('one continuous touch can circle, reverse and return to neutral, even when the talk button moves away', (t) async {
    final container = await enter(t);
    container.read(appStateProvider.notifier).setReduceMotion(false);
    await t.pump();
    final world = t.widget<StreetStage>(find.byType(StreetStage)).world!;
    final origin = t.getCenter(find.text('Parler à Olga'));
    final finger = await t.startGesture(origin);
    await finger.moveTo(origin + const Offset(65, 0));
    for (int i = 0; i < 35; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(world.yaw, greaterThan(2 * math.pi));
    expect(world.engaged, isFalse);

    await finger.moveTo(origin);
    await t.pump(const Duration(milliseconds: 100));
    final angle = world.yaw, pos = world.player.pos;
    await finger.moveTo(origin + const Offset(0, 50));
    await frames(t);
    expect(world.yaw, angle);
    expect(world.player.pos.dy, lessThan(pos.dy - 1));
    expect(StreetCamera(const Size(390, 844), world).distance, greaterThan(5));
    await finger.cancel();
    final end = world.player.pos;
    await frames(t);
    expect(world.player.pos, end);
    expect(world.walking, isFalse);
    expect(find.byType(SpeechBubble), findsNothing);
  });

  testWidgets('a tap on Dima selects him, and dragging from the nearby button walks without talking', (t) async {
    await enter(t);
    final button = find.bySemanticsLabel('Parler à Olga');
    expect(button, findsOneWidget);
    final bounds = t.getSemantics(button).rect;
    expect(bounds.width, lessThan(300));
    expect(bounds.height, lessThan(80));
    await t.tapAt(const Offset(70, 464));
    await frames(t);
    expect(find.text('Dima'), findsOneWidget);
    await press(t, 'Repartir');

    final drag = await t.startGesture(t.getCenter(find.text('Parler à Olga')));
    await drag.moveBy(const Offset(-29, -48));
    for (int i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    await drag.up();
    await frames(t);
    expect(find.byType(SpeechBubble), findsNothing);
    expect(find.text('Parler à Dima'), findsOneWidget);
  });

  testWidgets('90 Hz motion keeps fractional time and stops drawing a still reduced-motion scene', (t) async {
    await enter(t);
    final world = t.widget<StreetStage>(find.byType(StreetStage).first).world!;
    var ticks = 0;
    world.addListener(() => ticks++);
    final drag = await t.startGesture(const Offset(115, 600));
    await drag.moveBy(const Offset(10, -30));
    await t.pump();
    ticks = 0;
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(microseconds: 11111));
    }
    expect(ticks, inInclusiveRange(59, 61));
    await drag.up();
    await frames(t);
    ticks = 0;
    await frames(t);
    expect(ticks, 0);
  });

  testWidgets('the live street survives a turn, replay and slower playback stay inside the bubble', (t) async {
    final player = FakeClipPlayer(instant: true);
    await enter(t, player: player);
    final street = find.byKey(const ValueKey('moscow-street'));
    final object = t.element(street);
    await press(t, 'Parler à Olga');
    expect(t.element(street), same(object));
    final bubble = find.byType(SpeechBubble);
    expect(bubble, findsOneWidget);
    expect(find.descendant(of: bubble, matching: find.byTooltip('Réécouter')), findsOneWidget);
    expect(find.descendant(of: bubble, matching: find.byTooltip('Ralentir')), findsOneWidget);
    expect(find.text('Liberté de parole'), findsNothing);
    await t.tap(find.byTooltip('Réécouter'));
    await frames(t);
    await press(t, 'Lent');
    expect(player.rates.skip(player.rates.length - 2), [1.0, .72]);
    expect(player.played.last, player.played[player.played.length - 2]);
    await press(t, 'Repartir');
    expect(t.element(street), same(object));
    expect(bubble, findsNothing);
  });

  testWidgets('street-only exit, both ways back to the same street, settings, then games', (t) async {
    final app = await enter(t);
    expect(find.byTooltip('Quitter'), findsOneWidget);
    expect(app.read(wideGameProvider).value, isTrue);
    await press(t, 'Parler à Olga');
    expect(find.byTooltip('Quitter'), findsNothing);
    expect(find.byTooltip('Repartir'), findsOneWidget);
    await t.tap(find.byTooltip('Réglages'));
    await frames(t);
    await press(t, 'Modifier mon avatar');
    expect(find.text('Mon avatar'), findsOneWidget);
    await press(t, 'Accessoires');
    await press(t, 'Lunettes');
    await press(t, 'Enregistrer');
    expect(CitySettings.load(app.read(learnerStoreProvider)).look.glasses, isTrue);
    await t.tap(find.byTooltip('Fermer les réglages'));
    await frames(t);
    expect(find.byTooltip('Quitter'), findsNothing);
    await press(t, 'Repartir');
    expect(find.byTooltip('Quitter'), findsOneWidget);
    await press(t, 'Parler à Olga');
    await t.binding.handlePopRoute();
    await frames(t);
    expect(find.byTooltip('Repartir'), findsNothing);
    await press(t, 'Quitter');
    expect(app.read(appRouterProvider).state.matchedLocation, '/play');
    expect(app.read(wideGameProvider).value, isFalse);
    expect(find.text('Balade à Moscou'), findsOneWidget);
  });

  testWidgets('only available for French speakers studying Russian', (t) async {
    final app = await enter(t, from: 'en');
    expect(find.text('Balade à Moscou'), findsNothing);
    app.read(appRouterProvider).go('/play/moscow');
    await frames(t);
    expect(find.byTooltip('Quitter'), findsNothing);
    expect(app.read(appRouterProvider).state.matchedLocation, '/play');
  });

  testWidgets('all five levels, local repair, translations and small phone', (t) async {
    final app = await enter(t);
    await press(t, 'Parler à Olga');
    await send(t, 'Je ne sais pas');
    expect(find.textContaining('Encore une fois'), findsOneWidget);
    expect(find.text(StreetDialogue.repeat.ru), findsNothing);
    expect(find.text('Salut !'), findsOneWidget);
    expect(find.text('Indice'), findsNothing);
    await send(t, 'Privet!');
    expect(find.textContaining('2/2'), findsOneWidget);
    await freedom(t, 2);
    expect(find.textContaining('Choisissez'), findsOneWidget);
    expect(find.text(StreetDialogue.pet.ru), findsNothing);
    await freedom(t, 3);
    await send(t, 'Je ne sais pas');
    expect(find.text(StreetDialogue.repeat.ru), findsOneWidget);
    await press(t, 'Traduire');
    expect(find.text(StreetDialogue.repeat.fr), findsOneWidget);
    await press(t, StreetDialogue.pet.ru);
    await send(t, StreetDialogue.pet.ru);
    expect(find.text(StreetDialogue.dog.ru), findsOneWidget);
    expect(CitySettings.load(app.read(learnerStoreProvider)).level, 3);
    await freedom(t, 4);
    expect(CitySettings.load(app.read(learnerStoreProvider)).level, 4);
    await press(t, 'Indice');
    await freedom(t, 5);
    expect(find.textContaining('Dialogue local'), findsOneWidget);
    expect(CitySettings.load(app.read(learnerStoreProvider)).level, 5);
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    await send(t, 'До свидания!');
    expect(find.text('Recommencer'), findsOneWidget);
    expect(find.byTooltip('Quitter'), findsNothing);
  });

  testWidgets('a delayed private reply autoplays, recovers a dropped audio route and never outlives its conversation', (t) async {
    final player = _RouteSwitch();
    final clips = <Completer<http.Response>>[];
    final guest = GuestPractice(
      Uri.https('pilot.test'),
      MockClient((r) async {
        if (r.url.path == '/chat') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'ru': 'Пример ${clips.length}.',
                'fr': 'Exemple',
                'speech': {'role': 'olga'},
              }),
            ),
            200,
          );
        }
        expect(r.url.path, '/turn-audio');
        final c = Completer<http.Response>();
        clips.add(c);
        return c.future;
      }),
    );
    await enter(t, player: player, guest: guest);
    await freedom(t, 5);
    await press(t, 'Parler à Olga');
    await send(t, 'Привет');
    expect(t.widget<SpeechBubble>(find.byType(SpeechBubble)).pending, isTrue);
    expect(player.attempts, isEmpty);
    clips.single.complete(_sound());
    await frames(t);
    expect(player.attempts, hasLength(2));
    expect(player.attempts.first, player.attempts.last);
    expect(player.played.last, startsWith('data:audio/wav'));
    expect(t.widget<SpeechBubble>(find.byType(SpeechBubble)).pending, isFalse);
    await press(t, 'Lent');
    expect(player.rates.last, .72);
    expect(clips.length, 1);
    await send(t, 'Ещё');
    expect(clips.length, 2);
    await press(t, 'Repartir');
    final before = player.played.length;
    clips.last.complete(_sound());
    await frames(t);
    expect(player.played, hasLength(before));
    expect(find.byType(SpeechBubble), findsNothing);
  });

  testWidgets('automatic voice is independent of ambient sound and can be muted without losing replay', (t) async {
    final player = FakeClipPlayer(instant: true);
    final app = await enter(t, player: player);
    await settings(t);
    await press(t, 'Sons du quartier');
    await closeSettings(t);
    expect(CitySettings.load(app.read(learnerStoreProvider)).sound, isFalse);
    await press(t, 'Parler à Olga');
    expect(player.played, hasLength(1));
    await settings(t);
    await press(t, 'Voix automatiques des personnages');
    await closeSettings(t);
    expect(CitySettings.load(app.read(learnerStoreProvider)).autoVoice, isFalse);
    await send(t, 'привет');
    expect(player.played, hasLength(1));
    await press(t, 'Lent');
    expect(player.played, hasLength(2));
    await settings(t);
    await press(t, 'Voix automatiques des personnages');
    await closeSettings(t);
    expect(player.played, hasLength(3));
  });

  testWidgets('guest checks a WAV and practices freely without a LangQuest account', (t) async {
    final requests = <http.Request>[];
    final guest = GuestPractice(
      Uri.parse('https://pilot.test'),
      MockClient((request) async {
        requests.add(request);
        final response = request.url.path == '/voice'
            ? {'text': 'Здравствуйте!'}
            : {'ru': 'Его зовут Рыжик.', 'fr': 'Il s’appelle Ryjik.', 'hint': 'Сколько ему лет ?', 'hintFr': 'Quel âge a-t-il ?'};
        return http.Response.bytes(utf8.encode(jsonEncode(response)), 200);
      }),
    );
    var created = 0;
    final app = await enter(
      t,
      guest: guest,
      check: FakeChecker([]),
      factory: () {
        created++;
        return FakeRecorder(take: FakeTake());
      },
    );
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    await press(t, 'Parler à Olga');
    final disclosure = find.textContaining('Cloudflare');
    expect(disclosure, findsNothing);
    await press(t, 'Activer le micro');
    expect(disclosure, findsOneWidget);
    expect(created, 0);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Écrire')));
    await frames(t);
    expect(find.byKey(const ValueKey('moscow-reply')), findsOneWidget);
    expect(requests, isEmpty);
    await press(t, 'Parler');
    await press(t, 'Activer le micro');
    expect(disclosure, findsOneWidget);
    await press(t, 'J’accepte');
    expect(created, 0);
    expect(requests, isEmpty);
    expect(app.read(learnerStoreProvider).prefs.getBool('langquest.moscow.microphone.v1.cloudflare'), isTrue);
    expect(disclosure, findsNothing);
    await press(t, 'Repartir');
    await press(t, 'Quitter');
    await press(t, 'Balade à Moscou');
    await press(t, 'Parler à Olga');
    expect(disclosure, findsNothing);
    expect(find.text('Activer le micro'), findsNothing);
    final hold = await t.startGesture(t.getCenter(find.text('Maintenez pour parler')));
    await frames(t);
    await hold.up();
    await frames(t);
    expect(requests.single.url.path, '/voice');
    expect(jsonDecode(requests.single.body)['audio'], startsWith('UklGR'));
    await freedom(t, 5);
    expect(find.textContaining('Dialogue local'), findsNothing);
    await press(t, 'Écrire');
    await send(t, 'Как зовут вашу собаку?');
    expect(find.text('Его зовут Рыжик.'), findsOneWidget);
    expect(requests.last.url.path, '/chat');
    expect(requests.last.headers.containsKey('authorization'), isFalse);
    final body = jsonDecode(utf8.decode(requests.last.bodyBytes)) as Map;
    expect(body.keys, unorderedEquals(['words', 'person', 'history']));
    expect(body['person'], 'olga');
    expect(body['history'].single['actor'], 'npc');
    await press(t, 'Traduire');
    expect(find.text('Il s’appelle Ryjik.'), findsOneWidget);
    await press(t, 'Indice');
    expect(find.text('Сколько ему лет ?'), findsOneWidget);
    await send(t, 'Сколько ему лет?');
    final followUp = jsonDecode(utf8.decode(requests.last.bodyBytes)) as Map;
    expect(followUp['history'].last['text'], 'Его зовут Рыжик.');
    // Once the learner has chosen a level and said lines, Olga is told both: ids only, her own lesson's lines first.
    String line(String mission, int n) =>
        testBundle.course('russian', 'fr')!.missions.firstWhere((m) => m.key == mission).expressions.where((e) => e.byLearner).elementAt(n).id;
    app.read(appStateProvider.notifier).setJourney(
      const Journey(level: StartingLevel.conversational, goal: Goal.everyday)
          .observe(line('russian_greet_and_introduce', 0), withoutHelp: true)
          .observe(line('russian_cafe_order_drink', 0), withoutHelp: true)
          .observe(line('russian_greet_and_introduce', 1), withoutHelp: false),
    );
    await send(t, 'Спасибо!');
    final briefed = jsonDecode(utf8.decode(requests.last.bodyBytes)) as Map;
    expect(briefed.keys, unorderedEquals(['words', 'person', 'history', 'level', 'known', 'shaky']));
    expect(briefed['level'], 'intermediate');
    expect(briefed['known'], [expressionServerId(line('russian_greet_and_introduce', 0)), expressionServerId(line('russian_cafe_order_drink', 0))]);
    expect(briefed['shaky'], [expressionServerId(line('russian_greet_and_introduce', 1))]);
    await press(t, 'Repartir');
    expect(find.byTooltip('Quitter'), findsOneWidget);
  });

  testWidgets('free mode starts on first response with the current cue', (t) async {
    final live = FakeConversationServer(turns: const [ScriptedTurn(reply: 'Я часто здесь гуляю.')]);
    await enter(t, live: live);
    await press(t, 'Parler à Olga');
    await send(t, 'Здравствуйте!');
    await freedom(t, 5);
    expect(live.turnBodies(), isEmpty);
    await send(t, 'Вы часто здесь гуляете?');
    expect(find.text('Я часто здесь гуляю.'), findsOneWidget);
    expect(live.bodies.entries.firstWhere((e) => e.key.endsWith('/session')).value.single['scope'], {
      'kind': 'moscow',
      'person': 'olga',
      'cue': 'meet',
      'tea': false,
    });
    await press(t, 'Repartir');
    expect(live.requests.any((r) => r.endsWith('/end')), isTrue);
  });

  testWidgets('a live reply is read before it is heard: its voice is said when it arrives', (t) async {
    final live = FakeConversationServer(turns: const [ScriptedTurn(reply: 'Я часто здесь гуляю.')], streams: true)..holdVoice = Completer<void>();
    final clips = FakeClipPlayer(instant: true);
    await enter(t, live: live, liveVoice: true, player: clips);
    await press(t, 'Parler à Olga');
    await send(t, 'Здравствуйте!');
    await freedom(t, 5);
    await send(t, 'Вы часто здесь гуляете?');
    // The reply is on screen while its voice is still being made.
    expect(find.text('Я часто здесь гуляю.'), findsOneWidget);
    expect(live.turnBodies().single['stream'], isTrue);
    bool spoken(String url) => url.startsWith('data:audio/mpeg;base64,');
    expect(clips.played.where(spoken), isEmpty);
    live.holdVoice!.complete();
    await frames(t);
    expect(clips.played.where(spoken), hasLength(1), reason: 'said once, when it arrived');
    expect(find.textContaining('indisponible'), findsNothing);
    expect(t.takeException(), isNull);
    await press(t, 'Repartir');
  });

  testWidgets('a live reply whose voice could not be made stays a written one, without an error', (t) async {
    final live = FakeConversationServer(turns: const [ScriptedTurn(reply: 'Я часто здесь гуляю.')], streams: true)..voiceFails = true;
    final clips = FakeClipPlayer(instant: true);
    await enter(t, live: live, liveVoice: true, player: clips);
    await press(t, 'Parler à Olga');
    await send(t, 'Здравствуйте!');
    await freedom(t, 5);
    await send(t, 'Вы часто здесь гуляете?');
    expect(find.text('Я часто здесь гуляю.'), findsOneWidget);
    expect(clips.played.where((url) => url.startsWith('data:audio/mpeg;base64,')), isEmpty);
    expect(find.textContaining('indisponible'), findsNothing);
    expect(t.takeException(), isNull);
    await press(t, 'Repartir');
  });

  testWidgets('a tap cancels, an unclear take retries and a checked word advances', (t) async {
    final check = FakeChecker([
      const SpeechVerdict(SpeechVerdictKind.notUnderstood, heard: 'сок'),
      const SpeechVerdict(SpeechVerdictKind.understood, heard: 'Здравствуйте!'),
    ]);
    await enter(
      t,
      check: check,
      factory: () => FakeRecorder(take: FakeTake()),
    );
    await press(t, 'Parler à Olga');
    await press(t, 'Activer le micro');
    expect(find.textContaining('service de reconnaissance'), findsOneWidget);
    await press(t, 'J’accepte');
    const hold = 'Maintenez pour parler';
    await press(t, hold);
    expect(check.checked, isEmpty);
    for (int i = 0; i < 2; i++) {
      final gesture = await t.startGesture(t.getCenter(find.text(hold)));
      await frames(t);
      await gesture.up();
      await frames(t);
      expect(check.checked.length, i + 1);
      expect(find.textContaining('Encore une fois'), i == 0 ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('walking to the café and validating a local recording by ear', (t) async {
    final take = FakeTake();
    final clips = FakeClipPlayer(instant: true);
    await enter(
      t,
      factory: () => FakeRecorder(take: take),
      player: clips,
    );
    final drag = await t.startGesture(const Offset(120, 600));
    await drag.moveBy(const Offset(-29, -48));
    for (int i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 40));
    }
    await drag.up();
    await frames(t);
    await press(t, 'Parler à Dima');
    await t.tap(find.byTooltip('Écouter le modèle'));
    await frames(t);
    expect(clips.played.last, bundledClipUrl(wordClip('russian', 'Чай')));
    await press(t, 'Activer le micro');
    expect(find.textContaining('Aucun enregistrement'), findsOneWidget);
    await press(t, 'J’accepte');
    final gesture = await t.startGesture(t.getCenter(find.text('Maintenez pour parler')));
    await frames(t);
    await gesture.up();
    await frames(t);
    expect(find.text('Вам маленький или большой?'), findsNothing);
    await press(t, 'Ma voix');
    expect(take.plays, 1);
    await press(t, 'Valider moi-même');
    expect(take.disposed, isTrue);
    expect(find.text('Спасибо!'), findsOneWidget);
    expect(find.textContaining('Dites merci'), findsOneWidget);
  });

  testWidgets('at 320 px the learner can change levels by dragging and leave with the keyboard up', (t) async {
    await enter(t, factory: () => FakeRecorder());
    t.view.physicalSize = const Size(640, 1136);
    await frames(t);
    await press(t, 'Parler à Olga');
    await settings(t);
    await t.ensureVisible(find.text('1'));
    await t.dragFrom(t.getCenter(find.text('1')), t.getCenter(find.text('5')) - t.getCenter(find.text('1')));
    await frames(t);
    expect(find.text('Libre'), findsOneWidget);
    await closeSettings(t);
    await press(t, 'Écrire');
    t.view.viewInsets = const FakeViewPadding(bottom: 510);
    await frames(t);
    expect(find.byTooltip('Quitter'), findsNothing);
    await press(t, 'Repartir');
    t.view.resetViewInsets();
    await frames(t);
    expect(find.byTooltip('Quitter'), findsOneWidget);
  });
}
