import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/audio/course_speech.dart';
import '../../../core/audio/take_recorder.dart';
import 'dialogue.dart';
import 'neighborhood.dart';

/// The hosted pilot has its own bounded API. In particular no course,
/// account token, installation ID or avatar travels with a guest turn.
final moscowGuestProvider = Provider<GuestPractice?>((ref) {
  const origin = String.fromEnvironment('MOSCOW_GUEST_ORIGIN');
  if (origin.isEmpty) return null;
  final client = http.Client();
  ref.onDispose(client.close);
  return GuestPractice(Uri.parse(origin), client);
});

class GuestLimit implements Exception {
  const GuestLimit();
}

class GuestPractice {
  GuestPractice(this.base, this.client);
  final Uri base;
  final http.Client client;

  Future<Map<String, dynamic>> _post(String path, Map<String, Object> body) async {
    final response = await client
        .post(base.resolve(path), headers: {'content-type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 28));
    if (response.statusCode == 429) throw const GuestLimit();
    if (response.statusCode != 200) throw const FormatException('Guest turn unavailable');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  Future<String> transcribe(RecordedTake recording) async {
    final wav = await recording.wav();
    if (wav == null || wav.isEmpty) throw const FormatException('Missing audio');
    final reply = await _post('/voice', {'audio': base64Encode(wav)});
    return (reply['text'] as String).trim();
  }

  Future<({Phrase reply, Phrase suggestion})> chat(Neighbor person, String words, List<Map<String, String>> history) async {
    final result = await _post('/chat', {'person': person.name, 'words': words, 'history': history});
    // The current two phrases alone retain their private audio. An interrupted
    // tap may reuse a pending request, while a failed request can be retried.
    Phrase phrase(String text, String reading, String gloss, Object? ticket) {
      if (ticket is! Map) return Phrase(text, reading, gloss);
      Future<String?>? pending;
      Future<String?> load() => pending ??= fetchSpeech(client, base.resolve('/turn-audio'), {'text': text, 'ticket': ticket}).then((url) {
        if (url == null) pending = null;
        return url;
      });
      return Phrase(text, reading, gloss, audio: load);
    }

    final reply = phrase(result['ru'] as String, result['latin'] as String? ?? '', result['fr'] as String, result['speech']);
    final suggestion = phrase(result['hint'] as String? ?? '', '', result['hintFr'] as String? ?? '', result['hintSpeech']);
    return (reply: reply, suggestion: suggestion);
  }
}
