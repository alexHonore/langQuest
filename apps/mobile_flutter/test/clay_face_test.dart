import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/features/characters/clay_face.dart';
import 'package:langquest_mobile/features/characters/clay_look.dart';
import 'package:langquest_mobile/features/characters/clay_painter.dart';
import 'package:langquest_mobile/features/learn/learn_widgets.dart';
import 'package:langquest_mobile/l10n/l10n.dart';

import 'support.dart';

/// The lesson characters of every bundled course, by track.
Map<String, List<StoryCharacter>> bundledCast() => {
  for (final file in Directory('assets/content/chapters').listSync().whereType<File>().where((f) => f.path.endsWith('.json')))
    file.uri.pathSegments.last.replaceAll('.json', ''): [
      for (final chapter in (jsonDecode(file.readAsStringSync()) as Map<String, Object?>)['chapters']! as List)
        for (final c in (chapter as Map<String, Object?>)['characters']! as List) StoryCharacter.fromJson((c as Map).cast<String, Object?>()),
    ],
};

String describe(ClayLook look) => [
  look.skin,
  look.head.name,
  look.hair.name,
  look.hairColor.toARGB32().toRadixString(16),
  look.clothing.name,
  look.cloth.toARGB32().toRadixString(16),
  look.accent.toARGB32().toRadixString(16),
  look.backdrop.toARGB32().toRadixString(16),
  look.eye.toARGB32().toRadixString(16),
  look.age.name,
  look.presentation.name,
  look.facialHair.name,
  look.glasses.name,
  look.earrings.name,
  (look.extras.map((e) => e.name).toList()..sort()).join('+'),
  look.freckles,
].join(' ');

Future<String> picture(ClayLook look, ClayPose pose, {bool flat = false, bool dark = false}) async {
  final recorder = ui.PictureRecorder();
  ClayPainter(
    rig: ClayRig.of(look, flat: flat, dark: dark),
    pose: pose,
  ).paint(Canvas(recorder), const Size(96, 96));
  final image = await recorder.endRecording().toImage(96, 96);
  final bytes = await image.toByteData();
  image.dispose();
  return base64Encode(bytes!.buffer.asUint8List());
}

const lucia = (trackId: 'spanish-spain', key: 'es_lucia_acquaintance', role: 'friendly local acquaintance', voice: 'female');

