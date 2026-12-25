import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../platform/mobile.dart';

/// An answer of the API that is not `{ok: true}`: [status] is the HTTP status, [code] the API's error code
/// (`conflict`, `validation_failed`, `unauthorized`, `provider_unavailable`…).
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details = const {}]);

  final int status;
  final String code;
  final String message;

  /// The error's `details` (for instance `retryAfterSeconds` of a turn still in progress).
  final Map<String, Object?> details;

  /// Worth retrying later (network trouble, rate limit, server down) rather than a request the server refuses.
  bool get isTransient => status == 0 || status == 408 || status == 429 || status >= 500;

  /// When LangQuest's AI rests on this account (its AI use this month reached the monthly cap: `rate_limited` with
  /// `details.reason` `ai_monthly_rest`): when it is back, the 1st of next month. Null for any other error.
  DateTime? get aiRestsUntil {
    if (code != 'rate_limited' || details['reason'] != 'ai_monthly_rest') return null;
    return DateTime.tryParse('${details['resumesAt']}');
  }

  @override
  String toString() => 'ApiException($status $code: $message)';
}

/// One step of a conversation turn answered text first ([LangQuestApi.conversationTurnEvents]).
@immutable
class TurnEvent {
  const TurnEvent(this.name, [this.data = const {}]);

  /// `heard`, `line`, `turn`, `audio` or `done`.
  final String name;
  final Map<String, Object?> data;
}

/// The learner routes of the LangQuest API Worker (`apps/api`, contracts in `packages/contracts`) this app uses.
/// Every answer is `{ok: true, data}` or `{ok: false, error: {code, message}}`; the learner's Supabase access token
/// goes in `Authorization: Bearer`.
class LangQuestApi {
  LangQuestApi({required this.baseUrl, required this.accessToken, this.installationId, http.Client? client}) : _client = client ?? http.Client();

  final String baseUrl;
  final Future<String?> Function() accessToken;
  final String? installationId;
  final http.Client _client;

  static String get _platform => kIsWeb ? 'flutter-web' : 'flutter-${defaultTargetPlatform.name}';

