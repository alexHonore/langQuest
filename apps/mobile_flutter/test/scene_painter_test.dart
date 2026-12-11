import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/features/scenes/animated_scene.dart';
import 'package:langquest_mobile/features/scenes/scene_models.dart';
import 'package:langquest_mobile/features/scenes/scene_painter.dart';

Future<String> fingerprint(SceneId id, SceneVariant variant, double progress) async {
  final recorder = ui.PictureRecorder();
  ScenePainter(sceneId: id, variant: variant, animationProgress: progress).paint(Canvas(recorder), const Size(160, 90));
  final image = await recorder.endRecording().toImage(160, 90);
  final bytes = await image.toByteData();
  image.dispose();
  return base64Encode(bytes!.buffer.asUint8List());
}

void main() {
  test('every scene paints, day and evening, all through its loop', () {
    for (final id in SceneId.values) {
      for (final variant in SceneVariant.values) {
        for (final progress in [0.0, 0.25, 0.5, 0.75, 0.999]) {
          final recorder = ui.PictureRecorder();
          ScenePainter(sceneId: id, variant: variant, animationProgress: progress).paint(Canvas(recorder), const Size(320, 180));
          recorder.endRecording().dispose();
        }
      }
    }
  });

  test('a scene paints at any size: a thumbnail, a wide strip, a sliver a layout has squeezed', () {
    final watch = Stopwatch()..start();
    for (final id in SceneId.values) {
      for (final size in const [Size(78, 60), Size(360, 84), Size(328, 520), Size(2000, 3), Size(360, 0.4), Size(0.4, 300), Size.zero]) {
        final recorder = ui.PictureRecorder();
        ScenePainter(sceneId: id, variant: SceneVariant.day, animationProgress: 0.3).paint(Canvas(recorder), size);
        recorder.endRecording().dispose();
      }
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)), reason: 'no scene grows without bound as its picture flattens');
  });

  testWidgets('a touch moves what stands near it, and the scene leans under a drag', (t) async {
    Future<String> shot({double poke = 1, Offset? at, Offset lean = Offset.zero}) async {
      final recorder = ui.PictureRecorder();
      ScenePainter(
        sceneId: SceneId.cafe,
        variant: SceneVariant.day,
        animationProgress: 0.3,
        poke: poke,
        pokeAt: at,
        parallaxOffset: lean,
      ).paint(Canvas(recorder), const Size(320, 160));
      final image = await recorder.endRecording().toImage(320, 160);
      final bytes = await image.toByteData();
      image.dispose();
      return base64Encode(bytes!.buffer.asUint8List());
    }

    await t.runAsync(() async {
      final still = await shot();
      expect(await shot(poke: 0.2, at: const Offset(60, 130)), isNot(still), reason: 'the counter hops under a finger');
      expect(await shot(poke: 1, at: const Offset(60, 130)), still, reason: 'and has settled again a moment later');
      expect(await shot(lean: const Offset(1, 0)), isNot(still));
    });
  });

  testWidgets('the scene in a page: a tap pokes it, a drag leans it; under reduced motion it is a still picture', (t) async {
    ScenePainter painter() => t.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is ScenePainter)).painter! as ScenePainter;
    Widget page({bool still = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: const Scaffold(body: AnimatedSceneWidget(sceneId: SceneId.cafe, height: 180, showTimeToggle: false)),
      ),
    );

    await t.pumpWidget(page());
    await t.pump(const Duration(milliseconds: 200));
    final middle = t.getCenter(find.byType(AnimatedSceneWidget));
    expect([painter().poke, painter().pokeAt], [1, null]);

    await t.tapAt(middle);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(painter().pokeAt, isNotNull);
    expect(painter().poke, inExclusiveRange(0, 1));
    await t.pump(const Duration(seconds: 1));
    expect(painter().poke, 1, reason: 'settled');

    final finger = await t.startGesture(middle);
    await finger.moveBy(const Offset(70, 0));
    await t.pump();
    expect(painter().parallaxOffset.dx, greaterThan(0.2));
    await finger.up();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(painter().parallaxOffset, Offset.zero, reason: 'it comes back when the finger leaves');
    await t.pumpWidget(const SizedBox());

    await t.pumpWidget(page(still: true));
    await t.pumpAndSettle(); // would time out if the scene's loop ran
    await t.tapAt(middle);
    await t.pump();
    expect(painter().pokeAt, isNull);
    expect(t.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('every place looks like itself (no shared stand-in room), and moves', (t) async {
    await t.runAsync(() async {
      for (final variant in SceneVariant.values) {
        final seen = <String, SceneId>{};
        for (final id in SceneId.values) {
          final still = await fingerprint(id, variant, 0.1);
          expect(seen[still], isNull, reason: '${id.name} (${variant.name}) paints the same picture as ${seen[still]?.name}');
          seen[still] = id;
          expect(await fingerprint(id, variant, 0.6), isNot(still), reason: '${id.name} (${variant.name}) does not move');
        }
      }
    });
  });
}
