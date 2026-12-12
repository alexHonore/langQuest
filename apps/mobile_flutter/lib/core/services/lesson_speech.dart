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
  return SpeechTarget(expressionId: line.id, chapterKey: parts.length == 3 ? parts.first : mission.chapterKey, missionKey: parts.length == 3 ? parts[1] : mission.key);
}

/// Store the exercise id and the outcome, never a transcript or recording.
/// A corrected word stays visible as a useful item for future rehearsal.
class LineCheck {
  const LineCheck(this.id, this.kind, {this.retried = false, this.focus = const []});

  final String id;
  final SpeechVerdictKind? kind;
  final bool retried;
  final List<int> focus;

  bool get understood => kind == SpeechVerdictKind.understood;
  bool get judged => understood || kind == SpeechVerdictKind.notUnderstood;
  bool get practise => retried || kind == SpeechVerdictKind.notUnderstood;

  Map<String, Object?> toJson() => {'id': id, 'kind': kind?.name, 'retried': retried, 'focus': focus};

  factory LineCheck.fromJson(Map data) => LineCheck(
    data['id'] as String,
    SpeechVerdictKind.values.where((e) => e.name == data['kind']).firstOrNull,
    retried: data['retried'] == true,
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

/// One run of a lesson. A replay, another course, and a full conversation
/// following a rehearsal all have independent recording and report lifetimes.
class LessonSpeech {
  final _lines = <String, LineCheck>{};
  final _takes = <String, KeptTake>{};

  void reset() {
    _takes.clear();
    _lines.clear();
  }

  void keep(KeptTake take) => _takes[take.phraseId] = take;

  void record(SpeechTarget target, SpeechVerdict? verdict) {
    if (verdict?.kind == SpeechVerdictKind.noSpeech) return;
    final id = target.expressionId;
    final old = _lines[id];
    if (old?.judged == true && (verdict == null || verdict.kind == SpeechVerdictKind.unsure)) return;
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
    _lines[id] = LineCheck(id, verdict?.kind, retried: old?.practise ?? false, focus: missed ? focus : old?.focus ?? const []);
  }

  LessonReview? finish(WidgetRef ref, Mission mission, SpokenLesson mode) {
    final course = ref.read(appStateProvider).activeCourse;
    if (course == null || _lines.isEmpty) return null;
    final key = 'lesson/${course.id}/${randomUuid()}';
    final result = LessonReview(course: course.id, mission: mission.key, mode: mode, key: key, at: ref.read(clockProvider)(), lines: _lines.values.toList());
    ref.read(lessonHistoryProvider.notifier).add(result);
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

  void add(LessonReview result) {
    state = [result, ...state.take(MissionReports.maxReports - 1)];
    unawaited(ref.read(learnerStoreProvider).writeHistory(key, jsonEncode(state)));
  }

  void clear() {
    state = [];
    unawaited(ref.read(learnerStoreProvider).clearHistory(key));
  }
}

final lessonHistoryProvider = NotifierProvider<LessonHistory, List<LessonReview>>(LessonHistory.new);
