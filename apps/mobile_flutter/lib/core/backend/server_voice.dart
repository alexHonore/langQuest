import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/clip_player.dart';
import '../audio/wav.dart';
import '../audio/clip_player_provider.dart';
import '../content/bundled_voices.dart';
import '../content/content_bundle.dart';
import '../content/content_source.dart';
import '../services/app_state.dart';
import '../services/speech_service.dart';
import 'account.dart';
import 'api_client.dart';
import 'curriculum_ids.dart';
import 'server_course.dart';

/// The server's synthetic voice for a course's approved lines (`POST /v1/speech/synthesize` by expression id): used
/// where the device has no voice for the course's exact variety (Darija, or a browser without that locale). Each clip
/// is fetched once per session and kept in memory; nothing is stored on the device.
class ServerVoice {
  ServerVoice({required this.api, required this.course, required this.player, this.slowRate = slowPlaybackRate});
  final double slowRate;

  final LangQuestApi api;
  final ServerCourse course;
  final ClipPlayer player;
  int _generation = 0;
  final _clips = <String, Future<String?>>{};

  /// The clip of [expressionId] (a bundle id), as a playable URL; null when the server has none for it.
  Future<String?> clip(String expressionId, {bool slow = false}) {
    final key = '$expressionId|${slow ? 'slow' : 'normal'}';
    return _clips.putIfAbsent(
      key,
      () => _fetch(expressionId, slow).then((url) {
        if (url == null) _clips.remove(key); // a failure is asked again next time
        return url;
      }),
    );
  }

  Future<String?> _fetch(String expressionId, bool slow) async {
    try {
      final data = await api.synthesize(
        enrollmentId: course.enrollmentId,
        targetVarietyId: course.targetVarietyId,
        expressionId: expressionServerId(expressionId),
        slow: slow,
      );
      final audio = data['audio'] is Map ? data['audio'] as Map : const {};
      final url = audio['url'];
      if (url is String && url.isNotEmpty) return url;
      final base64 = audio['base64'];
      if (base64 is! String || base64.isEmpty) return null;
      // Raw PCM (some varieties' voice, e.g. Darija) gets the WAV header a browser needs.
      return audioDataUrl(
        base64,
        encoding: '${audio['encoding'] ?? 'mp3'}',
        sampleRateHz: (audio['sampleRateHz'] as num?)?.toInt(),
        durationMs: (audio['durationMs'] as num?)?.toInt(),
      );
    } on ApiException {
      return null;
    }
  }

  /// Says [expressionId]; completes when the clip ends (or at once when there is none). False when the server had
  /// no clip for it. Slowly is the same clip played slower (a model asked to "speak slowly" barely does).
  Future<bool> speak(String expressionId, {bool slow = false}) async {
    player.stop();
    final token = ++_generation;
    final url = await clip(expressionId);
    if (token != _generation) return true;
    if (url == null) return false;
    final played = await playClip(player, url, rate: slow ? slowRate : 1);
    if (!played) _clips.remove("$expressionId|normal");
    return played;
  }

  void stop() {
    _generation++;
    player.stop();
  }
}

/// The active course's server voice: signed in, the server answers, it voices this course (`GET /v1/courses`
/// `speechSynthesis`), and clips can be played here. Null otherwise.
final serverVoiceProvider = Provider<ServerVoice?>((ref) {
  final api = ref.watch(apiProvider);
  final makePlayer = ref.watch(clipPlayerFactoryProvider);
  final active = ref.watch(appStateProvider.select((s) => s.activeCourse));
  if (api == null || makePlayer == null || active == null) return null;
  final course = ref.watch(accountProvider).serverCourse(active.id);
  final offer = ref.watch(serverOffersProvider(active.source)).asData?.value[active.track.id];
  if (course == null || offer == null || !offer.aiVoice) return null;
  final player = makePlayer();
  final voice = ServerVoice(slowRate: _rate(ref), api: api, course: course, player: player);
  // Whatever stops the device voice (a new line, a recording starting) stops this one too.
  final speech = ref.read(speechServiceProvider);
  speech.addStopListener(voice.stop);
  ref.onDispose(() {
    speech.removeStopListener(voice.stop);
    player.dispose();
  });
  return voice;
});

