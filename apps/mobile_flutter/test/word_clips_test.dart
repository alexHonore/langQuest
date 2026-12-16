@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:audio_decode/audio_decode.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/core/audio/clip_player.dart';
import 'package:langquest_mobile/core/audio/speech_start.dart';
import 'package:langquest_mobile/core/audio/word_clips.dart';
import 'package:langquest_mobile/core/content/content_models.dart';
import 'package:langquest_mobile/core/content/content_source.dart';
import 'package:langquest_mobile/core/services/speech_service.dart';
import 'package:langquest_mobile/features/accent_lab/accent_catalog.dart';
import 'package:langquest_mobile/features/accent_lab/lab_clips.dart';
import 'package:langquest_mobile/features/adventure/scene_words.dart';
import 'package:langquest_mobile/features/games/abc_words.dart';

import 'call_fakes.dart' show FakeClipPlayer;
import 'support.dart';

class _FailingOutput extends FakeClipPlayer implements CheckedClipPlayer {
  @override
  Future<bool> playChecked(String url, {double rate = 1}) async {
    played.add(url);
    return false;
  }
}

class _Device extends SpeechService {
  bool failed = false;
  @override
  void unavailable() {
    failed = true;
  }
}

final _starts = SpeechStarts(File('assets/audio/starts.json').readAsStringSync());

double checkEnding(String asset) {
  final pcm = decodeAudio(File(asset).readAsBytesSync());
  final samples = pcm.samples;
  final perSecond = pcm.sampleRate * pcm.channels;
  final tail = perSecond ~/ 5;
  final skip = _starts.lookup(asset);
  if (skip != 0) {
    final guard = (skip + 30) * perSecond ~/ 1000;
    expect(samples.take(guard).any((sample) => sample.abs() > 100), isFalse, reason: 'Opening at risk in $asset. Rebuild with tool/speech_starts.py');
  }
  // Check exactly 200 ms from the end. A partial final meter bin
  // otherwise changes how much of the preceding word gets measured.
  final last = samples.lastIndexWhere((sample) => sample.abs() > 820);
  final first = samples.indexWhere((sample) => sample.abs() > 820);
  expect(first, isNonNegative, reason: 'Silent clip $asset');
  expect(last - first, greaterThan(perSecond ~/ 20), reason: 'Speech too short in $asset');
  expect(samples.length - last - 1, greaterThanOrEqualTo(tail), reason: 'Abrupt ending in $asset');
  return (last - first) / perSecond;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('onsets follow the same public clip on web and native, never a private take', () {
    const path = 'assets/sounds/beginner/russian-price.mp3';
    final lead = _starts.lookup('asset:///$path');
    expect(lead, greaterThan(0));
    expect(_starts.lookup('https://example.org/assets/$path?v=123'), lead);
    expect(_starts.lookup('blob:https://example.org/$path'), 0);
    expect(_starts.lookup('data:audio/wav;base64,abc'), 0);
    expect(_starts.lookup('assets/unknown.mp3'), 0);
  });

  test('rebuilding a view does not start a stream of speculative requests', () {
    final hints = PreloadWindow();
    for (var index = 0; index < 6; index++) {
      expect(hints.admit('clip$index'), isTrue);
      expect(hints.admit('clip$index'), isFalse);
    }
    expect(hints.admit('clip6'), isFalse);
  });

  test('a failed word tries the recorded backup and signals a retry without system speech', () async {
    final player = _FailingOutput();
    final speech = _Device();
    await sayWord(speech: speech, player: player, track: 'russian', text: 'ноль', source: 'fr', library: null, original: 'assets/sounds/existing.mp3');
    expect(player.played, hasLength(2));
    expect(player.played.last, endsWith(wordClip('russian', 'ноль')));
    expect(speech.failed, isTrue);
  });

  test('game words, scene words and beginner excerpts contain speech and a quiet ending', () {
    final clips = <String, List<String?>>{};
    for (final track in testBundle.tracks) {
      if (track.id == 'chinese-mandarin') continue;
      void add(String text, String? reading) {
        clips[wordClip(track.id, text)] = [track.id, text, reading];
      }

      if (hasAbcs(track.id)) {
        for (final topic in AbcTopic.values) {
          for (final word in topic.words(track.id)) {
            add(word.text, word.forms.firstOrNull?.text);
          }
        }
      }
      for (final form in SpeakerForm.values) {
        for (final word in SceneWords.glossary(track.id, form)) {
          add(word.text, word.latin);
        }
      }
    }
    if (Platform.environment['LQ_WORD_LIST'] case final path?) {
      File(path).writeAsStringSync(jsonEncode(clips));
      return;
    }
    final expected = <String, Set<String>>{};
    for (final row in clips.values) {
      expected.putIfAbsent(row.first!, () => <String>{}).add(row[1]!);
    }
    final words = {for (final track in expected.keys.toList()..sort()) track: expected[track]!.toList()..sort()};
    final approved = File('../api/moscow-pilot/words.json');
    // Keep Docker builds independent of the Worker sources.
    if (const bool.fromEnvironment('WRITE_COURSE_AUDIO')) {
      approved.writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(words)}\n');
    } else if (approved.existsSync()) {
      expect(jsonDecode(approved.readAsStringSync()), words);
    }
    clips.removeWhere((_, row) => row.first == 'french');
    expect(Directory('assets/sounds/words').listSync().whereType<File>().where((f) => f.path.endsWith('.mp3')).map((f) => f.path).toSet(), clips.keys.toSet());
    final missing = clips.keys.where((p) => !File(p).existsSync() || File(p).lengthSync() < 700);
    expect(missing.take(8), isEmpty, reason: 'Missing recorded word');
    final excerpts = Directory('assets/sounds/beginner').listSync().whereType<File>().where((f) => f.path.endsWith('.mp3'));
    for (final asset in [...clips.keys, ...excerpts.map((f) => f.path)]) {
      checkEnding(asset);
    }
    expect(wordClip('chinese-simplified', '一'), wordClip('chinese-mandarin', '一'));
  });

  test('every Lab model has two complete recordings and slower speech in the slow take', () {
    final files = <String>{};
    for (final track in testBundle.tracks) {
      for (final accent in accentsFor(track.id, 'fr')) {
        for (final sound in accent.rounds(track.id).expand((round) => round)) {
          final normal = labClip(accent.locale, sound.line, slow: false);
          final slow = labClip(accent.locale, sound.line, slow: true);
          expect(files.add(normal) && files.add(slow), isTrue, reason: normal);
          // Compare the spoken interval, excluding leading and trailing silence.
          final duration = checkEnding(normal);
          expect(checkEnding(slow), greaterThan(duration * 1.1), reason: slow);
        }
      }
    }
    final bundled = Directory('assets/sounds/accents').listSync().where((f) => f.path.endsWith('.mp3')).map((f) => f.path);
    expect(bundled.toSet(), files);
  });

  test('lesson lines, narration, story intros and real examples leave room after speech', () {
    // Resolve the same replacements as the player, including cached names.
    final base = Uri.directory(Directory.current.path);
    final manifest = File('assets/audio/repairs.json').readAsStringSync();
    final location = ContentLocation(base.resolve('assets/')).withAudioRepairs(manifest, base.resolve('assets/'));
    final files = <String>{};
    for (final dir in ['assets/audio', 'assets/sounds/story']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
        if (f.path.endsWith('.mp3')) files.add(location.clip(f.path).toFilePath());
      }
    }
    for (final file in files) {
      checkEnding(file);
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
