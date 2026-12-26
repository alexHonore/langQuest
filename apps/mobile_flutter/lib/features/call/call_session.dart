import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/audio/take_recorder.dart';
import '../../core/audio/wav.dart';
import '../../core/backend/api_client.dart';
import '../../core/backend/curriculum_ids.dart';
import '../../core/backend/server_course.dart';
import '../../core/learning/learner_brief.dart';

enum CallPhase {
  /// Not started: the learner taps Call (the session costs model calls, so it never starts by itself).
  idle,

  /// Creating the session; the character's opening line is being written and voiced.
  connecting,
  active,

  /// Hanging up: the server evaluates the conversation.
  ending,
  ended,

  /// The call could not start or went away ([CallSession.failure] says why).
  failed,
}

/// Why a call failed.
enum CallFailure {
  /// The server has no conversation for this course or mission yet (422/501 `unsupported`, 404).
  unavailable,

  /// The network or the server is down; trying again may work.
  network,

  /// The session expired or was ended elsewhere (412).
  ended,

  /// LangQuest's AI rests on this account until [CallSession.restsUntil] (its AI use this month reached the monthly
  /// cap): no new call before then.
  resting,
}

/// Something to tell the learner about the last turn (shown briefly, never blocking).
enum CallNotice {
  /// The learner released before there was enough audio to send.
  tooShort,

  /// The browser cancelled an active hold or the audio track stopped.
  interrupted,

  /// The recorder could not open or finish the file.
  recordingFailed,

  /// The take held no speech: nothing was sent to the character.
  noSpeech,

  /// The turn did not go through.
  turnFailed,
}

@immutable
class CallCharacter {
  const CallCharacter({required this.id, required this.name, required this.role});

  /// `characters.id`: the UUIDv5 of the art roster id (`call_art.dart`).
  final String id;
  final String name;
  final String role;
}

/// One line of the conversation.
class CallLine {
  CallLine.character({required this.id, required this.text, this.transliteration, this.gloss, this.expression = 'talking', this.audioUrl, this.respondsTo})
    : fromLearner = false,
      pending = false,
      viaVoice = false;

  CallLine.learner({required this.id, this.text, this.pending = false, this.viaVoice = false})
    : fromLearner = true,
      transliteration = null,
      gloss = null,
      expression = 'neutral',
      audioUrl = null,
      respondsTo = null;

  final String id;
  final bool fromLearner;

  /// The learner's line as the server heard it (null while it is being heard).
  String? text;

  /// Waiting for the server (the learner's take is being heard).
  bool pending;

  /// The learner spoke (rather than typed).
  final bool viaVoice;
  final String? transliteration;

  /// The line in the learner's instruction language, when the server wrote one (or was asked for it: Translate).
  String? gloss;

  /// The learner asked to see this line's translation.
  bool translationShown = false;

  /// The character's stage direction (`greeting`, `confusion`, `friendly_success`…): the portrait shows it.
  final String expression;

  /// The line's synthesized audio (`data:` URL), when the session speaks. A reply that comes text first has none
  /// yet: it is set when its voice arrives ([voice]).
  String? audioUrl;

  /// The help the line answers (`hint`, `slower`, `translate`…), if any.
  final String? respondsTo;

  Completer<String?>? _voice;

  /// The line is shown and its voice is still on its way.
  bool get voicePending => _voice != null && !_voice!.isCompleted;

  /// The line's audio once it is known: [audioUrl], or null when the line has none.
  Future<String?> get voice => _voice?.future ?? Future.value(audioUrl);

  void _expectVoice() => _voice = Completer<String?>();

  /// The awaited voice came ([url]) or will not come (null). False when nothing was awaited.
  bool _voiceArrived(String? url) {
    final waiting = _voice;
    if (waiting == null || waiting.isCompleted) return false;
    audioUrl = url;
    waiting.complete(url);
    return true;
  }
}

class CallObjective {
  CallObjective({required this.id, required this.description});

  final String id;
  final String description;

  /// The character believes it was just met; the evaluator confirms at the end.
  bool tentative = false;

  /// The server counts it as met.
  bool done = false;
}

@immutable
class CallCorrection {
  const CallCorrection({required this.said, required this.better, required this.why});

  final String said;
  final String better;

  /// In the learner's instruction language.
  final String why;
}

