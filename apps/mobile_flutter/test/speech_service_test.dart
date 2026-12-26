import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:langquest_mobile/core/audio/course_speech.dart';
import 'package:langquest_mobile/core/audio/word_clips.dart';
import 'package:langquest_mobile/core/backend/narrator.dart';
import 'package:langquest_mobile/core/learning/learner_brief.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';
import 'package:langquest_mobile/features/games/moscow/guest.dart';
import 'package:langquest_mobile/features/games/moscow/neighborhood.dart';

import 'call_fakes.dart';

final origin = Uri.parse('https://voice.test/');
http.Response pcm() => http.Response.bytes(List.filled(24000, 30), 200, headers: {'content-type': 'audio/pcm;rate=24000;channels=1'});

void main() {
  test('a stop cancels every active player, even if a listener detaches itself', () async {
    final speech = SpeechService();
    int calls = 0;
    void once() {
      calls++;
      speech.removeStopListener(once);
    }

    speech.addStopListener(once);
    speech.addStopListener(() => calls++);
    await speech.stop();
    await speech.stop();
    expect(calls, 3);
    expect(speech.generation, 2);
  });

  test('English words generate only on play, share an in-flight request and reuse slow replays', () async {
    final requests = <http.Request>[];
    final response = Completer<http.Response>();
    final library = CourseSpeech(
      origin,
      MockClient((request) async {
        requests.add(request);
        return response.future;
      }),
    );
    final player = FakeClipPlayer(instant: true);
    final speech = SpeechService();
    prepareWord(player, 'en', 'french', 'lundi');
    expect(requests, isEmpty);
    Future<void> tap(double rate) => sayWord(speech: speech, player: player, track: 'french', text: 'lundi', source: 'en', library: library, rate: rate);
    final first = tap(1);
    await speech.stop();
    final second = tap(1);
    response.complete(pcm());
    await Future.wait([first, second]);
    await tap(.72);
    expect(requests.single.url.path, '/course-audio');
    expect(jsonDecode(requests.single.body), {'kind': 'word', 'track': 'french', 'text': 'lundi'});
    expect(player.rates, [1, .72]);
    expect(player.played.first, startsWith('data:audio/wav;base64,UklGR'));
    expect(player.played.last, player.played.first);
  });

  test('English narration cancels stale playback and never generates in prepare', () async {
    final response = Completer<http.Response>();
    var calls = 0;
    final library = CourseSpeech(
      origin,
      MockClient((req) async {
        calls++;
        expect(jsonDecode(req.body)['language'], 'en');
        return response.future;
      }),
    );
    final output = FakeClipPlayer(instant: true);
    final narrator = ProgressiveNarrator(library, 'en', output, SpeechService());
    narrator.prepare('What do you answer?');
    expect(calls, 0);
    final request = narrator.say('What do you answer?');
    narrator.stop();
    response.complete(pcm());
    await request;
    expect(output.played, isEmpty);
    await narrator.say('What do you answer?');
    expect(calls, 1);
    expect(output.played, hasLength(1));
  });

  test('temporary failures use the local Gemini voice and leave the next request retryable', () async {
    final output = FakeClipPlayer(instant: true);
    var calls = 0;
    final library = CourseSpeech(origin, MockClient((req) async => ++calls == 1 ? http.Response('unavailable', 503) : pcm()));
    for (var i = 0; i < 2; i++) {
      await sayWord(speech: SpeechService(), player: output, track: 'russian', text: 'ноль', source: 'en', library: library);
    }
    expect(calls, 2);
    expect(output.played.first, endsWith(wordClip('russian', 'ноль')));
    expect(output.played.last, startsWith('data:audio/wav'));
  });

  test('Moscow uses private character and hint audio only on demand and keeps the current replay in memory', () async {
    final requests = <http.Request>[];
    final client = GuestPractice(
      origin,
      MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/chat') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'ru': 'Здравствуйте!',
                'fr': 'Bonjour !',
                'hint': 'Привет!',
                'speech': {'role': 'olga'},
                'hintSpeech': {'role': 'hint'},
              }),
            ),
            200,
          );
        }
        expect(request.url.path, '/turn-audio');
        expect(jsonDecode(request.body).keys, unorderedEquals(['ticket', 'text']));
        return pcm();
      }),
    );
    final turn = await client.chat(Neighbor.olga, 'личное', []);
    expect(requests, hasLength(1));
    expect(await turn.reply.audio!(), startsWith('data:audio/wav'));
    await turn.reply.audio!();
    await turn.suggestion.audio!();
    expect(requests, hasLength(3));
    expect(jsonDecode(requests.last.body)['ticket']['role'], 'hint');
  });

  test('a Moscow resident is told the learner\'s level and lines by id; without a level, the request is what it was', () async {
    final bodies = <Object?>[];
    final client = GuestPractice(
      origin,
      MockClient((request) async {
        bodies.add(jsonDecode(utf8.decode(request.bodyBytes)));
        return http.Response.bytes(utf8.encode(jsonEncode({'ru': 'Здравствуйте!', 'fr': 'Bonjour !', 'hint': 'Привет!'})), 200);
      }),
    );
    await client.chat(Neighbor.olga, 'Привет!', []);
    await client.chat(Neighbor.olga, 'Привет!', [], brief: const LearnerBrief(level: 'intermediate', known: ['id-1', 'id-2'], shaky: ['id-3']));
    await client.chat(Neighbor.olga, 'Привет!', [], brief: const LearnerBrief(level: 'beginner'));
    expect(bodies, [
      {'person': 'olga', 'words': 'Привет!', 'history': <Object?>[]},
      {
        'person': 'olga',
        'words': 'Привет!',
        'history': <Object?>[],
        'level': 'intermediate',
        'known': ['id-1', 'id-2'],
        'shaky': ['id-3'],
      },
      {'person': 'olga', 'words': 'Привет!', 'history': <Object?>[], 'level': 'beginner', 'known': <Object?>[], 'shaky': <Object?>[]},
    ]);
  });
}
