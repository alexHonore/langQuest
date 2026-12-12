import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Plays the bundled asset [asset].
typedef SfxPlayer = void Function(String asset);

SfxPlayer? get sfxPlayer => _play;

/// One element per sound, loaded once; a sound asked for again while it plays starts over (they are short).
final _elements = <String, web.HTMLAudioElement>{};

void _play(String asset) {
  try {
    // The web build serves an asset under `assets/` + its key.
    final audio = _elements.putIfAbsent(asset, () => web.HTMLAudioElement()
      ..src = Uri.base.resolve('assets/$asset').toString()
      ..preload = 'auto');
    audio.currentTime = 0;
    // Refused before the learner's first tap (autoplay rules) or when the file is missing: the interface stays silent.
    audio.play().toDart.ignore();
  } catch (_) {
    // No audio element: silent.
  }
}