/// What the server made of the conversation when it ended.
@immutable
class CallSummary {
  const CallSummary({
    required this.objectivesMet,
    required this.corrections,
    required this.summary,
    required this.xp,
    required this.reviews,
    required this.evaluated,
  });

  final List<String> objectivesMet;
  final List<CallCorrection> corrections;
  final String summary;
  final int xp;
  final int reviews;

  /// False when no evaluator ran (provider unavailable): nothing is claimed about the learner then.
  final bool evaluated;
}

/// One live conversation with a course character through the API (`/v1/ai/conversation/*`): session, turns, end.
/// The screen plays the character's audio and records the learner; this holds the conversation and talks to the
/// server. Turns are replay-safe: a retry reuses its `clientTurnId`, so the server never answers twice.
class CallSession extends ChangeNotifier {
  CallSession({
    required this.api,
    required this.course,
    this.missionId,
    this.characterId,
    this.scope,
    this.brief,
    required this.voice,
    this.earlyLine = true,
    String Function()? newId,
    DateTime Function()? now,
  }) : _newId = newId ?? randomUuid,
       _now = now ?? DateTime.now;

  final LangQuestApi api;
  final ServerCourse course;

  /// The server mission the call practises (its objectives and scene); null for a free conversation.
  final String? missionId;

  /// The character called (`characters.id`); null lets the server pick the mission's.
  final String? characterId;
  final Map<String, Object?>? scope;

  /// The course lines this learner already says, by id: sent with the opening and with each turn, so the character
  /// builds on them and a hint offers one of them. The server keeps none of it.
  final LearnerBrief? brief;

  /// Spoken (push to talk, the character's voice) or written only.
  final bool voice;

  /// Show the character's line as soon as the server has it, before the rest of its reply (the Latin letters, the
  /// translation, the goals): on unless the learner reads the line in Latin letters, which come with the rest.
  final bool earlyLine;
  final String Function() _newId;
  final DateTime Function() _now;

  CallPhase phase = CallPhase.idle;
  CallFailure? failure;

  /// With [CallFailure.resting]: when LangQuest's AI is back on this account.
  DateTime? restsUntil;
  CallCharacter? character;
  final objectives = <CallObjective>[];
  final lines = <CallLine>[];

  /// The character is answering.
  bool thinking = false;
  CallNotice? notice;
  DateTime? connectedAt;
  CallSummary? summary;

  String? _sessionId;
  int _lastSeq = 0;
  int _turnCount = 0;
  String? _lastCharacterTurnId;
  bool _characterEnded = false;
  bool _disposed = false;

  /// The server's id of the conversation (null before it picks up).
  String? get sessionId => _sessionId;

  /// The learner's lines the server heard.
  int get learnerTurns => lines.where((l) => l.fromLearner && !l.pending && l.text != null).length;

  /// The character's latest line.
  CallLine? get lastCharacterLine {
    for (final line in lines.reversed) {
      if (!line.fromLearner) return line;
    }
    return null;
  }

  /// The character said goodbye: the call can end.
  bool get characterEnded => _characterEnded;

  bool get allObjectivesMet => objectives.isNotEmpty && objectives.every((o) => o.done || o.tentative);

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Calls: the session and the character's opening line (returned, to be played).
  Future<CallLine?> start() async {
    if (phase == CallPhase.connecting || phase == CallPhase.active) return null;
    phase = CallPhase.connecting;
    failure = null;
    restsUntil = null;
    _changed();
    final Map<String, Object?> data;
    try {
      data = await api.startConversation(
        enrollmentId: course.enrollmentId,
        clientSessionId: _newId(),
        missionId: missionId,
        characterId: characterId,
        scope: scope,
        learnerPhrases: brief?.phrases,
        voice: voice,
      );
    } on ApiException catch (e) {
      phase = CallPhase.failed;
      restsUntil = e.aiRestsUntil;
      if (restsUntil != null) {
        failure = CallFailure.resting;
      } else {
        // 501 `capability_unsupported` says the course has no conversation yet: not something a retry fixes.
        failure = e.isTransient && e.code != 'capability_unsupported' ? CallFailure.network : CallFailure.unavailable;
      }
      _changed();
      return null;
    }
    final session = _map(data['session']);
    _sessionId = session['sessionId'] as String?;
    _readState(session);
    final who = _map(data['character']);
    character = CallCharacter(id: '${who['id']}', name: '${who['name'] ?? ''}', role: '${who['role'] ?? ''}');
    objectives
      ..clear()
      ..addAll([
        for (final o in (data['objectives'] as List? ?? const []))
          if (o is Map) CallObjective(id: '${o['id']}', description: '${o['description'] ?? ''}'),
      ]);
    if (_sessionId == null) {
      phase = CallPhase.failed;
      failure = CallFailure.unavailable;
      _changed();
      return null;
    }
    phase = CallPhase.active;
    connectedAt = _now();
    final opening = data['openingTurn'] is Map ? _characterLine(_map(data['openingTurn'])) : null;
    if (opening != null) lines.add(opening);
    _changed();
    return opening;
  }

