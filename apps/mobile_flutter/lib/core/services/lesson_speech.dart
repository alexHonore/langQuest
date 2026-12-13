import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/curriculum_ids.dart';
import '../backend/pronunciation_report.dart';
import '../backend/speech_check.dart';
import '../content/content_bundle.dart';
import '../content/content_models.dart';
import 'app_state.dart';
import 'learner_store.dart';

enum SpokenLesson { basics, guided, episode, choice, audio, recall }

/// A short word from a longer recording must never be judged against the
/// entire recording. In particular "Чай" is a complete beginner answer.
SpeechTarget lessonTarget(Expression line, Mission mission, ContentBundle content) {
  if (line.id.startsWith('beginner/') || line.id.startsWith('visit/') || content.referenceFor(line.id) == null) {
    return SpeechTarget(expressionId: line.id, excerpt: line.text, reading: line.romanization);
  }
  final parts = line.id.split(':');
  return SpeechTarget(
    expressionId: line.id,
    chapterKey: parts.length == 3 ? parts.first : mission.chapterKey,
    missionKey: parts.length == 3 ? parts[1] : mission.key,
  );
}

/// Store the exercise id and the outcome, never a transcript or recording.
/// A corrected word stays visible as a useful item for future rehearsal.
class LineCheck {
  const LineCheck(this.id, this.kind, {this.retried = false, this.deferred = false, this.focus = const []});

  final String id;
  final SpeechVerdictKind? kind;
  final bool retried, deferred;
  final List<int> focus;

  bool get understood => kind == SpeechVerdictKind.understood;
  bool get judged => understood || kind == SpeechVerdictKind.notUnderstood;
  bool get practise => deferred || retried || kind == SpeechVerdictKind.notUnderstood;

  Map<String, Object?> toJson() => {'id': id, 'kind': kind?.name, 'retried': retried, if (deferred) 'deferred': true, 'focus': focus};

  factory LineCheck.fromJson(Map data) => LineCheck(
    data['id'] as String,
    SpeechVerdictKind.values.where((e) => e.name == data['kind']).firstOrNull,
    retried: data['retried'] == true,
    deferred: data['deferred'] == true,
    focus: (data['focus'] as List).whereType<int>().toList(),
  );
}

class LessonReview {
  const LessonReview({required this.course, required this.mission, required this.mode, required this.lines, required this.key, required this.at});
  final String course, mission, key;
  final SpokenLesson mode;
  final List<LineCheck> lines;
  final DateTime at;

  int get understood => lines.where((e) => e.understood).length;
  int get checked => lines.where((e) => e.judged).length;

  Map<String, Object?> toJson() => {
    'course': course,
    'mission': mission,
    'mode': mode.name,
    'key': key,
    'at': at.toIso8601String(),
    'lines': [for (final line in lines) line.toJson()],
  };

  factory LessonReview.fromJson(Map data) => LessonReview(
    course: data['course'] as String,
    mission: data['mission'] as String,
    mode: SpokenLesson.values.byName(data['mode'] as String),
    key: data['key'] as String,
    at: DateTime.parse(data['at'] as String),
    lines: [for (final line in data['lines'] as List) LineCheck.fromJson(line as Map)],
  );
}

/// Practice outcomes stay in memory until the learner finishes a mission.
/// Only a complete conversation or mission can produce a review.
class LessonSpeech {
  final _lines = <String, LineCheck>{};
  final _takes = <String, KeptTake>{};

  void reset() {
    _takes.clear();
    _lines.clear();
  }

  void keep(KeptTake take) => _takes[take.phraseId] = take;

