import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../core/audio/clip_player.dart';
import '../../core/services/speech_service.dart';
import 'accent_catalog.dart';

/// Each regional model has two performances of the same written line.
/// Use the original script even when the learner prefers transliteration.
String labClip(String locale, String line, {required bool slow}) {
  final hash = sha256.convert(utf8.encode(line)).toString().substring(0, 16);
  return 'assets/sounds/accents/${locale.toLowerCase()}-$hash-${slow ? 'slow' : 'normal'}.mp3';
}

class LabClips {
  LabClips(LabAccent accent, SoundDrill sound)
    : normal = bundledClipUrl(labClip(accent.locale, sound.line, slow: false)),
      slow = bundledClipUrl(labClip(accent.locale, sound.line, slow: true));

  final String normal;
  final String slow;

  void prepare(ClipPlayer player) {
    prepareClip(player, normal);
    prepareClip(player, slow);
  }

  /// Use the other take of this exact regional voice if a download failed.
  /// A stop (including a microphone press) must never trigger more speech.
  Future<bool> play(ClipPlayer player, SpeechService speech, {required bool slowly}) async {
    final token = speech.generation;
    if (await playClip(player, slowly ? slow : normal) || token != speech.generation) return true;
    return playClip(player, slowly ? normal : slow, rate: slowly ? 0.72 : 1);
  }
}