  /// Whether the API is up and configured (`/healthz` answers 503 until the Worker has its secrets).
  Future<bool> isHealthy() async {
    try {
      final res = await _client.get(Uri.parse('$baseUrl/healthz')).timeout(const Duration(seconds: 8));
      return res.statusCode == 200 && (jsonDecode(res.body) as Map)['ok'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, Object?>> me() async => _object(await _send('GET', '/v1/me'));

  /// `GET /v1/me/skills?enrollmentId=` — the server's mastery estimate of each skill it has evidence for, from speech
  /// checks, missions and calls. Follows the cursor (pages of 200) so every skill comes back.
  Future<List<Map<String, Object?>>> skills(String enrollmentId) async {
    final items = <Map<String, Object?>>[];
    String? cursor;
    do {
      final page = _object(
        await _send('GET', '/v1/me/skills?enrollmentId=$enrollmentId&limit=200${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}'),
      );
      for (final i in (page['items'] as List? ?? const [])) {
        if (i is Map) items.add(i.cast<String, Object?>());
      }
      cursor = page['nextCursor'] as String?;
    } while (cursor != null && items.length < 1000);
    return items;
  }

  /// `GET /v1/courses?source=` (public): every track with what the server offers it from that instruction language —
  /// characters, published audio lessons, and its speech capabilities (recognition, synthesis, conversation, scoring).
  Future<List<Map<String, Object?>>> courses(String source) async {
    final data = _object(await _send('GET', '/v1/courses?source=$source'));
    return [
      for (final c in (data['courses'] as List? ?? const []))
        if (c is Map) c.cast<String, Object?>(),
    ];
  }

  /// `POST /v1/tester/unlock` (public): the shared tester passcode. `status` is `unlocked` (with a new tester account's
  /// `refreshToken`), `wrong` (`attemptsLeft`) or `locked` (`retryAt`); `capability_unsupported` when the server has no
  /// passcode set.
  Future<Map<String, Object?>> testerUnlock(String passcode, {required String uiLocale}) async =>
      _object(await _send('POST', '/v1/tester/unlock', {'passcode': passcode, 'uiLocale': uiLocale}));

  /// `POST /v1/me/enrollments` — 409 `conflict` when the track already has an active enrollment. [level]: the level
  /// the learner chose for the course, in the server's words (`serverLevel`); the server's default is a beginner.
  Future<Map<String, Object?>> createEnrollment(String trackId, String source, {String? level}) async =>
      _object(await _send('POST', '/v1/me/enrollments', {'courseTrackId': trackId, 'sourceLanguageCode': source, 'learnerLevel': ?level}));

  /// `PATCH /v1/me/enrollments/:id` — the learner's level on a course: calls pitch the character's language at it.
  Future<void> setEnrollmentLevel(String enrollmentId, String level) async {
    await _send('PATCH', '/v1/me/enrollments/$enrollmentId', {'learnerLevel': level});
  }

  Future<Map<String, Object?>> missionDetail(String missionId, {required String source, required String enrollmentId}) async =>
      _object(await _send('GET', '/v1/missions/$missionId?source=$source&enrollmentId=$enrollmentId'));

  /// `POST /v1/missions/:id/attempts` — idempotent on [clientAttemptId]; returns the server attempt id.
  Future<String> startAttempt(
    String missionId, {
    required String enrollmentId,
    required String clientAttemptId,
    required int missionRevision,
    required DateTime startedAt,
  }) async {
    final data = _object(
      await _send('POST', '/v1/missions/$missionId/attempts', {
        'enrollmentId': enrollmentId,
        'clientAttemptId': clientAttemptId,
        'missionRevision': missionRevision,
        'startedAt': startedAt.toUtc().toIso8601String(),
      }),
    );
    return data['attemptId'] as String;
  }

  /// `POST /v1/missions/:id/evaluate`. Step outcomes are claims: the server credits XP and review cards only for
  /// steps it holds evidence for; without it the mission completes for navigation (the path) only.
  Future<Map<String, Object?>> evaluate(
    String missionId, {
    required String attemptId,
    required String enrollmentId,
    required DateTime completedAt,
    required String clientEventId,
    required List<Map<String, Object?>> stepResults,
  }) async => _object(
    await _send('POST', '/v1/missions/$missionId/evaluate', {
      'attemptId': attemptId,
      'enrollmentId': enrollmentId,
      'completedAt': completedAt.toUtc().toIso8601String(),
      'clientEventId': clientEventId,
      'stepResults': stepResults,
    }),
  );

  /// Recognize a short exercise with no published expression id. Leave out
  /// expectedText so a guess is never prompted with the answer.
  Future<Map<String, Object?>> transcribeTake({
    required String enrollmentId,
    required String targetVarietyId,
    required String audioBase64,
    required String encoding,
    required String clientRequestId,
    bool moscow = false,
    double? peakLevelDb,
  }) async => _object(
    await _send('POST', moscow ? '/v1/speech/transcribe?game=moscow' : '/v1/speech/transcribe', {
      'enrollmentId': enrollmentId,
      'targetVarietyId': targetVarietyId,
      'audio': {'source': 'inline', 'base64': audioBase64, 'encoding': encoding, 'sampleRateHz': null},
      'clientRequestId': clientRequestId,
      'recording': {'peakLevelDb': peakLevelDb},
    }, aiTimeout),
  );

  /// `POST /v1/speech/pronunciation-assess` — did the take say [expressionId] (a published expression of the
  /// enrollment's variety)? With [scenarioId] = the mission's id, the server's grading row is evidence for that
  /// mission's speaking steps. A take without speech answers `no_speech_detected` and is never judged.
  Future<Map<String, Object?>> assessSpeech({
    required String enrollmentId,
    required String targetVarietyId,
    required String expressionId,
    required String audioBase64,
    required String encoding,
    required String clientRequestId,
    String? scenarioId,
    double? peakLevelDb,
  }) async => _object(
    await _send('POST', '/v1/speech/pronunciation-assess', {
      'enrollmentId': enrollmentId,
      'targetVarietyId': targetVarietyId,
      'expressionId': expressionId,
      'audio': {'source': 'inline', 'base64': audioBase64, 'encoding': encoding, 'sampleRateHz': null},
      'clientRequestId': clientRequestId,
      'scenarioId': ?scenarioId,
      'recording': {'peakLevelDb': peakLevelDb},
    }, aiTimeout),
  );

  /// `POST /v1/speech/pronunciation-report` — a mission's AI pronunciation report: every take (WAV, base64) of its
  /// phrases ([takes], server ids) listened to in one model call. Never an acoustic score; not counted as mastery.
  Future<Map<String, Object?>> pronunciationReport({
    required String enrollmentId,
    required String targetVarietyId,
    String? missionId,
    required List<({String expressionId, String wavBase64, double? peakLevelDb})> takes,
    required String clientRequestId,
  }) async => _object(
    await _send('POST', '/v1/speech/pronunciation-report', {
      'enrollmentId': enrollmentId,
      'targetVarietyId': targetVarietyId,
      'missionId': ?missionId,
      'takes': [
        for (final take in takes)
          {
            'expressionId': take.expressionId,
            'audio': {'source': 'inline', 'base64': take.wavBase64, 'encoding': 'wav', 'sampleRateHz': 16000},
            'recording': {'peakLevelDb': take.peakLevelDb},
          },
      ],
      'clientRequestId': clientRequestId,
    }, reportTimeout),
  );

  /// `POST /v1/speech/synthesize` — the server's synthetic voice for an approved line of the enrollment's variety
  /// ([expressionId], a server id). The audio comes inline (`base64`) or as a short-lived `url`.
  Future<Map<String, Object?>> synthesize({
    required String enrollmentId,
    required String targetVarietyId,
    required String expressionId,
    bool slow = false,
  }) async => _object(
    await _send('POST', '/v1/speech/synthesize', {
      'enrollmentId': enrollmentId,
      'targetVarietyId': targetVarietyId,
      'expressionId': expressionId,
      'speed': slow ? 'slow' : 'normal',
      'outputEncoding': 'mp3',
    }, aiTimeout),
  );

  /// `GET /v1/admin/models` (admin): the model routes in effect, the defaults, the router's models and the voices.
  Future<Map<String, Object?>> adminModels() async => _object(await _send('GET', '/v1/admin/models', null, aiTimeout));

  /// `PUT /v1/admin/models/:task/config` (admin): saves a task's route after its smoke tests pass.
  Future<Map<String, Object?>> adminModelConfig(String task, Map<String, Object?> body) async =>
      _object(await _send('PUT', '/v1/admin/models/$task/config', body, aiTimeout));

  /// `POST /v1/speech/narrate` — an exercise's instruction or context read aloud in the enrollment's instruction
  /// language (never target-language content: that is [synthesize], by approved expression id).
  Future<Map<String, Object?>> narrate({required String enrollmentId, required String text, bool slow = false}) async =>
      _object(await _send('POST', '/v1/speech/narrate', {'enrollmentId': enrollmentId, 'text': text, 'speed': slow ? 'slow' : 'normal'}, aiTimeout));

  /// `POST /v1/ai/conversation/session` — a live conversation with one of the course's characters, scoped to a
  /// mission (its objectives and scene). Idempotent on [clientSessionId]. The answer names the character, the
  /// objectives and the character's opening line (with its synthesized audio when the session speaks).
  Future<Map<String, Object?>> startConversation({
    required String enrollmentId,
    required String clientSessionId,
    String? missionId,
    String? characterId,
    Map<String, Object?>? scope,
    Map<String, Object>? learnerPhrases,
    required bool voice,
  }) async => _object(
    await _send('POST', '/v1/ai/conversation/session', {
      'enrollmentId': enrollmentId,
      'missionId': ?missionId,
      'characterId': ?characterId,
      'scope': ?scope,
      'learnerPhrases': ?learnerPhrases,
      'clientSessionId': clientSessionId,
      'mode': voice ? 'push_to_talk' : 'text_only',
      'inputEncoding': isNativeMobile ? 'wav' : 'webm_opus',
    }, aiTimeout),
  );

  /// `GET /v1/courses/:trackId/manifest?source=` — the course's published content as the server holds it: its
  /// `characters` (id, name, role: who can be called) and its chapters' missions (which can be called about).
  Future<Map<String, Object?>> courseManifest(String trackId, String source) async =>
      _object(await _send('GET', '/v1/courses/$trackId/manifest?source=$source'));

  /// The course's characters from its manifest ([courseManifest]).
  Future<List<Map<String, Object?>>> courseCharacters(String trackId, String source) async => manifestCharacters(await courseManifest(trackId, source));

  static List<Map<String, Object?>> manifestCharacters(Map<String, Object?> manifest) => [
    for (final c in (manifest['characters'] as List? ?? const []))
      if (c is Map) c.cast<String, Object?>(),
  ];

  /// The ids of the missions a manifest lists, or null when it lists no chapters (an older server: nothing known).
  static Set<String>? manifestMissionIds(Map<String, Object?> manifest) {
    final chapters = manifest['chapters'];
    if (chapters is! List || chapters.isEmpty) return null;
    return {
      for (final c in chapters)
        if (c is Map)
          for (final m in (c['missions'] as List? ?? const []))
            if (m is Map && m['id'] is String) m['id'] as String,
    };
  }

  /// `POST /v1/ai/conversation/:id/turn` — the learner's turn (audio, text or a command) and the character's reply.
  /// Idempotent on `clientTurnId`: a retry with the same id replays the reply; one still in flight answers 409
  /// `turn_in_progress` (retry the same id shortly).
  Future<Map<String, Object?>> conversationTurn(String sessionId, Map<String, Object?> body) async =>
      _object(await _send('POST', '/v1/ai/conversation/$sessionId/turn', body, aiTimeout));

  /// The same turn, asked for text first (`stream: true`): the steps of the answer as they arrive, so the character's
  /// line is on screen before its voice exists. `heard` (what the server understood of a spoken take), `line` (the
  /// character's line, as soon as it is written), `turn` (the whole answer of [conversationTurn], its voice still to
  /// come), `audio` (that voice, or `audio: null` when it could not be made), `done`.
  ///
  /// A server that answers in one piece gives `turn`, then `done`: an older server, and any turn settled without the
  /// character (a replay, a take without speech). Errors are thrown as [ApiException], whether the server refused the
  /// request or failed after it began to answer; an answer that stops before `done` is a network error (status 0).
  Stream<TurnEvent> conversationTurnEvents(String sessionId, Map<String, Object?> body) async* {
    final request = await _request('POST', '/v1/ai/conversation/$sessionId/turn', {...body, 'stream': true});
    final http.StreamedResponse res;
    try {
      res = await _client.send(request).timeout(aiTimeout);
    } catch (e) {
      throw ApiException(0, 'network', '$e');
    }
    if (!(res.headers['content-type'] ?? '').contains('text/event-stream')) {
      final http.Response whole;
      try {
        whole = await http.Response.fromStream(res).timeout(aiTimeout);
      } catch (e) {
        throw ApiException(0, 'network', '$e');
      }
      yield TurnEvent('turn', _object(_decode(whole)));
      yield const TurnEvent('done');
      return;
    }
    var ended = false;
    try {
      await for (final event in serverSentEvents(res.stream).timeout(turnEventGap)) {
        if (event.name == 'error') {
          final details = event.data['details'] is Map ? (event.data['details'] as Map).cast<String, Object?>() : const <String, Object?>{};
          throw ApiException((event.data['status'] as num?)?.toInt() ?? 500, '${event.data['code'] ?? 'internal'}', '${event.data['message'] ?? ''}', details);
        }
        yield event;
        if (event.name == 'done') {
          ended = true;
          break;
        }
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(0, 'network', '$e');
    }
    if (!ended) throw ApiException(0, 'network', 'the answer stopped before its end');
  }

  /// The events of a `text/event-stream` body: each one's name (`event:`) and JSON object (`data:`). Comment lines
  /// (a keep-alive) and events whose data is not a JSON object are skipped.
  @visibleForTesting
  static Stream<TurnEvent> serverSentEvents(Stream<List<int>> bytes) async* {
    String? name;
    final data = StringBuffer();
    await for (final line in bytes.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (data.isNotEmpty) {
          Object? json;
          try {
            json = jsonDecode(data.toString());
          } catch (_) {
            json = null;
          }
          if (json is Map) yield TurnEvent(name ?? 'message', json.cast<String, Object?>());
        }
        name = null;
        data.clear();
        continue;
      }
      if (line.startsWith(':')) continue;
      final colon = line.indexOf(':');
      final field = colon < 0 ? line : line.substring(0, colon);
      var value = colon < 0 ? '' : line.substring(colon + 1);
      if (value.startsWith(' ')) value = value.substring(1);
      if (field == 'event') {
        name = value;
      } else if (field == 'data') {
        if (data.isNotEmpty) data.write('\n');
        data.write(value);
      }
    }
  }

  /// `POST /v1/ai/conversation/:id/end` — hangs up: the server evaluates the conversation (objectives met, up to two
  /// corrections, a summary), awards XP and schedules reviews. Replaying an ended session shows its stored outcome.
  Future<Map<String, Object?>> endConversation(
    String sessionId, {
    required String reason,
    required int lastSeq,
    required int turnCount,
    required String clientEventId,
  }) async => _object(
    await _send('POST', '/v1/ai/conversation/$sessionId/end', {
      'reason': reason,
      'clientState': {'lastSeq': lastSeq, 'turnCount': turnCount},
      'clientEventId': clientEventId,
    }, aiTimeout),
  );

  /// `GET /v1/me/export` — the portable JSON bundle of everything the account holds (§11).
  Future<Map<String, Object?>> exportData() async => _object(await _send('GET', '/v1/me/export'));

  /// `DELETE /v1/me` — deletes the account on the server (`deleted`, or `scheduled` when the policy defers it).
  /// The literal confirmation is the API's own guard against accidental calls.
  Future<Map<String, Object?>> deleteAccount() async => _object(await _send('DELETE', '/v1/me', {'confirmation': 'DELETE', 'deleteOptInRecordings': true}));

  /// The AI routes (speech recognition, the character, synthesis) answer in a few seconds, at worst in the server's
  /// own budget; the other routes in well under a second.
  static const aiTimeout = Duration(seconds: 45);

  /// A mission's report listens to all its takes in one call: longer than one take.
  static const reportTimeout = Duration(seconds: 70);

  /// The longest silence inside a turn answered text first, between two of its steps (the voice is the slow one).
  static const turnEventGap = Duration(seconds: 40);

  Future<http.Request> _request(String method, String path, Map<String, Object?>? body) async {
    final token = await accessToken();
    final request = http.Request(method, Uri.parse('$baseUrl$path'))
      ..headers.addAll({
        if (token != null) 'Authorization': 'Bearer $token',
        if (body != null) 'Content-Type': 'application/json',
        'X-Client-Platform': _platform,
        if (token != null && installationId != null) 'X-Installation-Id': installationId!,
      });
    if (body != null) request.body = jsonEncode(body);
    return request;
  }

  Future<Object?> _send(String method, String path, [Map<String, Object?>? body, Duration timeout = const Duration(seconds: 20)]) async {
    final request = await _request(method, path, body);
    http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(request).timeout(timeout));
    } catch (e) {
      throw ApiException(0, 'network', '$e');
    }
    return _decode(res);
  }

  /// The `data` of an answer in the API's envelope, or its error as an [ApiException].
  static Object? _decode(http.Response res) {
    Object? json;
    try {
      json = jsonDecode(res.body);
    } catch (_) {
      throw ApiException(res.statusCode, 'invalid_response', 'not JSON (HTTP ${res.statusCode})');
    }
    if (json is Map && json['ok'] == true) return json['data'];
    final error = json is Map && json['error'] is Map ? json['error'] as Map : const {};
    final details = error['details'] is Map ? (error['details'] as Map).cast<String, Object?>() : const <String, Object?>{};
    throw ApiException(res.statusCode, '${error['code'] ?? 'http_${res.statusCode}'}', '${error['message'] ?? ''}', details);
  }

  static Map<String, Object?> _object(Object? data) => data is Map ? data.cast<String, Object?>() : const {};
}