void main() {
  final cast = bundledCast();

  test('every lesson character has a face, and it is always the same face', () {
    expect(cast.length, greaterThanOrEqualTo(30));
    var people = 0;
    for (final MapEntry(key: track, value: characters) in cast.entries) {
      for (final c in characters) {
        people++;
        final look = lookFor(trackId: track, key: c.key, role: c.role, voice: c.voice, ageBand: c.ageBand);
        expect(describe(lookFor(trackId: track, key: c.key, role: c.role, voice: c.voice, ageBand: c.ageBand)), describe(look));
        expect(look.presentation, c.voice == 'male' ? Presentation.masculine : Presentation.feminine, reason: '${c.key} reads as their voice does');
        expect(
          identical(lookOf(c, trackId: track), lookOf(c, trackId: track)),
          isTrue,
          reason: 'derived once per person',
        );
        // Drawn in both levels of detail and both themes, in a wide-open pose that uses every part.
        for (final flat in [false, true]) {
          final recorder = ui.PictureRecorder();
          ClayPainter(
            rig: ClayRig.of(look, flat: flat, dark: flat),
            pose: ClayPose.grin.copyWith(eyeOpen: 0.6, happy: 0),
          ).paint(Canvas(recorder), const Size(64, 64));
          recorder.endRecording().dispose();
        }
      }
    }
    expect(people, greaterThan(700));
  });

  test('a face does not depend on the device: the same key gives the same draw everywhere', () {
    // Pinned: a change here means every learner would meet a different Lucía tomorrow.
    final look = lookFor(trackId: lucia.trackId, key: lucia.key, role: lucia.role, voice: lucia.voice);
    expect(describe(look), '4 square wavyMedium ffd6d9dc crew fff7f7f5 ff2f4a6d ffefe5f6 ff3b2416 elder feminine none none studs  false');
  });

  test('the cast of each course reads as the people of the place: both presentations, more than one skin tone, all ages', () {
    for (final MapEntry(key: track, value: characters) in cast.entries) {
      final looks = [for (final c in characters) lookFor(trackId: track, key: c.key, role: c.role, voice: c.voice, ageBand: c.ageBand)];
      expect({for (final l in looks) l.presentation}, hasLength(2), reason: track);
      expect({for (final l in looks) l.skinFamily}.length, greaterThanOrEqualTo(2), reason: '$track: at least two skin-tone families');
      expect({for (final l in looks) l.skin}.length, greaterThanOrEqualTo(3), reason: '$track: never one tone for a whole place');
      expect(looks.where((l) => l.age == AgeBand.elder), isNotEmpty, reason: '$track: someone is old');
      for (var i = 0; i < characters.length; i++) {
        final look = looks[i];
        if (characters[i].role.contains('child')) expect(look.age, AgeBand.child, reason: characters[i].key);
        if (look.age == AgeBand.child) expect(look.facialHair, FacialHair.none);
        if (look.presentation == Presentation.feminine) expect(look.facialHair, FacialHair.none);
        if (look.age == AgeBand.elder && look.hair != HairStyle.headscarf) {
          expect(HairColors.isLight(look.hairColor) || look.hairColor == HairColors.black, isTrue, reason: '${characters[i].key}: grey, silver or still black');
        }
        expect(look.accent, isNot(look.cloth), reason: '${characters[i].key}: the second colour reads against the first');
      }
    }
  });

  test('people of one course do not all look alike', () {
    for (final MapEntry(key: track, value: characters) in cast.entries) {
      final faces = {
        for (final c in characters) describe(lookFor(trackId: track, key: c.key, role: c.role, voice: c.voice)).split(' ').sublist(0, 5).join(' '),
      };
      expect(faces.length, greaterThan(characters.length * 0.8), reason: '$track: skin, head, hair and clothing together tell people apart');
    }
  });

  testWidgets('a face shows what it is doing: a blink, a wink, a word, a wave', (t) async {
    final look = lookFor(trackId: lucia.trackId, key: lucia.key, role: lucia.role, voice: lucia.voice);
    await t.runAsync(() async {
      for (final flat in [false, true]) {
        final rest = await picture(look, ClayPose.neutral, flat: flat);
        final seen = {rest};
        for (final (name, pose) in [
          ('eyes shut', const ClayPose(eyeOpen: 0)),
          ('half a blink', const ClayPose(eyeOpen: 0.5)),
          ('a wink', ClayPose.winking),
          ('a word', const ClayPose(open: 0.6)),
          ('a grin and a wave', ClayPose.grin),
          ('surprise', ClayPose.surprised),
          ('a look aside', const ClayPose(gaze: Offset(1.6, 0))),
          ('a raised brow', const ClayPose(browRight: 3)),
          ('a tilt', const ClayPose(tilt: 5)),
        ]) {
          expect(seen.add(await picture(look, pose, flat: flat)), isTrue, reason: '$name looks like another pose (flat: $flat)');
        }
      }
      expect(await picture(look, ClayPose.neutral, dark: true), isNot(await picture(look, ClayPose.neutral)), reason: 'the disc deepens in the dark theme');
    });
  });

  testWidgets('a face answers a touch and speaks; under reduced motion it changes without moving', (t) async {
    final look = lookFor(trackId: lucia.trackId, key: lucia.key, role: lucia.role, voice: lucia.voice);
    ClayPose pose() => (t.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ClayPainter)).painter! as ClayPainter).pose;
    Widget page({bool still = false, bool speaking = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: Center(
            child: ClayFace(look: look, size: 96, speaking: speaking),
          ),
        ),
      ),
    );

    await t.pumpWidget(page());
    await t.pump(const Duration(milliseconds: 300));
    expect([pose().open, pose().wave, pose().squash], [0, 0, 0]);

    // The eyes follow a finger; a press squashes; a tap gets a wave and a grin, then the face settles.
    final face = t.getRect(find.byType(ClayFace));
    final finger = await t.startGesture(face.centerRight - const Offset(4, 0));
    await t.pump();
    await t.pump(const Duration(milliseconds: 140));
    expect(pose().gaze.dx, greaterThan(0.8));
    expect(pose().squash, greaterThan(0.5));
    await finger.up();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(pose().wave, greaterThan(0.8));
    expect(pose().happy, greaterThan(0.8));
    await t.pump(const Duration(milliseconds: 1500));
    expect([pose().wave, pose().happy, pose().squash], [0, 0, 0]);

    // The next tap gets another answer: a wink.
    await t.tap(find.byType(ClayFace));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(pose().wink, greaterThan(0.8));
    expect(pose().wave, 0);
    await t.pump(const Duration(milliseconds: 1500));

    // Speaking: the mouth opens and closes.
    await t.pumpWidget(page(speaking: true));
    final mouths = <double>{};
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 70));
      mouths.add(pose().open);
    }
    expect(mouths.length, greaterThan(6), reason: 'the mouth moves with the words');
    expect(mouths.reduce((a, b) => a > b ? a : b), greaterThan(0.3));
    await t.pumpWidget(page());
    await t.pump(const Duration(milliseconds: 400));
    expect(pose().open, 0);
    await t.pumpWidget(const SizedBox());

    // Reduced motion: nothing runs; a spoken line and a tap change the face.
    await t.pumpWidget(page(still: true));
    await t.pumpAndSettle(); // would time out if the face breathed
    expect(pose(), ClayPose.neutral);
    await t.pumpWidget(page(still: true, speaking: true));
    await t.pump();
    expect(pose().open, greaterThan(0.2));
    expect(t.binding.hasScheduledFrame, isFalse);
    await t.tap(find.byType(ClayFace));
    await t.pump();
    expect(pose(), ClayPose.grin);
    expect(t.binding.hasScheduledFrame, isFalse);
    await t.pump(const Duration(milliseconds: 1300));
    expect(pose().wave, 0);
  });

  testWidgets('a badge shows the character’s face, a plain figure for the learner, an initial when there is no face', (t) async {
    final look = lookFor(trackId: lucia.trackId, key: lucia.key, role: lucia.role, voice: lucia.voice);
    await t.pumpWidget(
      ProviderScope(
        overrides: await testOverrides(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [
                CharacterBadge(name: 'Lucía', speaking: true, look: look),
                CharacterBadge(name: 'You', speaking: false, look: look, learner: true),
                const CharacterBadge(name: 'Kenji', speaking: false),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(ClayFace), findsOneWidget);
    expect(t.widget<ClayFace>(find.byType(ClayFace)).speaking, isTrue);
    expect(find.text('K'), findsOneWidget);
    expect(find.text('L'), findsNothing);
    expect(find.text('Y'), findsNothing);
    // The face is decoration: the badge says who it is, and adds no button of its own.
    expect(find.bySemanticsLabel(RegExp('Lucía')), findsOneWidget);
    expect(find.bySemanticsLabel('Kenji'), findsOneWidget);
  });
}
