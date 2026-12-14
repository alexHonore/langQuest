// Run explicitly on an Android or iOS test device. No account, network,
// microphone request or saved learner data is needed.
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:integration_test/integration_test.dart';
import 'package:langquest_mobile/core/audio/audio_session.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/take_recorder.dart';
import 'package:langquest_mobile/core/content/content_bundle.dart';
import 'package:langquest_mobile/core/layout/startup_splash.dart';
import 'package:langquest_mobile/core/platform/ambience_player.dart';
import 'package:langquest_mobile/core/platform/browser_url.dart';
import 'package:langquest_mobile/core/platform/clip_player.dart';
import 'package:langquest_mobile/core/platform/recorder.dart' show canRecordTakes;
import 'package:langquest_mobile/core/platform/recorder_io.dart' show NativeTake;
import 'package:langquest_mobile/core/platform/sfx_player.dart';
import 'package:langquest_mobile/core/services/learner_store.dart';
import 'package:langquest_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('mobile startup uses the web adventure welcome and its settings', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(const StartupSplash());
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.text('LangQuest'), findsOneWidget);
    if (MediaQuery.disableAnimationsOf(tester.element(find.byType(StartupSplash)))) {
      expect(find.byType(SlideTransition), findsNothing);
    } else {
      final slide = tester.widget<SlideTransition>(find.byType(SlideTransition));
      expect(slide.position.value.dx, greaterThan(-1));
    }

    SharedPreferences.setMockInitialValues({});
    final learner = LearnerStore(await SharedPreferences.getInstance(), adventure: configureAdventureUrl());
    expect(learner.adventure, isTrue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          learnerStoreProvider.overrideWithValue(learner),
          contentBundleProvider.overrideWith(() => ContentNotifier(ContentBundle(tracks: const []))),
        ],
        child: const LangQuestApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Choisir un cours'), findsOneWidget);
    await tester.tap(find.text('Féminin'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(learner.load().speakerForm.name, 'feminine');
  });

  testWidgets('the platform decodes a slowed lesson clip and replays an in-memory take twice', (tester) async {
    await configurePlayback();
    expect(canRecordTakes && canPlayClips, isTrue);
    expect(ambienceLoopFactory, isNotNull);
    expect(sfxPlayer, isNotNull);
    final player = createClipPlayer();
    addTearDown(player.dispose);
    final progress = <double>[];
    final subscription = player.progress.listen(progress.add);
    addTearDown(subscription.cancel);
    await player.play(bundledClipUrl('assets/sounds/beginner/arabic-moroccan-word.mp3'), rate: 0.72);
    expect(progress, contains(greaterThan(0.0)));
    expect(voicesPlaying.value, 0);

    final take = NativeTake(Uint8List(16000), 16000, -100);
    addTearDown(take.dispose);
    await take.play();
    await take.play();
    expect(previewsInProgress.value, 0);
  });
}
