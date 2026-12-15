/// One AI pronunciation report per mission (owner's cost rule of 2026-12-11): during the mission each take is only
/// checked for meaning (cheap); the takes are kept here, in memory, and listened to together once, at the end of the
/// mission (`POST /v1/speech/pronunciation-report`, one model call). The report says what went well and what to rework,
/// with a tip per phrase. Like the per-take feedback before it, it is a listening model's estimate: never an acoustic
/// score, never progress or mastery (ADR-006).
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_state.dart';
import '../services/learner_store.dart';
import 'account.dart';
import 'ai_rest.dart';
import 'api_client.dart';
import 'curriculum_ids.dart';
import 'pronunciation_coach.dart';
import 'server_course.dart';

/// Which report a take is kept for.
enum TakeReport {
  /// Its mission's report, made once the mission is completed.
  mission,

  /// The report of a focused redo (the phrases a mission's report said to rework), made at the end of the redo.
  redo,

  /// None: the take is only checked for meaning.
  none,
}

/// The key of [missionKey]'s report (or its redo's) and of the takes kept for it.
String reportKeyOf(String missionKey, {bool redo = false}) => redo ? '$missionKey#redo' : missionKey;

/// A take kept for its mission's report: the WAV a listening model hears, and how loud it was.
@immutable
class KeptTake {
  const KeptTake({required this.phraseId, required this.referenceId, required this.wav, required this.peakLevelDb, required this.at});

  /// The bundle's id of the phrase on screen (`<chapter>:<mission>:<expression>`).
  final String phraseId;

  /// The bundle's id of the phrase the server knows (the same, or the published line it repeats).
  final String referenceId;
  final Uint8List wav;
  final double? peakLevelDb;
  final DateTime at;
}

/// The takes of each report not yet made (a mission's, or its redo's: [reportKeyOf]), kept in memory only (never stored
/// on the device): the latest take with speech of each phrase, at most [maxPerMission] phrases, for the [maxMissions]
/// reports last practised for.
class MissionTakes extends Notifier<Map<String, Map<String, KeptTake>>> {
  static const maxPerMission = 12;
  static const maxMissions = 3;

  @override
  Map<String, Map<String, KeptTake>> build() => {};

  /// Keeps [take] for the report [key], replacing an earlier take of the same phrase.
  void keep(String key, KeptTake take) {
    final takes = {...?state[key]};
    takes.remove(take.phraseId);
    takes[take.phraseId] = take;
    while (takes.length > maxPerMission) {
      takes.remove(takes.keys.first);
    }
    final next = {...state}..remove(key);
    next[key] = takes;
    while (next.length > maxMissions) {
      next.remove(next.keys.first);
    }
    state = next;
  }

  /// The kept takes of the report [key], in the order they were said.
  List<KeptTake> takesFor(String key) => [...?state[key]?.values]..sort((a, b) => a.at.compareTo(b.at));

  /// Forgets [reported] (a take of the same phrase said since stays for the next report).
  void forget(String key, List<KeptTake> reported) {
    final takes = state[key];
    if (takes == null) return;
    final left = {
      for (final e in takes.entries)
        if (!reported.any((r) => identical(r, e.value))) e.key: e.value,
    };
    final next = {...state}..remove(key);
    if (left.isNotEmpty) next[key] = left;
    state = next;
  }

  /// Everything, for "Reset all progress".
  void clear() => state = {};
}

final missionTakesProvider = NotifierProvider<MissionTakes, Map<String, Map<String, KeptTake>>>(MissionTakes.new);

/// One phrase of a report.
@immutable
class ReportLine {
  const ReportLine({required this.phraseId, required this.feedback});

  /// The bundle's id of the phrase on screen.
  final String phraseId;

  /// How it sounded (no summary: that is the report's).
  final PronunciationFeedback feedback;

  bool get toRework => feedback.band != PronunciationBand.nativeLike && feedback.band != PronunciationBand.noSpeech;
}

/// Something to rework, heard in [phraseIds].
@immutable
class ReportFocus {
  const ReportFocus({required this.title, required this.tip, required this.phraseIds});
  final String title;
  final String tip;
  final List<String> phraseIds;
}

/// A mission's pronunciation report, or its focused redo's.
@immutable
class PronunciationReport {
  const PronunciationReport({
    required this.missionKey,
    this.redo = false,
    required this.lines,
    required this.score,
    required this.band,
    this.summary = '',
    this.strengths = const [],
    this.focus = const [],
    required this.at,
  });

