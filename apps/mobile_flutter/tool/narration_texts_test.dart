// Lists every sentence the narrator can say, per course and instruction language, for the recorded narration
// (`scripts/src/synthesize-narration.ts` records them; the app plays them through `BundledNarrator`).
//
// Run: flutter test tool/narration_texts_test.dart  → writes build/narration_texts.json
//   { "<track>": { "<source>": ["sentence", …] } }
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:langquest_mobile/features/adventure/mission_story.dart';
import 'package:langquest_mobile/core/backend/narrator.dart';
import 'package:langquest_mobile/features/audio/audio_lesson.dart';
import 'package:langquest_mobile/features/audio/audio_screens.dart';
import 'package:langquest_mobile/features/learn/learn_content.dart';

import '../test/support.dart';

void main() {
  test('every narrated sentence', () {
    final out = <String, Map<String, List<String>>>{};
    final studio = <String, Map<String, Map<String, Object>>>{};
    // Include additional story openings and authored reactions in the API's
    // allowlist without invalidating already published narration maps.
    final approved = <String, Set<String>>{};
    for (final track in testBundle.tracks) {
      for (final source in testBundle.sourcesFor(track.id)) {
        final words = narrationWords(source);
        final course = testBundle.course(track.id, source);
        if (words == null || course == null) continue;
        final sourceLines = approved.putIfAbsent(source, () {
          final arb = jsonDecode(File('lib/l10n/app_$source.arb').readAsStringSync()) as Map<String, dynamic>;
          return {
            for (final e in arb.entries)
              if (e.key.startsWith('tale') && e.value is String && !(e.value as String).contains('{')) e.value as String,
          };
        });
        final texts = <String>{};
        final lessons = (studio[track.id] ??= {})[source] = <String, Object>{};
        final plans = <MissionLearnPlan>[];
        for (final mission in course.missions) {
          final plan = buildLearnPlan(mission: mission, track: course.track, source: source, character: testBundle.characterOf(mission));
          plans.add(plan);
          sourceLines.add(MissionStory.of(plan, words, basics: false, guided: false).setting);
          final cues = <String>{words.sceneYourLine};
          final questions = <String>{words.missionWhatDoYouAnswer};
          final note = mission.sceneNoteIn(source);
          if (note != null) cues.add(note);
          cues.add(words.missionCue(plan.characterName));
          // A mission's prompts and the review's cards: "How do you say “…”?".
          for (final e in plan.exchanges) {
            questions.add(words.missionHowDoYouSay(plan.promptMeaningOf(e.answer)));
          }
          for (final e in plan.phrases) {
            questions.add(words.missionHowDoYouSay(plan.promptMeaningOf(e)));
          }
          for (final step in buildAudioLesson(plan, narrationOf(words)).steps) {
            if (step.kind == AudioStepKind.narrate) cues.add(step.text);
          }
          cues.removeAll(questions);
          texts.addAll(cues);
          texts.addAll(questions);
          final story = MissionStory.of(plan, words, basics: false, guided: false);
          if (story.clip == null) cues.add(story.setting);
          lessons['${mission.chapterKey}:${mission.key}'] = {
            'questions': questions.toList()..sort(),
            'narration': cues.where((t) => t.trim().isNotEmpty).toList()..sort(),
          };
        }
        final mixOnly = <String>{};
        for (final lesson in [
          buildConversationsMix(plans, narrationOf(words), title: ''),
          buildRecallMix(plans, narrationOf(words), title: ''),
        ]) {
          for (final step in lesson.steps) {
            if (step.kind == AudioStepKind.narrate && !texts.contains(step.text) && step.text.trim().isNotEmpty) mixOnly.add(step.text);
          }
        }
        lessons['_mix'] = mixOnly.toList()..sort();
        texts.addAll(mixOnly);
        texts.removeWhere((t) => t.trim().isEmpty);
        sourceLines.addAll(texts);
        (out[track.id] ??= {})[source] = texts.toList()..sort();
      }
    }
    // The HTTP narration endpoint accepts client text. Only exact published
    // sentences in the correct language may become long-lived shared audio.
    final hashes = <String, List<String>>{};
    for (final language in approved.keys.toList()..sort()) {
      final lines = approved[language]!.map((t) => t.trim()).where((t) => t.isNotEmpty).toSet();
      hashes[language] = [for (final line in lines) sha256.convert(utf8.encode(line)).toString().substring(0, 32)]..sort();
    }
    final index = File('../api/src/services/narration-phrases.json');
    final data = '${const JsonEncoder.withIndent(' ').convert(hashes)}\n';
    if (const bool.fromEnvironment('WRITE_COURSE_AUDIO')) {
      index.writeAsStringSync(data);
    } else {
      expect(index.existsSync() && index.readAsStringSync() == data, isTrue,
          reason: 'Refresh the course audio index with flutter test --dart-define=WRITE_COURSE_AUDIO=true tool/narration_texts_test.dart');
    }
    final file = File('build/narration_texts.json')..createSync(recursive: true);
    file.writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
    File('build/studio_lessons.json').writeAsStringSync(jsonEncode(studio));
    final all = [for (final t in out.values) for (final s in t.values) ...s];
    // ignore: avoid_print
    print('${out.length} courses, ${all.length} sentences, ${all.toSet().length} distinct, ${all.toSet().fold<int>(0, (n, t) => n + t.length)} characters');
  });
}
