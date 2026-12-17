/// Playing a character's synthesized lines in a live conversation, with the output level for lip-sync.
library;

import 'package:flutter/foundation.dart';

/// A Flutter asset key already starts with assets/. Only web adds the
/// extra HTTP directory. Keep native playback independent of the web host.
Uri get bundledAudioRoot => kIsWeb ? Uri.base.resolve('assets/assets/') : Uri.parse('asset:///assets/');

String bundledClipUrl(String asset) {
  final uri = bundledAudioRoot.resolve(asset.substring('assets/'.length));
  const version = String.fromEnvironment('LQ_AUDIO_VERSION');
  if (kIsWeb && version.isNotEmpty) return uri.replace(queryParameters: {'v': version}).toString();
  return uri.toString();
}

/// How many clips are playing now (a character's line, the narration, a real example): the place's ambience drops
/// under them (`ambience.dart`).
final voicesPlaying = ValueNotifier<int>(0);

/// Plays one clip at a time.
abstract class ClipPlayer {
  /// Readies audio output; call it from the learner's tap (browsers start audio only from a gesture).
  void prime();

  /// Plays [url] (a `data:` URL of the server's audio, an https URL or a bundled asset's URL); completes when the clip
  /// ends, fails or is stopped. [rate] below 1 plays it slower at the same pitch (the "Slowly" button).
  Future<void> play(String url, {double rate = 1});

  /// The output level while playing, 0–1, about twenty times a second (the portrait's mouth follows it).
  Stream<double> get levels;

  /// How far the clip has played, 0–1 (the subtitle follows it).
  Stream<double> get progress;

  /// Stops the clip playing now (play's future completes).
  void stop();

  void dispose();
}

/// Some browsers grant playback per element. Arm the output from the
/// original gesture, before a recording, network call or route transition.
abstract interface class ReplyPlayer implements ClipPlayer {
  void prepareReplies();
}

void prepareReplies(ClipPlayer? player) {
  if (player is ReplyPlayer) {
    player.prepareReplies();
  } else {
    player?.prime();
  }
}

/// Optional, silent preparation of known public speech. Never synthesize a
/// server reply, activate the microphone or play anything speculatively.
abstract interface class ClipPreloader implements ClipPlayer {
  void preload(String url);
}

void prepareClip(ClipPlayer? player, String url) {
  if (player is ClipPreloader) player.preload(url);
}

/// Rebuilds (including animation frames) can present the same row many
/// times. Limit speculative requests even on a long recap or rapid paging.
/// An actual tap bypasses this window and is never delayed.
class PreloadWindow {
  final _clock = Stopwatch()..start();
  final _seen = <String, int>{};

  bool admit(String url) {
    final now = _clock.elapsedMilliseconds;
    _seen.removeWhere((_, at) => now - at >= 2000);
    if (_seen.containsKey(url) || _seen.values.where((at) => now - at < 400).length >= 6) return false;
    _seen[url] = now;
    return true;
  }
}

/// An explicit stop is handled, so a cancelled tap never starts a fallback.
abstract interface class CheckedClipPlayer implements ClipPlayer {
  Future<bool> playChecked(String url, {double rate = 1});
}

Future<bool> playClip(ClipPlayer player, String url, {double rate = 1}) async {
  try {
    if (player is CheckedClipPlayer) return await player.playChecked(url, rate: rate);
    await player.play(url, rate: rate);
    return true;
  } catch (_) {
    return false;
  }
}