  /// From a `pronunciation-report` response; [phraseOf] maps a server expression id back to the phrase it was sent for.
  factory PronunciationReport.fromResponse(
    String missionKey,
    Map<String, Object?> data,
    String? Function(String serverId) phraseOf,
    DateTime at, {
    bool redo = false,
  }) {
    String text(Object? v) => v is String ? v.trim() : '';
    final lines = <ReportLine>[];
    for (final raw in (data['lines'] as List? ?? const [])) {
      if (raw is! Map) continue;
      final phrase = phraseOf('${raw['expressionId']}');
      if (phrase == null) continue;
      lines.add(ReportLine(phraseId: phrase, feedback: PronunciationFeedback.fromResponse(raw.cast<String, Object?>())));
    }
    return PronunciationReport(
      missionKey: missionKey,
      redo: redo,
      lines: lines,
      score: (data['score'] as num?)?.round(),
      band: _band(data['band']),
      summary: text(data['summary']),
      strengths: [
        for (final s in (data['strengths'] as List? ?? const []))
          if (text(s).isNotEmpty) text(s),
      ],
      focus: [
        for (final f in (data['focus'] as List? ?? const []))
          if (f is Map && text(f['title']).isNotEmpty)
            ReportFocus(
              title: text(f['title']),
              tip: text(f['tip']),
              phraseIds: [for (final id in (f['expressionIds'] as List? ?? const [])) ?phraseOf('$id')],
            ),
      ],
      at: at,
    );
  }

  factory PronunciationReport.fromJson(Map<String, Object?> json) => PronunciationReport(
    missionKey: '${json['missionKey']}',
    redo: json['redo'] == true,
    lines: [
      for (final l in (json['lines'] as List? ?? const []))
        if (l is Map)
          ReportLine(phraseId: '${l['phraseId']}', feedback: PronunciationFeedback.fromResponse((l['feedback'] as Map? ?? const {}).cast<String, Object?>())),
    ],
    score: (json['score'] as num?)?.round(),
    band: _band(json['band']),
    summary: json['summary'] is String ? json['summary'] as String : '',
    strengths: [for (final s in (json['strengths'] as List? ?? const [])) '$s'],
    focus: [
      for (final f in (json['focus'] as List? ?? const []))
        if (f is Map) ReportFocus(title: '${f['title']}', tip: '${f['tip']}', phraseIds: [for (final id in (f['phraseIds'] as List? ?? const [])) '$id']),
    ],
    at: DateTime.tryParse('${json['at']}') ?? DateTime.fromMillisecondsSinceEpoch(0),
  );

  final String missionKey;

  /// The report of a focused redo (only the phrases to rework were said again).
  final bool redo;

  /// Where it is kept: [reportKeyOf].
  String get key => reportKeyOf(missionKey, redo: redo);

  /// One per phrase heard, in the order said.
  final List<ReportLine> lines;

  /// The mean estimate of the phrases heard; null when none had speech.
  final int? score;
  final PronunciationBand band;
  final String summary;
  final List<String> strengths;
  final List<ReportFocus> focus;
  final DateTime at;

  /// How [phraseId] sounded in this report, if it was heard.
  ReportLine? lineOf(String phraseId) {
    for (final line in lines) {
      if (line.phraseId == phraseId) return line;
    }
    return null;
  }

  /// The phrases worth another go: those a focus item names, then any other below native-like.
  List<String> get phrasesToRework {
    final ids = <String>[
      for (final f in focus) ...f.phraseIds,
      for (final l in lines)
        if (l.toRework) l.phraseId,
    ];
    return ids.toSet().toList();
  }

  Map<String, Object?> toJson() => {
    'missionKey': missionKey,
    if (redo) 'redo': true,
    'lines': [
      for (final l in lines) {'phraseId': l.phraseId, 'feedback': _feedbackJson(l.feedback)},
    ],
    'score': score,
    'band': _bandName(band),
    'summary': summary,
    'strengths': strengths,
    'focus': [
      for (final f in focus) {'title': f.title, 'tip': f.tip, 'phraseIds': f.phraseIds},
    ],
    'at': at.toIso8601String(),
  };