/// "Slowly": the clip played at this rate, at the same pitch.
const double slowPlaybackRate = 0.72;
double _rate(Ref ref) => ref.watch(appStateProvider.select((s) => s.learner.adventure)) ? 0.52 : slowPlaybackRate;

/// The course lines pre-recorded by natural AI voices and bundled with the app (`BundledVoices`): played for every
/// learner, signed in or not, offline too. Null where clips cannot be played.
class BundledVoice {
  BundledVoice({required BundledVoices Function() voices, required this.player, required this.location, this.slowRate = slowPlaybackRate})
    : _voices = voices; // ignore: prefer_initializing_formals

  /// The voices of the courses in memory, as they are now (a course read later adds its own).
  final BundledVoices Function() _voices;
  final ClipPlayer player;

  /// Where the clips are (the content bucket): a clip is fetched when it is played, and the browser keeps it.
  final ContentLocation location;
  final double slowRate;

  BundledVoices get voices => _voices();

  bool has(String? expressionId) => voices.clipOf(expressionId) != null;

  void prepare(String? expressionId) {
    final clip = voices.clipOf(expressionId);
    if (clip != null) prepareClip(player, location.clip(clip).toString());
  }

  /// Says [expressionId]; false when no clip is recorded for it.
  Future<bool> speak(String expressionId, {bool slow = false}) async {
    final clip = voices.clipOf(expressionId);
    if (clip == null) return false;
    player.stop();
    return playClip(player, location.clip(clip).toString(), rate: slow ? slowRate : 1);
  }

  void stop() => player.stop();
}

final bundledVoiceProvider = Provider<BundledVoice?>((ref) {
  final makePlayer = ref.watch(clipPlayerFactoryProvider);
  // Only whether there are voices: a course's voices arriving must not replace the player (and cut a clip).
  final hasVoices = ref.watch(contentBundleProvider.select((b) => !b.voices.isEmpty));
  if (makePlayer == null || !hasVoices) return null;
  final player = makePlayer();
  final voice = BundledVoice(
    slowRate: _rate(ref),
    voices: () => ref.read(contentBundleProvider).voices,
    player: player,
    location: ref.watch(contentLocationProvider),
  );
  // Whatever stops the device voice (a new line, a recording starting) stops this one too.
  final speech = ref.read(speechServiceProvider);
  speech.addStopListener(voice.stop);
  ref.onDispose(() {
    speech.removeStopListener(voice.stop);
    player.dispose();
  });
  return voice;
});

/// How a line is voiced on this device for the active course: its bundled AI clip first (any learner); else the
/// server's AI voice (signed in, on a course it voices); else none (listen controls are then not shown). The app never
/// picks [LineVoiceSource.device] ([lineVoiceProvider]); it is kept for tests of the players.
enum LineVoiceSource { device, server, bundled, none }

@immutable
class LineVoice {
  const LineVoice({required this.source, this.locale, this.server, this.bundled, this.references = const {}, required this.speech});

  /// The voice for lines without a bundled clip (`bundled` when only bundled clips can be played).
  final LineVoiceSource source;

  /// The course's bundled AI clips, played first.
  final BundledVoice? bundled;

  /// The device's voice locale for the exact variety, when it has one (with the server's voice: its fallback).
  final String? locale;
  final ServerVoice? server;
  final SpeechService speech;

  final Map<String, String?> references;
  String? _reference(String? id) => references.containsKey(id) ? references[id] : id;

  bool get available => source != LineVoiceSource.none;

  /// Whether the course's lines are read by an AI voice here (bundled clips, or the server's voice).
  bool get ai => bundled != null || source == LineVoiceSource.server;

  /// Whether [expressionId] is read by an AI voice (its bundled clip, or the server's voice).
  bool aiFor(String? expressionId) =>
      (bundled?.has(_reference(expressionId)) ?? false) || (source == LineVoiceSource.server && _reference(expressionId) != null);