  /// The learner's spoken turn; returns the character's reply (to be played), or null.
  Future<CallLine?> sendTake(RecordedTake take, {bool bargeIn = false}) async {
    if (!_canTurn) return null;
    final encodingOk = apiEncodingFor(take.mimeType) != null;
    final bytes = encodingOk ? await take.bytes() : null;
    if (bytes == null || bytes.isEmpty) {
      notice = CallNotice.turnFailed;
      _changed();
      return null;
    }
    final mine = CallLine.learner(id: _newId(), pending: true, viaVoice: true);
    final ms = take.duration.inMilliseconds;
    return _turn(mine, {
      'input': {'kind': 'audio', 'assetId': _newId(), 'durationMs': ms, 'transcriptHint': null},
      'audio': {'base64': base64Encode(bytes), 'mime': take.mimeType, 'durationMs': ms},
      'recording': {'peakLevelDb': take.peakLevelDb},
      'bargeIn': bargeIn,
    });
  }

  /// The learner's written turn.
  Future<CallLine?> sendText(String text) async {
    final trimmed = text.trim();
    if (!_canTurn || trimmed.isEmpty) return null;
    return _turn(CallLine.learner(id: _newId(), text: trimmed), {
      'input': {'kind': 'text', 'text': trimmed},
    });
  }

  /// Translate: the character's last line in the learner's language, under that line. The server's gloss when it wrote
  /// one (nothing asked); otherwise the server is asked once (`translate`) and its answer is attached to the line
  /// rather than added as a new one (the line is not said again). False when there is nothing to translate.
  Future<bool> translateLast() async {
    final last = lastCharacterLine;
    if (last == null) return false;
    if (last.gloss != null) {
      last.translationShown = !last.translationShown;
      _changed();
      return true;
    }
    if (!_canTurn) return false;
    // The answer is only read (its translation goes under the line): no voice is made for it.
    final reply = await _turn(null, {
      'input': {'kind': 'command', 'command': 'translate'},
      'voice': false,
    }, addReply: false);
    final gloss = reply?.gloss;
    if (gloss == null) return false;
    last
      ..gloss = gloss
      ..translationShown = true;
    _changed();
    return true;
  }

  /// Asks the character for help (`hint`, `repeat`, `slower`, `translate`, `example`, `meaning`, `skip`).
  Future<CallLine?> sendCommand(String command) async {
    if (!_canTurn) return null;
    return _turn(null, {
      'input': {'kind': 'command', 'command': command},
    });
  }

  bool get _canTurn => phase == CallPhase.active && !thinking && _sessionId != null;

  /// One turn. The future completes with the character's reply as soon as the whole reply is there: its voice can
  /// come after it, into the line ([CallLine.voice]). A reply that is only read ([addReply] false) is asked for in
  /// one piece.
  Future<CallLine?> _turn(CallLine? mine, Map<String, Object?> body, {bool addReply = true}) {
    thinking = true;
    notice = null;
    if (mine != null) lines.add(mine);
    _changed();
    final request = {
      'clientTurnId': _newId(),
      ...body,
      'clientState': {'state': 'listening', 'lastSeq': _lastSeq, 'lastCharacterTurnId': _lastCharacterTurnId},
      'learnerPhrases': ?brief?.phrases,
    };
    final answered = Completer<CallLine?>();
    unawaited(_follow(request, mine, addReply, answered));
    return answered.future;
  }

