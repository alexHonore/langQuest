@TestOn('vm')
library;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:langquest_mobile/core/theme/typography.dart';

import 'support.dart';

void main() {
  testWidgets('the same Adventure welcome frames render on Android and iOS as Melo moves', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(() async {
      await LangQuestTypography.preload();
      await (FontLoader('packages/lucide_icons_flutter/Lucide')..addFont(rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'))).load();
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final previous = debugDefaultTargetPlatformOverride;

    Future<List<Digest>> frames(TargetPlatform platform) async {
      debugDefaultTargetPlatformOverride = platform;
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: key, child: await testApp(adventure: true)));
      final result = <Digest>[];
      // Both times precede the mascot's randomized gaze and blink.
      for (final elapsed in [350, 550]) {
        await tester.pump(Duration(milliseconds: elapsed));
        expect(find.text('Choisir un cours'), findsOneWidget);
        final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
        final pixels = await tester.runAsync<ByteData>(() async {
          final image = await boundary.toImage();
          try {
            return (await image.toByteData())!;
          } finally {
            image.dispose();
          }
        });
        result.add(sha256.convert(Uint8List.sublistView(pixels!)));
      }
      await tester.pumpWidget(const SizedBox.shrink());
      return result;
    }

    try {
      final android = await frames(TargetPlatform.android);
      final ios = await frames(TargetPlatform.iOS);
      expect(android.first, isNot(android.last), reason: 'The mascot should animate.');
      expect(ios, android);
    } finally {
      debugDefaultTargetPlatformOverride = previous;
    }
  });
}
