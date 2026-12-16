import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../backend/moscow_usage.dart';
import 'wav.dart';

/// Only authored words and instruction prompts enter the shared library.
/// A small memory cache makes replays instant. The Worker owns persistence.
class CourseSpeech {
  CourseSpeech(this.base, this.client);
  final Uri base;
  final http.Client client;
  final _ready = <String, String>{};
  final _pending = <String, Future<String?>>{};
  static const _limit = 8 * 1024 * 1024;
  int _size = 0;

  Future<String?> moscow(String text) => _get({'kind': 'moscow', 'text': text});
  Future<String?> word(String track, String text) => _get({'kind': 'word', 'track': track, 'text': text});
  Future<String?> narrate(String language, String text) => _get({'kind': 'narration', 'language': language, 'text': text});

  Future<String?> _get(Map<String, String> request) {
    final key = jsonEncode(request);
    final cached = _ready.remove(key);
    if (cached != null) {
      _ready[key] = cached;
      return Future.value(cached);
    }
    return _pending.putIfAbsent(key, () async {
      try {
        final clip = await fetchSpeech(client, base.resolve('/course-audio'), request);
        if (clip != null && clip.length <= _limit) {
          while (_size + clip.length > _limit) {
            _size -= _ready.remove(_ready.keys.first)!.length;
          }
          _size += clip.length;
          _ready[key] = clip;
        }
        return clip;
      } finally {
        _pending.remove(key);
      }
    });
  }
}

/// Private Moscow replies use this transport directly. They never enter
/// CourseSpeech or its shared storage.
Future<String?> fetchSpeech(http.Client client, Uri endpoint, Map<String, Object> body) async {
  try {
    final response = await client
        .post(endpoint, headers: {'Content-Type': 'application/json; charset=utf-8', if (!kIsWeb) 'X-LangQuest-Client': 'native'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 42));
    final pcm = response.bodyBytes;
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('audio/pcm;rate=24000') ||
        pcm.length < 4800 ||
        pcm.length.isOdd ||
        pcm.length > 3200000) {
      return null;
    }
    return 'data:audio/wav;base64,${base64Encode(pcm16ToWav(pcm, 24000))}';
  } catch (_) {
    return null;
  }
}

final courseSpeechProvider = Provider<CourseSpeech?>((ref) {
  const origin = String.fromEnvironment('COURSE_AUDIO_ORIGIN', defaultValue: 'https://langquest-moscow-pilot.langquest-nsh.workers.dev');
  if (origin.isEmpty) return null;
  final client = ref.watch(moscowClientProvider);
  return CourseSpeech(Uri.parse(origin), client);
});