  /// Follows a turn's answer to its end: what was heard, the line, the whole reply ([answered]), its voice. A turn
  /// still in flight on the server (409) or a connection dropped before the reply came is asked again with the same
  /// `clientTurnId`, which the server answers with the one reply it made.
  Future<void> _follow(Map<String, Object?> request, CallLine? mine, bool addReply, Completer<CallLine?> answered) async {
    // The character's line, on screen before its whole reply.
    CallLine? early;
    CallLine? reply;
    void dropEarly() {
      if (early != null) lines.remove(early);
      early = null;
    }

    try {
      for (var attempt = 0; ; attempt++) {
        try {
          final steps = addReply
              ? api.conversationTurnEvents(_sessionId!, request)
              : Stream.fromFuture(api.conversationTurn(_sessionId!, request)).map((data) => TurnEvent('turn', data));
          await for (final step in steps) {
            switch (step.name) {
              case 'heard':
                final text = _map(step.data['learnerTranscript'])['text'];
                if (mine == null || answered.isCompleted || text is! String || text.trim().isEmpty) break;
                mine
                  ..text = text.trim()
                  ..pending = false;
                _changed();
              case 'line':
                final text = step.data['text'];
                if (!earlyLine || answered.isCompleted || text is! String || text.trim().isEmpty) break;
                final shown = CallLine.character(id: early?.id ?? _newId(), text: text.trim());
                final at = early == null ? -1 : lines.indexOf(early!);
                if (at < 0) {
                  lines.add(shown);
                } else {
                  lines[at] = shown;
                }
                early = shown;
                _changed();
              case 'turn':
                if (answered.isCompleted) break;
                reply = _settle(step.data, mine, addReply, early);
                early = null;
                answered.complete(reply);
              case 'audio':
                final url = _audioUrl(_map(step.data['audio']));
                if (reply?._voiceArrived(url) ?? false) _changed();
            }
          }
          break;
        } on ApiException catch (e) {
          // The reply is there: only its voice was lost.
          if (answered.isCompleted) break;
          final inFlight = e.code == 'turn_in_progress' && attempt < 4;
          final dropped = e.status == 0 && attempt < 1;
          if (!inFlight && !dropped) rethrow;
          final wait = (e.details['retryAfterSeconds'] as num?)?.toInt() ?? 2;
          await Future<void>.delayed(Duration(seconds: wait.clamp(1, 10)));
        }
      }
      if (!answered.isCompleted) throw ApiException(0, 'network', 'the answer held no reply');
    } on ApiException catch (e) {
      dropEarly();
      if (mine != null) lines.remove(mine);
      thinking = false;
      if (scope?['kind'] == 'moscow' && e.aiRestsUntil != null) {
        restsUntil = e.aiRestsUntil;
        phase = CallPhase.failed;
        failure = CallFailure.resting;
      } else if (e.status == 412) {
        phase = CallPhase.failed;
        failure = CallFailure.ended;
      } else {
        notice = CallNotice.turnFailed;
      }
      _changed();
      answered.complete(null);
    } catch (error, stack) {
      // Anything else is the caller's to see, as when the turn was one request: its future never stays open.
      if (answered.isCompleted) rethrow;
      dropEarly();
      answered.completeError(error, stack);
    } finally {
      // The answer ended without a voice for this line: it stays a written one.
      if (reply?._voiceArrived(null) ?? false) _changed();
    }
  }

  /// The whole reply of a turn: the session's state, what was heard, the goals, the character's line (which takes
  /// the place of the [early] one). Null when the character did not answer.
  CallLine? _settle(Map<String, Object?> data, CallLine? mine, bool addReply, CallLine? early) {
    thinking = false;
    _readState(_map(data['session']));
    final speech = _map(data['speech']);
    if (speech['speechDetected'] == false) {
      // Nothing was heard: no learner line, no reply, nothing sent to the character.
      if (early != null) lines.remove(early);
      if (mine != null) lines.remove(mine);
      notice = CallNotice.noSpeech;
      _changed();
      return null;
    }
    final heard = _map(data['learnerTranscript'])['text'];
    if (mine != null) {
      mine
        ..text = heard is String && heard.trim().isNotEmpty ? heard.trim() : mine.text
        ..pending = false;
      if (mine.text == null) lines.remove(mine);
    }
    _markObjectives(data['objectivesCompleted'], done: true);
    final turn = data['characterTurn'] is Map ? _map(data['characterTurn']) : null;
    // The early line keeps its place and its id: the screen goes on with the same bubble.
    final reply = turn == null ? null : _characterLine(turn, id: early?.id);
    final at = early == null ? -1 : lines.indexOf(early);
    if (reply != null && addReply) {
      if (at < 0) {
        lines.add(reply);
      } else {
        lines[at] = reply;
      }
      // Text first: the voice of a spoken reply follows, unless the answer ends without one.
      if (voice && reply.audioUrl == null && data['replayed'] != true) reply._expectVoice();
    } else if (at >= 0) {
      lines.removeAt(at);
    }
    _changed();
    return reply;
  }

