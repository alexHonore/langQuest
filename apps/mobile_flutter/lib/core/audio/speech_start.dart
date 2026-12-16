import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

/// Known quiet lead-ins measured by tool/speech_starts.py. Loading is optional
/// and never holds up the first frame or a tap. Unknown clips start at zero.
class SpeechStarts {
  SpeechStarts(String json) : _offsets = jsonDecode(json) as Map<String, dynamic>;

  final Map<String, dynamic> _offsets;
  static SpeechStarts? _index;

  static Future<void> load() async {
    try {
      _index = SpeechStarts(await rootBundle.loadString('assets/audio/starts.json', cache: false));
    } catch (_) {
      // An older offline installation may not yet have the index.
    }
  }

  static int forUrl(String url) => _index?.lookup(url) ?? 0;

  int lookup(String url) {
    if (url.startsWith('data:') || url.startsWith('blob:')) return 0;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.path.endsWith('.mp3')) return 0;
    final name = uri.pathSegments.last;
    final key = sha256.convert(utf8.encode(name)).toString().substring(0, 16);
    final value = _offsets[key];
    return value is int && value >= 20 && value <= 450 ? value : 0;
  }
}