  void record(SpeechTarget target, SpeechVerdict? verdict, {bool deferred = false, bool equivalent = false}) {
    if (equivalent) _takes.remove(target.expressionId);
    if (verdict?.kind == SpeechVerdictKind.noSpeech) return;
    final id = target.expressionId;
    final old = _lines[id];
    if (!deferred && old?.judged == true && (verdict == null || verdict.kind == SpeechVerdictKind.unsure)) return;
    final missed = verdict?.kind == SpeechVerdictKind.notUnderstood;
    final focus = <int>[];
    if (missed && target.excerpt != null && verdict?.heard != null) {
      // A missing word is a practice suggestion, not a diagnosis of sound.
      final words = spokenWords(target.excerpt!).split(' ');
      final heard = spokenWords(verdict!.heard!).split(' ');
      for (final (i, word) in words.indexed) {
        if (!heard.remove(word)) focus.add(i);
      }
    }
    _lines[id] = LineCheck(id, verdict?.kind, retried: old?.practise ?? false, deferred: deferred, focus: missed ? focus : old?.focus ?? const []);
  }

  // Never mix courses or judge an excerpt as a whole phrase. Eligible WAVs
  // use the existing bounded in-memory take store.
  void stage(WidgetRef ref, Mission mission) {
    final course = ref.read(appStateProvider).activeCourse;
    if (course == null || _lines.isEmpty) return;
    final key = 'practice/${course.id}/${mission.key}';
    ref.read(lessonHistoryProvider.notifier).stage(key, _lines.values);
    for (final take in _takes.values) {
      ref.read(missionTakesProvider.notifier).keep(key, take);
    }
    reset();
  }

  LessonReview? finish(WidgetRef ref, Mission mission, {bool includeMissionTakes = false}) {
    final course = ref.read(appStateProvider).activeCourse;
    if (course == null) return null;
    final prep = 'practice/${course.id}/${mission.key}';
    final history = ref.read(lessonHistoryProvider.notifier);
    history.stage(prep, _lines.values);
    final lines = history.consume(prep);
    if (lines.isEmpty) return null;
    final store = ref.read(missionTakesProvider.notifier);
    for (final source in [prep, if (includeMissionTakes) reportKeyOf(mission.key)]) {
      final earlier = store.takesFor(source);
      for (final take in earlier) {
        final old = _takes[take.phraseId];
        if (old == null || old.at.isBefore(take.at)) keep(take);
      }
      store.forget(source, earlier);
    }
    final key = 'lesson/${course.id}/${randomUuid()}';
    final result = LessonReview(course: course.id, mission: mission.key, mode: SpokenLesson.episode, key: key, at: ref.read(clockProvider)(), lines: lines);
    history.add(result);
    if (_takes.isNotEmpty && ref.read(pronunciationReporterProvider) != null) {
      for (final take in _takes.values) {
        ref.read(missionTakesProvider.notifier).keep(key, take);
      }
      unawaited(ref.read(reportRequestsProvider.notifier).request(chapterKey: mission.chapterKey, missionKey: mission.key, storageKey: key));
    }
    reset();
    return result;
  }
}

class LessonHistory extends Notifier<List<LessonReview>> {
  static const key = 'langquest.spoken-lessons.v1';

  @override
  List<LessonReview> build() {
    try {
      final data = jsonDecode(ref.read(learnerStoreProvider).readHistory(key) ?? '[]') as List;
      return [for (final item in data.whereType<Map>()) LessonReview.fromJson(item)];
    } catch (_) {
      return [];
    }
  }

  final _pending = <String, Map<String, LineCheck>>{};

  void stage(String key, Iterable<LineCheck> lines) {
    final checks = _pending.putIfAbsent(key, () => {});
    for (final line in lines) {
      final old = checks[line.id];
      if (old?.judged == true && !line.judged && !line.deferred) continue;
      checks[line.id] = LineCheck(
        line.id,
        line.kind,
        deferred: line.deferred,
        retried: line.retried || old?.practise == true,
        focus: line.focus.isEmpty ? old?.focus ?? const [] : line.focus,
      );
    }
  }

  List<LineCheck> consume(String key) => _pending.remove(key)?.values.toList() ?? [];

  void add(LessonReview result) {
    state = [result, ...state.take(MissionReports.maxReports - 1)];
    unawaited(ref.read(learnerStoreProvider).writeHistory(key, jsonEncode(state)));
  }

  void clear() {
    _pending.clear();
    state = [];
    unawaited(ref.read(learnerStoreProvider).clearHistory(key));
  }
}

final lessonHistoryProvider = NotifierProvider<LessonHistory, List<LessonReview>>(LessonHistory.new);