  static Map<String, Object?> _feedbackJson(PronunciationFeedback f) => {
    'score': f.score,
    'band': _bandName(f.band),
    'matchesTarget': f.matchesTarget,
    'heard': f.heard,
    'heardIpa': f.heardIpa,
    'targetIpa': f.targetIpa,
    'words': [
      for (final w in f.words)
        {
          'word': w.word,
          'status': switch (w.sound) {
            WordSound.good => 'good',
            WordSound.unclear => 'unclear',
            WordSound.mispronounced => 'mispronounced',
            WordSound.missing => 'missing',
          },
          'tip': w.tip,
        },
    ],
    'tip': f.tip,
  };

  static PronunciationBand _band(Object? raw) => switch (raw) {
    'native_like' => PronunciationBand.nativeLike,
    'clear_accent' => PronunciationBand.clearAccent,
    'hard_to_understand' => PronunciationBand.hardToUnderstand,
    'no_speech' => PronunciationBand.noSpeech,
    _ => PronunciationBand.offTarget,
  };

  static String _bandName(PronunciationBand band) => switch (band) {
    PronunciationBand.nativeLike => 'native_like',
    PronunciationBand.clearAccent => 'clear_accent',
    PronunciationBand.hardToUnderstand => 'hard_to_understand',
    PronunciationBand.offTarget => 'off_target',
    PronunciationBand.noSpeech => 'no_speech',
  };
}

class PronunciationReportUnavailable implements Exception {
  const PronunciationReportUnavailable(this.reason);
  final String reason;

  @override
  String toString() => 'PronunciationReportUnavailable($reason)';
}

/// LangQuest's AI rests on this account until [until] (see [AiRest]): no report can be made before then.
class PronunciationReportResting implements Exception {
  const PronunciationReportResting(this.until);
  final DateTime until;

  @override
  String toString() => 'PronunciationReportResting($until)';
}

/// A lab round can contain lines from several missions. This local key is
/// never saved in a mission report or submitted as a curriculum ID.
const accentLabReportKey = 'accent-lab';

/// Makes a mission's report (or its redo's) from its kept takes.
abstract class PronunciationReporter {
  Future<PronunciationReport> report({required String chapterKey, required String missionKey, required List<KeptTake> takes, bool redo = false});
}

class ApiPronunciationReporter implements PronunciationReporter {
  ApiPronunciationReporter({required this.api, required this.course, String Function()? newId, DateTime Function()? clock})
    : _newId = newId ?? randomUuid,
      _clock = clock ?? DateTime.now;

  /// The API takes at most 12 takes, and about 8 MB of base64 in all.
  static const maxTakes = 12;
  static const maxBytes = 5900000;

  final LangQuestApi api;
  final ServerCourse course;
  final String Function() _newId;
  final DateTime Function() _clock;

  @override
  Future<PronunciationReport> report({required String chapterKey, required String missionKey, required List<KeptTake> takes, bool redo = false}) async {
    final sent = <KeptTake>[];
    var bytes = 0;
    for (final take in takes.reversed) {
      if (sent.length == maxTakes || bytes + take.wav.length > maxBytes) break;
      sent.insert(0, take);
      bytes += take.wav.length;
    }
    if (sent.isEmpty) throw const PronunciationReportUnavailable('no take to report on');
    final phraseByServerId = {for (final take in sent) expressionServerId(take.referenceId): take.phraseId};
    try {
      final data = await api.pronunciationReport(
        enrollmentId: course.enrollmentId,
        targetVarietyId: course.targetVarietyId,
        missionId: missionKey == accentLabReportKey ? null : missionServerId(chapterKey, missionKey),
        takes: [
          for (final take in sent) (expressionId: expressionServerId(take.referenceId), wavBase64: base64Encode(take.wav), peakLevelDb: take.peakLevelDb),
        ],
        clientRequestId: _newId(),
      );
      return PronunciationReport.fromResponse(missionKey, data, (id) => phraseByServerId[id], _clock(), redo: redo);
    } on ApiException catch (e) {
      final restsUntil = e.aiRestsUntil;
      if (restsUntil != null) throw PronunciationReportResting(restsUntil);
      throw PronunciationReportUnavailable('${e.status} ${e.code}');
    }
  }
}

