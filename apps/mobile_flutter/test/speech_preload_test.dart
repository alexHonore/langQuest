import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/backend/narrator.dart';
import 'package:langquest_mobile/core/backend/server_voice.dart';
import 'package:langquest_mobile/core/content/bundled_voices.dart';
import 'package:langquest_mobile/core/content/content_source.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';

import 'call_fakes.dart';

class _Player extends FakeClipPlayer implements ClipPreloader {
  _Player() : super(instant: true);

  final prepared = <String>[];

  @override
  void preload(String url) => prepared.add(url);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('look-ahead silently resolves speaker forms, blocks hidden forms and uses the repaired URL', () async {
    final player = _Player();
    final location = ContentLocation.parse('https://course.test/').withAudioRepairs(
      '{"lines/he.mp3":{"file":"lines/clean/he.v2.mp3"}}',
      Uri.parse('asset:///assets/'),
    );
    final voice = LineVoice(
      source: LineVoiceSource.bundled,
      speech: SpeechService(),
      references: const {'original': 'he', 'hidden': null},
      bundled: BundledVoice(
        voices: () => const BundledVoices(clips: {'he': 'assets/audio/lines/he.mp3', 'hidden': 'assets/audio/lines/hidden.mp3'}),
        player: player,
        location: location,
      ),
    );
    voice.prepare('original', slow: true);
    voice.prepareRecording('hidden');
    voice.prepareRecording('missing');
    expect(player.prepared, ['asset:///assets/audio/lines/clean/he.v2.mp3']);
    expect(player.played, isEmpty);
    expect(player.primed, 0);
    await voice.say(text: 'Hello!', expressionId: 'original', slow: true);
    expect(player.played, player.prepared);
    expect(player.rates, [slowPlaybackRate]);
    player.dispose();
  });

  test('narrator prepares recorded lines without speaking or asking the server to create a missing line', () async {
    final player = _Player();
    final narrator = BundledNarrator(
      narration: const BundledNarration({'Hello': 'assets/audio/narration/hello.mp3'}),
      player: player,
      location: ContentLocation.parse('https://course.test/'),
    );
    narrator.prepareRecording('not recorded');
    narrator.prepare('Hello');
    expect(player.prepared, ['https://course.test/audio/narration/hello.mp3']);
    expect(player.played, isEmpty);
    await narrator.say('Hello');
    expect(player.played, player.prepared);
    player.dispose();
  });
}