  /// Safe while rendering visible choices. Respect speaker overrides, and
  /// never make paid synthesis requests from a build method.
  void prepareRecording(String? expressionId) => bundled?.prepare(_reference(expressionId));

  /// Audio lessons can also prepare an approved server clip.
  void prepare(String? expressionId, {bool slow = false}) {
    expressionId = _reference(expressionId);
    if (bundled?.has(expressionId) ?? false) return bundled!.prepare(expressionId);
    if (source == LineVoiceSource.server && expressionId != null) unawaited(server!.clip(expressionId));
  }

  /// Whether [expressionId] (or, without one, [text]) can be said: the server says approved lines only.
  bool canSay({String? expressionId}) {
    if (expressionId != null && _reference(expressionId) == null) return false;
    expressionId = _reference(expressionId);
    return (bundled?.has(expressionId) ?? false) ||
        switch (source) {
          LineVoiceSource.device => true,
          LineVoiceSource.server => expressionId != null,
          LineVoiceSource.bundled || LineVoiceSource.none => false,
        };
  }

  /// Says a line: the approved line [expressionId] with the server's AI voice, else [text] with the device voice
  /// (also when the server has no clip for it).
  Future<void> say({required String text, String? expressionId, bool slow = false, Future<void> Function()? onFailure}) async {
    if (expressionId != null && _reference(expressionId) == null) return;
    expressionId = _reference(expressionId);
    final token = speech.generation;
    Future<void> recover() => onFailure?.call() ?? speech.recover(text, locale, slow: slow);
    final recorded = bundled?.has(expressionId) == true;
    if (recorded && await bundled!.speak(expressionId!, slow: slow)) return;
    if (token != speech.generation) return;
    switch (source) {
      case LineVoiceSource.device:
        await speech.speak(text, locale: locale!, slow: slow);
      case LineVoiceSource.server:
        final said = expressionId != null && await server!.speak(expressionId, slow: slow);
        if (!said && token == speech.generation) await recover();
      case LineVoiceSource.bundled || LineVoiceSource.none:
        if (recorded) await recover();
    }
  }
}

/// Offer the course's recordings or the server's approved lines. Use an exact
/// device voice only as recovery after an advertised clip failed to play.
/// Never substitute a different regional variety or a blocked speaker form.
final lineVoiceProvider = FutureProvider.autoDispose.family<LineVoice, String?>((ref, locale) async {
  final speech = ref.watch(speechServiceProvider);
  final server = ref.watch(serverVoiceProvider);
  final bundled = ref.watch(bundledVoiceProvider);
  final references = ref.watch(appStateProvider.select((s) => s.content.speakerReferences));
  if (server != null) {
    return LineVoice(locale: locale, references: references, source: LineVoiceSource.server, server: server, bundled: bundled, speech: speech);
  }
  if (bundled != null) return LineVoice(locale: locale, references: references, source: LineVoiceSource.bundled, bundled: bundled, speech: speech);
  return LineVoice(references: references, source: LineVoiceSource.none, speech: speech);
});

/// The voice for lines as far as it is known right now: [lineVoiceProvider]'s once the device has answered about its
/// own voices (a browser can take a moment), and until then the bundled clips alone, which need nothing from the
/// device. For what cannot wait: an exercise asked by ear is built, and said, as soon as its screen opens.
final lineVoiceNowProvider = Provider.autoDispose.family<LineVoice?, String?>((ref, locale) {
  final resolved = ref.watch(lineVoiceProvider(locale)).asData?.value;
  if (resolved != null) return resolved;
  final bundled = ref.watch(bundledVoiceProvider);
  final references = ref.watch(appStateProvider.select((s) => s.content.speakerReferences));
  return bundled == null
      ? null
      : LineVoice(locale: locale, references: references, source: LineVoiceSource.bundled, bundled: bundled, speech: ref.watch(speechServiceProvider));
});
