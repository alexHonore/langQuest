import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../services/speech_service.dart';
import 'clip_player.dart';
import 'course_speech.dart';

/// Short, self-contained word recordings. Unlike a line ID these keys are
/// independent of a particular mission, speaker setting or display script.
/// Changing the written word also changes its URL on cached installations.
String wordClip(String track, String text) {
  final language = track == 'chinese-mandarin' ? 'chinese-simplified' : track;
  final hash = sha256.convert(utf8.encode(text)).toString().substring(0, 16);
  return 'assets/sounds/words/$language-$hash.mp3';
}

/// French is taught only from English, so its words are created on demand.
/// Never charge for building a screen or for swiping past a word.
void prepareWord(ClipPlayer? player, String source, String track, String text, {String? original}) {
  if (source == 'en' || track == 'french') return;
  if (player != null) prepareClip(player, bundledClipUrl(original ?? wordClip(track, text)));
}

Future<void> sayWord({
  required SpeechService speech,
  required ClipPlayer? player,
  required String track,
  required String text,
  required String source,
  required CourseSpeech? library,
  String? original,
  double rate = 1,
}) async {
  final token = speech.generation;
  if (player == null) return speech.unavailable();
  bool stopped() => token != speech.generation;
  Future<bool> generated() async {
    if (library == null) return false;
    player.prime();
    final url = await library.word(track, text);
    if (stopped()) return true;
    return url != null && await playClip(player, url, rate: rate);
  }

  // English-source first listens are progressive. An existing Gemini
  // recording in the same variety can still help during a network outage.
  if (source == 'en' && (await generated() || stopped())) return;
  for (final asset in [?original, if (track != 'french') wordClip(track, text)]) {
    if (await playClip(player, bundledClipUrl(asset), rate: rate) || stopped()) return;
  }
  if (source != 'en' && (await generated() || stopped())) return;
  speech.unavailable();
}
