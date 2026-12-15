import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../services/speech_service.dart';
import 'clip_player.dart';

/// Short, self-contained word recordings. Unlike a line ID these keys are
/// independent of a particular mission, speaker setting or display script.
/// Changing the written word also changes its URL on cached installations.
String wordClip(String track, String text) {
  final language = track == 'chinese-mandarin' ? 'chinese-simplified' : track;
  final hash = sha256.convert(utf8.encode(text)).toString().substring(0, 16);
  return 'assets/sounds/words/$language-$hash.mp3';
}

/// Start synchronously from the speaker tap, including in mobile Safari.
/// A bundled word is also available if an older lesson recording fails.
Future<void> sayWord({
  required SpeechService speech,
  required ClipPlayer? player,
  required String track,
  required String text,
  required String? locale,
  String? original,
  double rate = 1,
}) async {
  final token = speech.generation;
  if (player != null) {
    for (final asset in [?original, wordClip(track, text)]) {
      if (await playClip(player, bundledClipUrl(asset), rate: rate) || token != speech.generation) return;
    }
  }
  await speech.recover(text, locale);
}
