import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Regional voices for Accent Lab and recovery when a recording fails.
/// Always require the exact course locale. Colloquial Arabic has no device
/// locale because system Arabic voices use Modern Standard Arabic.
class SpeechService {
  SpeechService({FlutterTts? tts, this.slowFactor, this.voiceRetryDelay = const Duration(milliseconds: 400)}) : _tts = tts ?? FlutterTts();

  final double? slowFactor;
  final FlutterTts _tts;
  bool _configured = false;
  int _generation = 0;
  int get generation => _generation;
  final _failures = StreamController<void>.broadcast();
  void unavailable() {
    if (!_failures.isClosed) _failures.add(null);
  }

  /// Only use a verified matching locale. Ignore a late reply if another
  /// sound, a new screen, or the microphone already stopped this request.
  Future<void> recover(String text, String? locale, {bool slow = false}) async {
    final token = _generation;
    final available = locale != null && await supports(locale);
    if (token != _generation) return;
    if (!available) return unavailable();
    await speak(text, locale: locale, slow: slow);
  }

  final _stopListeners = <void Function()>{};

  /// Also stopped whenever the device voice is (the server's AI voice, which stands in for it).
  void addStopListener(void Function() listener) => _stopListeners.add(listener);
  void removeStopListener(void Function() listener) => _stopListeners.remove(listener);
  Future<Set<String>>? _voiceLocales;

  /// Browsers list no voices until they have loaded them (Chrome fills the list asynchronously), and some
  /// Android engines until they have started: an empty list is asked again a few times before it counts.
  static const int voiceListAttempts = 6;
  final Duration voiceRetryDelay;

  /// flutter_tts rates: on iOS and Android 0.5 is the normal pace; in a browser the rate is the Web Speech API's,
  /// where 1 is normal (0.5 there was already half speed, so "Slowly" barely differed).
  static double get normalRate => kIsWeb ? 1.0 : 0.5;
  static double get slowRate => kIsWeb ? 0.6 : 0.3;

  Future<void> _configure() async {
    if (_configured) return;
    _configured = true;
    try {
      // Play even with the ring/silent switch on, like the rest of the app's audio.
      await _tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [
        IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
      ], IosTextToSpeechAudioMode.defaultMode);
    } catch (_) {
      // Not iOS, or the category is already set: speaking still works.
    }
    try {
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {}
  }

  /// Normalized locale tag (`es_ES` → `es-es`).
  static String normalizeLocale(String tag) => tag.replaceAll('_', '-').toLowerCase();

  /// The locales of the device's voices; null when there is no speech engine at all (nothing to wait for).
  Future<Set<String>?> _readVoiceLocales() async {
    try {
      final voices = await _tts.getVoices;
      if (voices is! List) return const {};
      return {
        for (final v in voices)
          if (v is Map && v['locale'] is String) normalizeLocale(v['locale'] as String),
      };
    } catch (_) {
      return null;
    }
  }

  Future<Set<String>> _loadVoiceLocales() async {
    for (var attempt = 1; ; attempt++) {
      final locales = await _readVoiceLocales();
      if (locales == null) return const {};
      if (locales.isNotEmpty || attempt >= voiceListAttempts) return locales;
      await Future<void>.delayed(voiceRetryDelay);
    }
  }

  /// Whether the device has a voice for exactly [locale] (e.g. `es-ES`). Null means "no voice may be used".
  Future<bool> supports(String? locale) async {
    if (locale == null || locale.isEmpty) return false;
    final locales = await (_voiceLocales ??= _loadVoiceLocales());
    // Never keep an empty answer: the next screen asks again (the engine may have finished starting by then).
    if (locales.isEmpty) _voiceLocales = null;
    return locales.contains(normalizeLocale(locale));
  }

  /// A device voice for [language] in any region (`en` → `en-US`), for narration in the learner's own language;
  /// null when the device has none.
  Future<String?> voiceForLanguage(String language) async {
    final locales = await (_voiceLocales ??= _loadVoiceLocales());
    if (locales.isEmpty) _voiceLocales = null;
    const preferred = {
      'en': ['en-us', 'en-gb'],
      'fr': ['fr-fr', 'fr-ca'],
    };
    final match = [...?preferred[language], ...locales.where((l) => l == language || l.startsWith('$language-')).toList()..sort()].where(locales.contains);
    if (match.isEmpty) return null;
    final parts = match.first.split('-');
    return parts.length < 2 ? parts.first : '${parts.first}-${parts.sublist(1).join('-').toUpperCase()}';
  }

  /// Follow spoken text at the word boundaries supplied by the device.
  /// Engines without boundary events still play the complete utterance.
  Future<void> speakFollowing(String text, {required String locale, required bool slow, required ValueChanged<double> progress}) async {
    final request = ++_progressId;
    _tts.setProgressHandler((spoken, start, end, word) {
      if (request == _progressId && spoken == text && text.isNotEmpty) progress(start / text.length);
    });
    try {
      await speak(text, locale: locale, slow: slow);
    } finally {
      if (request == _progressId) _tts.setProgressHandler((_, _, _, _) {});
    }
  }

  int _progressId = 0;

  /// Speak [text]; completes when the utterance ends (or is stopped).
  Future<void> speak(String text, {required String locale, bool slow = false}) async {
    final token = _generation;
    await _configure();
    if (token != _generation) return;
    try {
      await _tts.stop();
      await _tts.setLanguage(locale);
      await _tts.setSpeechRate(slow ? (slowFactor == null ? slowRate : normalRate * slowFactor!) : normalRate);
      if (token != _generation) return;
      final result = await _tts.speak(text).timeout(const Duration(seconds: 25));
      if (result == 0 && token == _generation) unavailable();
    } catch (_) {
      if (token == _generation) unavailable();
    }
  }

  Future<void> stop() async {
    _generation++;
    for (final listener in [..._stopListeners]) {
      listener();
    }
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

final deviceSlowFactorProvider = Provider<double?>((ref) => null);

final speechServiceProvider = Provider<SpeechService>((ref) {
  final service = SpeechService(slowFactor: ref.watch(deviceSlowFactorProvider));
  ref.onDispose(service.stop);
  ref.onDispose(service._failures.close);
  return service;
});

/// Whether a voice exists for a locale on this device (drives whether listen buttons exist at all).
/// Auto-disposed so a screen opened later asks again (the engine may have finished starting meanwhile).
final voiceAvailableProvider = FutureProvider.autoDispose.family<bool, String?>((ref, locale) {
  return ref.read(speechServiceProvider).supports(locale);
});

final playbackFailureProvider = StreamProvider<void>((ref) => ref.watch(speechServiceProvider)._failures.stream);