/// The report maker of the active course: where its takes are checked by the server (signed in, the course on the
/// account, speech checks on), since the same AI listens. Null otherwise: takes are then not kept at all.
final pronunciationReporterProvider = Provider<PronunciationReporter?>((ref) {
  final api = ref.watch(apiProvider);
  final courseId = ref.watch(appStateProvider.select((s) => s.activeCourse?.id));
  final course = ref.watch(accountProvider).serverCourse(courseId);
  if (api == null || course == null || !course.speechCheck) return null;
  return ApiPronunciationReporter(api: api, course: course);
});

/// A report being made, or one that could not be made (its takes are kept: it can be asked for again).
enum ReportStatus {
  listening,
  failed,

  /// LangQuest's AI rests on this account ([aiRestProvider] says until when): asked for again once it is back.
  resting,
}

/// The reports being made, by key ([reportKeyOf]). A report goes on being made when its screen closes, and is saved
/// once made.
class ReportRequests extends Notifier<Map<String, ReportStatus>> {
  @override
  Map<String, ReportStatus> build() => {};

  /// Has the takes kept for [missionKey]'s report (its redo's, with [redo]) listened to, in one model call, unless that
  /// report is already being made or there is nothing to listen to. The report is saved and its takes forgotten once
  /// it is made; when it cannot be made the takes stay, to ask again.
  /// Short lessons and full dialogues can share a curriculum mission. Keep
  /// their takes and reports separate, while sending the real mission id.
  Future<void> request({required String chapterKey, required String missionKey, bool redo = false, String? storageKey}) async {
    final key = storageKey ?? reportKeyOf(missionKey, redo: redo);
    final reporter = ref.read(pronunciationReporterProvider);
    final takes = ref.read(missionTakesProvider.notifier).takesFor(key);
    if (reporter == null || takes.isEmpty || state[key] == ReportStatus.listening) return;
    // Known to rest: the takes are not sent (several MB) only to be refused.
    if (ref.read(aiRestProvider.notifier).restingAt(DateTime.now())) {
      state = {...state, key: ReportStatus.resting};
      return;
    }
    state = {...state, key: ReportStatus.listening};
    try {
      final report = await reporter.report(chapterKey: chapterKey, missionKey: missionKey, takes: takes, redo: redo);
      // Resetting the learner also clears any takes that were in flight.
      if (storageKey == null || ref.read(missionTakesProvider).containsKey(key)) {
        ref.read(missionReportsProvider.notifier).save(report, storageKey: key);
      }
      ref.read(missionTakesProvider.notifier).forget(key, takes);
      state = {...state}..remove(key);
    } on PronunciationReportResting catch (e) {
      ref.read(aiRestProvider.notifier).restUntil(e.until);
      state = {...state, key: ReportStatus.resting};
    } catch (_) {
      state = {...state, key: ReportStatus.failed};
    }
  }
}

final reportRequestsProvider = NotifierProvider<ReportRequests, Map<String, ReportStatus>>(ReportRequests.new);

/// The last report of each mission (and of its last redo), kept on the device so it can be read again without asking
/// the AI again.
class MissionReports extends Notifier<Map<String, PronunciationReport>> {
  static const key = 'langquest.pronunciation-reports.v1';

  /// The reports of the most recent missions are kept; older ones are dropped.
  static const maxReports = 40;

  @override
  Map<String, PronunciationReport> build() {
    try {
      final raw = jsonDecode(ref.read(learnerStoreProvider).readHistory(key) ?? '{}');
      if (raw is Map) {
        return {
          for (final e in raw.entries)
            if (e.value is Map) '${e.key}': PronunciationReport.fromJson((e.value as Map).cast<String, Object?>()),
        };
      }
    } catch (_) {}
    return {};
  }

  void save(PronunciationReport report, {String? storageKey}) {
    final id = storageKey ?? report.key;
    final next = {...state}..remove(id);
    next[id] = report;
    while (next.length > maxReports) {
      next.remove(next.keys.first);
    }
    state = next;
    unawaited(ref.read(learnerStoreProvider).writeHistory(key, jsonEncode({for (final e in state.entries) e.key: e.value.toJson()})));
  }

  /// Everything, for "Reset all progress".
  void clear() {
    state = {};
    unawaited(ref.read(learnerStoreProvider).clearHistory(key));
  }
}

final missionReportsProvider = NotifierProvider<MissionReports, Map<String, PronunciationReport>>(MissionReports.new);