  /// Hangs up; the server's evaluation of the conversation becomes [summary].
  Future<void> hangUp() async {
    final id = _sessionId;
    if (phase != CallPhase.active || id == null) {
      if (phase == CallPhase.connecting || phase == CallPhase.idle || phase == CallPhase.failed) {
        phase = CallPhase.ended;
        _changed();
      }
      return;
    }
    phase = CallPhase.ending;
    _changed();
    try {
      final data = await api.endConversation(
        id,
        reason: _characterEnded || allObjectivesMet ? 'completed' : 'learner_ended',
        lastSeq: _lastSeq,
        turnCount: _turnCount,
        clientEventId: _newId(),
      );
      final evaluation = _map(data['evaluation']);
      final met = [for (final o in (evaluation['objectivesCompleted'] as List? ?? const [])) '$o'];
      _markObjectives(met, done: true);
      summary = CallSummary(
        objectivesMet: met,
        corrections: [
          for (final c in (evaluation['priorityCorrections'] as List? ?? const []))
            if (c is Map) CallCorrection(said: '${c['learnerUtterance'] ?? ''}', better: '${c['suggestedUtterance'] ?? ''}', why: '${c['explanation'] ?? ''}'),
        ],
        summary: '${data['summary'] ?? evaluation['summary'] ?? ''}'.trim(),
        xp: (data['xpAwarded'] as num?)?.toInt() ?? 0,
        reviews: (data['scheduledReviews'] as List?)?.length ?? 0,
        evaluated: evaluation['confidence'] != null,
      );
    } on ApiException {
      // The call is over either way; without the server's evaluation nothing is claimed.
      summary = null;
    }
    phase = CallPhase.ended;
    _changed();
  }

  /// Leaving without hanging up: the server is told, without waiting for its evaluation.
  void abandon() {
    final id = _sessionId;
    if (phase != CallPhase.active || id == null) return;
    phase = CallPhase.ended;
    unawaited(api.endConversation(id, reason: 'abandoned', lastSeq: _lastSeq, turnCount: _turnCount, clientEventId: _newId()).then((_) {}, onError: (_) {}));
  }

  void clearNotice() {
    if (notice == null) return;
    notice = null;
    _changed();
  }

  void _readState(Map<String, Object?> session) {
    _lastSeq = (session['lastSeq'] as num?)?.toInt() ?? _lastSeq;
    _turnCount = (session['turnCount'] as num?)?.toInt() ?? _turnCount;
    _lastCharacterTurnId = session['lastCharacterTurnId'] as String? ?? _lastCharacterTurnId;
    _markObjectives(session['objectivesCompleted'], done: true);
  }

  void _markObjectives(Object? ids, {required bool done}) {
    if (ids is! List) return;
    for (final o in objectives) {
      if (!ids.contains(o.id)) continue;
      if (done) {
        o.done = true;
      } else {
        o.tentative = true;
      }
    }
  }

  CallLine? _characterLine(Map<String, Object?> turn, {String? id}) {
    final text = turn['text'];
    if (text is! String || text.trim().isEmpty) return null;
    _markObjectives(turn['tentativeObjectiveIds'], done: false);
    if (turn['endsConversation'] == true) _characterEnded = true;
    String? optional(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return CallLine.character(
      id: id ?? '${turn['turnId'] ?? _newId()}',
      text: text.trim(),
      transliteration: optional(turn['transliteration']),
      gloss: optional(turn['sourceGloss']),
      expression: optional(turn['expression']) ?? 'talking',
      audioUrl: _audioUrl(_map(turn['audio'])),
      respondsTo: optional(turn['respondsToCommand']),
    );
  }

  /// What the player can play of a turn's `audio` (null: none, or a session that does not speak).
  String? _audioUrl(Map<String, Object?> audio) {
    // A `data:audio/wav` URL holding raw PCM (Darija's voice) gets its WAV header, or the browser plays nothing.
    final url = audio['url'] is String ? playableTurnAudio(audio['url'] as String, durationMs: (audio['durationMs'] as num?)?.toInt()) : null;
    return voice && url is String && url.isNotEmpty ? url : null;
  }

  static Map<String, Object?> _map(Object? v) => v is Map ? v.cast<String, Object?>() : const {};

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
