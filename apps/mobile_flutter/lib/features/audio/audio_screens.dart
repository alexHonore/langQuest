import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/narrator.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/layout/celebration.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/services/learner_store.dart';
import '../../core/content/content_bundle.dart' show Course;
import '../../core/content/content_models.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../adventure/practised_phrases.dart';
import '../adventure/story_next.dart';
import '../adventure/story_widgets.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/record_take.dart';
import '../scenes/animated_scene.dart';
import '../scenes/scene_models.dart';
import 'audio_lesson.dart';
import 'audio_lesson_player.dart';

/// The audio lessons a learner has listened to the end, per course (on this device).
class AudioListened extends Notifier<Map<String, Set<String>>> {
  static const key = 'langquest.audio.listened.v1';

  @override
  Map<String, Set<String>> build() {
    try {
      final raw = jsonDecode(ref.read(learnerStoreProvider).readHistory(key) ?? '{}');
      if (raw is Map) {
        return {
          for (final e in raw.entries) '${e.key}': {...(e.value as List).map((v) => '$v')},
        };
      }
    } catch (_) {}
    return {};
  }

  void markListened(String courseId, String missionKey) {
    if (state[courseId]?.contains(missionKey) ?? false) return;
    state = {
      ...state,
      courseId: {...?state[courseId], missionKey},
    };
    unawaited(ref.read(learnerStoreProvider).writeHistory(key, jsonEncode({for (final e in state.entries) e.key: e.value.toList()..sort()})));
  }

  /// Everything, for "Reset all progress".
  void clear() {
    state = {};
    unawaited(ref.read(learnerStoreProvider).clearHistory(key));
  }
}

final audioListenedProvider = NotifierProvider<AudioListened, Map<String, Set<String>>>(AudioListened.new);

/// Show Audio when the active course contains a playable lesson.
final audioLessonsAvailableProvider = Provider.autoDispose<bool>((ref) {
  final course = ref.watch(appStateProvider.select((s) => s.activeCourse));
  return course != null && coursePlans(ref.watch, course).isNotEmpty;
});

AudioNarration narrationOf(AppLocalizations l10n) => AudioNarration(
  intro: l10n.audioIntro,
  phrasesIntro: l10n.audioPhrasesIntro,
  recallIntro: l10n.audioRecallIntro,
  recallPrompt: l10n.missionHowDoYouSay,
  rolePlayIntro: l10n.audioRolePlayIntro,
  sayCue: l10n.audioSayCue,
  outro: l10n.audioOutro,
  mixConversationsIntro: l10n.audioMixConversationsIntro,
  mixRecallIntro: l10n.audioMixRecallIntro,
);

/// How a provider is read: `ref.watch` while building, `ref.read` anywhere else.
typedef ProviderReader = T Function<T>(ProviderListenable<T> provider);

/// A written-only speaker variant stays in reading and speaking practice. Audio lessons use the remaining recorded lines.
final _audioPlanProvider = Provider.autoDispose.family<MissionLearnPlan?, String>((ref, key) {
  final plan = ref.watch(learnPlanProvider(key));
  if (plan == null) return null;
  final content = ref.watch(appStateProvider.select((s) => s.content));
  final expressions = plan.mission.expressions.where((e) => content.referenceFor(e.id) != null).toList();
  if (expressions.length == plan.mission.expressions.length) return plan;
  return buildLearnPlan(mission: plan.mission.withExpressions(expressions), track: plan.track, source: plan.source, character: plan.character);
});

/// The learn plans of [course]'s missions whose lesson can be heard here, in order.
List<MissionLearnPlan> coursePlans(ProviderReader read, Course course) {
  final voice = read(lineVoiceNowProvider(course.track.voiceLocale));
  if (voice == null) return const [];
  return [
    for (final mission in course.missions)
      if (read(_audioPlanProvider(mission.key)) case final plan? when planAudible(plan, (id) => voice.canSay(expressionId: id))) plan,
  ];
}

/// Whether [missionKey]'s audio lesson can be heard here.
final audioLessonAudibleProvider = Provider.autoDispose.family<bool, String>((ref, missionKey) {
  final plan = ref.watch(_audioPlanProvider(missionKey));
  if (plan == null) return false;
  final voice = ref.watch(lineVoiceNowProvider(plan.voiceLocale));
  return voice != null && planAudible(plan, (id) => voice.canSay(expressionId: id));
});

/// A mix of [course], narrated with [words]; null when there is nothing to make it from (a recall before anything
/// was learned).
AudioLesson? buildMix(ProviderReader read, Course course, AudioMix mix, AppLocalizations words, AppLocalizations l10n) {
  switch (mix) {
    case AudioMix.conversations:
      final plans = coursePlans(read, course);
      return plans.length < 2 ? null : buildConversationsMix(plans, narrationOf(words), title: l10n.audioMixConversationsTitle);
    case AudioMix.recall:
      // What the learner knows: the missions whose Learn stop is done, whole, and of the others the phrases practised
      // in an episode.
      final stops = read(appStateProvider.select((s) => s.progress.stops));
      final practised = read(practisedPhraseIdsProvider);
      bool learned(MissionLearnPlan plan) => stops[plan.mission.key]?.contains(PathStop.learn) ?? false;
      List<Expression> known(MissionLearnPlan plan) => learned(plan)
          ? plan.pairPhrases
          : [
              for (final e in plan.mission.expressions)
                if (practised.contains(e.id)) ?plan.expressionOf(e.id),
            ];
      final plans = [
        for (final plan in coursePlans(read, course))
          if (known(plan).isNotEmpty) plan,
      ];
      return plans.isEmpty ? null : buildRecallMix(plans, narrationOf(words), title: l10n.audioMixRecallTitle, phrasesOf: known);
  }
}

String audioSectionLabel(AppLocalizations l10n, AudioSection section) => switch (section) {
  AudioSection.conversation => l10n.audioSectionConversation,
  AudioSection.phraseByPhrase => l10n.audioSectionPhrases,
  AudioSection.recall => l10n.audioSectionRecall,
  AudioSection.rolePlay => l10n.audioSectionRolePlay,
};

int _minutes(Duration length) => (length.inSeconds / 60).ceil().clamp(1, 99);

/// The Audio tab: the course's mixes (every conversation back to back; a recall of what was learned), then one lesson
/// per mission, made from what the mission teaches.
///
/// Adventure learners get the simplified layout ([_StoryAudio]): the next lesson to hear, the two mixes, then the
/// rest of the lessons.
class AudioLibraryScreen extends ConsumerWidget {
  const AudioLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    if (appState.learner.adventure) return _StoryAudio(course);
    final voice = ref.watch(lineVoiceProvider(course.track.voiceLocale)).asData?.value;
    final listened = ref.watch(audioListenedProvider)[course.id] ?? const <String>{};
    final narration = narrationOf(l10n);
    final conversations = buildMix(ref.watch, course, AudioMix.conversations, l10n, l10n);
    final recall = buildMix(ref.watch, course, AudioMix.recall, l10n, l10n);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Semantics(
            header: true,
            child: Text(l10n.audioLibraryTitle, style: displayStyle(size: 28, color: colors.textPrimary)),
          ),
          const SizedBox(height: 6),
          Text(l10n.audioLibraryBody, style: TextStyle(fontSize: 14.5, height: 1.4, color: colors.textSecondary)),
          if (voice != null && voice.available) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(voice.ai ? LucideIcons.audioLines : LucideIcons.volume2, size: 15, color: accent.primaryText),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    voice.ai ? l10n.audioReadByAi : l10n.audioReadByDevice,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent.primaryText),
                  ),
                ),
              ],
            ),
          ],
          if (conversations != null || recall != null) ...[
            const SizedBox(height: 20),
            Text(l10n.audioMixesTitle, style: displayStyle(size: 18, color: colors.textPrimary, bold: false)),
            const SizedBox(height: 10),
            if (recall != null)
              _MixTile(
                icon: LucideIcons.brain,
                tint: colors.amberText,
                title: recall.title,
                body: l10n.audioMixRecallBody(recall.phraseCount),
                minutes: _minutes(recall.estimatedLength),
                onTap: () => context.push('/audio/mix/${AudioMix.recall.kind}'),
              ),
            if (conversations != null)
              _MixTile(
                icon: LucideIcons.messagesSquare,
                tint: colors.cyanText,
                title: conversations.title,
                body: l10n.audioMixConversationsBody(coursePlans(ref.watch, course).length),
                minutes: _minutes(conversations.estimatedLength),
                onTap: () => context.push('/audio/mix/${AudioMix.conversations.kind}'),
              ),
          ],
          const SizedBox(height: 14),
          // A chapter is listed with the lessons that can be heard here (all of them where the course has a voice).
          for (final chapter in course.chapters)
            if ([
                  for (final mission in chapter.missions)
                    if (ref.watch(audioLessonAudibleProvider(mission.key))) ?ref.watch(_audioPlanProvider(mission.key)),
                ]
                case final plans when plans.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
                child: Text(
                  (chapter.titleIn(course.source) ?? '').isEmpty ? l10n.chapterLabel(chapter.chapterIndex) : chapter.titleIn(course.source)!,
                  style: displayStyle(size: 18, color: colors.textPrimary, bold: false),
                ),
              ),
              for (final plan in plans) _LessonTile(plan: plan, lesson: buildAudioLesson(plan, narration), listened: listened.contains(plan.mission.key)),
            ],
        ],
      ),
    );
  }
}

/// The Audio tab for an Adventure learner, in the simplified layout. One lesson stands out with the one purple
/// button: the first on the learner's route that was not heard to the end. The mixes are two small tiles, and the
/// other lessons a plain list in the order of the route. Whose voice reads them is a badge that opens what it means.
class _StoryAudio extends ConsumerWidget {
  const _StoryAudio(this.course);

  final Course course;

  void _voice(BuildContext context, {required bool ai}) {
    final l10n = context.l10n;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(ai ? LucideIcons.audioLines : LucideIcons.volume2, size: 20, color: LangQuestColors.of(sheet).cyanText),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(ai ? l10n.audioVoiceNoteAi : l10n.audioVoiceNoteDevice, style: TextStyle(fontSize: 15.5, height: 1.4, fontWeight: FontWeight.w600, color: inkOf(sheet))),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(l10n.audioLibraryBody, style: TextStyle(fontSize: 14.5, height: 1.45, color: mutedOf(sheet))),
              const SizedBox(height: 18),
              LearnPrimaryButton(label: l10n.pathGotIt, color: storyPurple, onPressed: () => Navigator.pop(sheet)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final colors = app.colors;
    final l10n = context.l10n;
    final ink = inkOf(context);
    final muted = mutedOf(context);
    final voice = ref.watch(lineVoiceProvider(course.track.voiceLocale)).asData?.value;
    final listened = ref.watch(audioListenedProvider)[course.id] ?? const <String>{};
    final narration = narrationOf(l10n);
    final conversations = buildMix(ref.watch, course, AudioMix.conversations, l10n, l10n);
    final recall = buildMix(ref.watch, course, AudioMix.recall, l10n, l10n);

    // The lessons that can be heard here, in the order of the learner's route (the pathway's order).
    final route = storyNext(ref, app, course)?.missions ?? const <Mission>[];
    final lessons = [
      for (final mission in {...route, ...course.missions})
        if (ref.watch(audioLessonAudibleProvider(mission.key)))
          if (ref.watch(_audioPlanProvider(mission.key)) case final plan?) (plan: plan, lesson: buildAudioLesson(plan, narration)),
    ];
    // The first lesson not heard to the end; once all were, the first.
    final unheard = lessons.indexWhere((l) => !listened.contains(l.plan.mission.key));
    final next = unheard < 0 ? 0 : unheard;
    String meta(AudioLesson lesson) => l10n.audioLessonShort(lesson.phraseCount, _minutes(lesson.estimatedLength));
    String says(({MissionLearnPlan plan, AudioLesson lesson}) l) => [
      l10n.audioListenTo(l.lesson.title),
      l10n.audioLessonMeta(l.lesson.phraseCount, _minutes(l.lesson.estimatedLength)),
      if (listened.contains(l.plan.mission.key)) l10n.audioListened,
    ].join('. ');
    Widget heard({double size = 20}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: storyGreen,
        shape: BoxShape.circle,
        border: Border.all(color: colors.surface, width: 2),
      ),
      child: Icon(LucideIcons.check, size: size * .5, color: const Color(0xff0b3523)),
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          // The tab's name sits where it does on every tab; the badge says whose voice reads the lessons.
          SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(l10n.tabListen, style: displayStyle(size: 28, color: ink, letterSpacing: -.6)),
                  ),
                ),
                if (voice != null && voice.available)
                  Semantics(
                    container: true,
                    button: true,
                    label: voice.ai ? l10n.audioVoiceNoteAi : l10n.audioVoiceNoteDevice,
                    excludeSemantics: true,
                    child: InkWell(
                      key: const ValueKey('audio-voice'),
                      customBorder: const StadiumBorder(),
                      onTap: () => _voice(context, ai: voice.ai),
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          widthFactor: 1,
                          child: Container(
                            height: 32,
                            padding: const EdgeInsetsDirectional.only(start: 10, end: 12),
                            decoration: BoxDecoration(color: colors.cyanText.withValues(alpha: .12), borderRadius: BorderRadius.circular(16)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(voice.ai ? LucideIcons.audioLines : LucideIcons.volume2, size: 15, color: colors.cyanText),
                                const SizedBox(width: 6),
                                Text(
                                  voice.ai ? l10n.storyVoice : l10n.syntheticVoice,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: colors.cyanText),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (lessons.isNotEmpty) ...[
            const SizedBox(height: 6),
            // The lesson to hear now: its place, its name, and the one purple button.
            Semantics(
              container: true,
              button: true,
              label: '${says(lessons[next])}. ${l10n.audioLessonNumber(next + 1)}',
              excludeSemantics: true,
              child: Material(
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(color: colors.border),
                ),
                elevation: 6,
                shadowColor: const Color(0x332a2160),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey('audio-next'),
                  onTap: () => context.push('/audio/${lessons[next].plan.mission.key}'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RepaintBoundary(
                        child: AnimatedSceneWidget(sceneId: sceneIdForMission(lessons[next].plan.mission), height: 104, radius: 0, animate: false, showTitle: false, showTimeToggle: false),
                      ),
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 14, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(l10n.audioLessonNumber(next + 1).toUpperCase(), style: eyebrowStyle(accentOf(context))),
                                  const SizedBox(height: 3),
                                  Text(
                                    lessons[next].lesson.title,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: displayStyle(size: 18, color: ink, height: 1.2),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Flexible(child: Text(meta(lessons[next].lesson), style: TextStyle(fontSize: 13, color: muted))),
                                      if (listened.contains(lessons[next].plan.mission.key)) ...[const SizedBox(width: 6), heard(size: 18)],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              width: 58,
                              height: 58,
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: const BoxDecoration(
                                color: storyPurple,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Color(0xff4a39c4), offset: Offset(0, 4))],
                              ),
                              child: const Icon(LucideIcons.play, size: 24, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (recall != null || conversations != null) ...[
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (recall != null)
                    Expanded(
                      child: _StoryMix(
                        key: const ValueKey('audio-recall'),
                        icon: LucideIcons.brain,
                        tint: colors.amberText,
                        soft: colors.warningSoft,
                        name: l10n.audioMixRecallShort,
                        minutes: _minutes(recall.estimatedLength),
                        says: '${recall.title}. ${l10n.audioMixRecallBody(recall.phraseCount)}. ${l10n.audioAboutMinutes(_minutes(recall.estimatedLength))}',
                        route: '/audio/mix/${AudioMix.recall.kind}',
                      ),
                    ),
                  if (recall != null && conversations != null) const SizedBox(width: 12),
                  if (conversations != null)
                    Expanded(
                      child: _StoryMix(
                        key: const ValueKey('audio-all'),
                        icon: LucideIcons.messagesSquare,
                        tint: colors.cyanText,
                        soft: colors.cyanText.withValues(alpha: .12),
                        name: l10n.audioMixAllShort,
                        minutes: _minutes(conversations.estimatedLength),
                        says:
                            '${conversations.title}. ${l10n.audioMixConversationsBody(lessons.length)}. ${l10n.audioAboutMinutes(_minutes(conversations.estimatedLength))}',
                        route: '/audio/mix/${AudioMix.conversations.kind}',
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (lessons.length > 1) ...[
            const SizedBox(height: 12),
            // Every other lesson, in the order of the route.
            Material(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, l) in lessons.indexed)
                    if (i != next) ...[
                      if (i > (next == 0 ? 1 : 0)) Divider(height: 1, thickness: 1, color: colors.border),
                      Semantics(
                        container: true,
                        button: true,
                        label: says(l),
                        excludeSemantics: true,
                        child: InkWell(
                          onTap: () => context.push('/audio/${l.plan.mission.key}'),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 76),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 46,
                                    height: 46,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        RepaintBoundary(
                                          child: AnimatedSceneWidget(sceneId: sceneIdForMission(l.plan.mission), height: 46, width: 46, radius: 12, animate: false, showTitle: false, showTimeToggle: false),
                                        ),
                                        if (listened.contains(l.plan.mission.key)) PositionedDirectional(end: -5, bottom: -5, child: heard()),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // The longest names take three lines on the narrowest phones.
                                        Text(
                                          l.lesson.title,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w600, color: ink),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(meta(l.lesson), style: TextStyle(fontSize: 12.5, color: muted)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(color: lilacOf(context), shape: BoxShape.circle),
                                    child: Icon(LucideIcons.play, size: 17, color: accentOf(context)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A mix as a small tile: its icon, a short name and how long it runs. What it is made of is read out.
class _StoryMix extends StatelessWidget {
  const _StoryMix({super.key, required this.icon, required this.tint, required this.soft, required this.name, required this.minutes, required this.says, required this.route});

  final IconData icon;
  final Color tint, soft;
  final String name, says, route;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: says,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(route),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
                    child: Icon(icon, size: 20, color: tint),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w600, color: inkOf(context)),
                        ),
                        const SizedBox(height: 1),
                        Text(context.l10n.minutesShort(minutes), style: TextStyle(fontSize: 12.5, color: mutedOf(context))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A mix: a lesson made from the whole course.
class _MixTile extends ConsumerWidget {
  const _MixTile({required this.icon, required this.tint, required this.title, required this.body, required this.minutes, required this.onTap});

  final IconData icon;
  final Color tint;
  final String title;
  final String body;
  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: '$title. $body. ${l10n.audioAboutMinutes(minutes)}',
        excludeSemantics: true,
        child: Material(
          color: colors.elevated,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: tint.withValues(alpha: 0.45)),
              ),
              child: Row(
                children: [
                  IconBadge(icon: icon, color: tint, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: displayStyle(size: 17, color: colors.textPrimary)),
                        const SizedBox(height: 2),
                        Text(body, style: TextStyle(fontSize: 13.5, height: 1.35, color: colors.textSecondary)),
                        const SizedBox(height: 2),
                        Text(l10n.audioAboutMinutes(minutes), style: TextStyle(fontSize: 12.5, color: colors.textMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(LucideIcons.play, size: 20, color: colors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LessonTile extends ConsumerWidget {
  const _LessonTile({required this.plan, required this.lesson, required this.listened});

  final MissionLearnPlan plan;
  final AudioLesson lesson;
  final bool listened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final minutes = _minutes(lesson.estimatedLength);
    final sceneId = sceneIdForMission(plan.mission);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.push('/audio/${plan.mission.key}'),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                // The mission's place, with whether the lesson was heard to the end.
                Stack(
                  children: [
                    RepaintBoundary(child: AnimatedSceneWidget(sceneId: sceneId, height: 60, width: 78, radius: 14, animate: false, showTitle: false, showTimeToggle: false)),
                    if (listened)
                      PositionedDirectional(
                        end: 4,
                        bottom: 4,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: colors.success),
                          child: Icon(LucideIcons.check, size: 14, color: colors.background),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lesson.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15.5, height: 1.25, fontWeight: FontWeight.w600, color: colors.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        listened ? '${l10n.audioLessonMeta(lesson.phraseCount, minutes)} · ${l10n.audioListened}' : l10n.audioLessonMeta(lesson.phraseCount, minutes),
                        style: TextStyle(fontSize: 13, color: listened ? colors.success : colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: accent.primarySoft),
                  child: Icon(LucideIcons.play, size: 18, color: accent.primaryText),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One audio lesson — a mission's, or a mix of the course: what is said now (big, with its meaning), its parts, how
/// much is left, the transcript to jump around in, and the controls: previous / play-pause / next, every line slowly,
/// time to repeat on or off. Where a phrase is asked from memory, it stays hidden (here and in the transcript) until
/// it has been said.
class AudioLessonScreen extends ConsumerStatefulWidget {
  const AudioLessonScreen({super.key, required String this.missionKey}) : mix = null;

  /// A mix of the active course (`conversations`, `recall`).
  const AudioLessonScreen.mix({super.key, required String kind}) : missionKey = null, mix = kind;

  final String? missionKey;
  final String? mix;

  @override
  ConsumerState<AudioLessonScreen> createState() => _AudioLessonScreenState();
}

class _AudioLessonScreenState extends ConsumerState<AudioLessonScreen> {
  AudioLessonPlayer? _player;
  final _checks = LessonSpeech();
  TakeOutcome? _outcome;
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  int _shownIndex = -1;

  @override
  void dispose() {
    _player?.removeListener(_onPlayer);
    _player?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onPlayer() {
    if (!mounted) return;
    final player = _player!;
    if (!player.awaitingSpeech || player.index != _shownIndex) _outcome = null;
    setState(() {});
    if (player.index != _shownIndex) {
      _shownIndex = player.index;
      // Keep the line being said in view.
      final key = _keys[player.index];
      final target = key?.currentContext;
      if (target != null) unawaited(Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 300), alignment: 0.4));
    }
  }

  /// The lesson of this screen, narrated with [words]: its mission's, or the mix of the active course.
  AudioLesson? _lesson(ProviderReader read, AppLocalizations words) {
    final key = widget.missionKey;
    if (key != null) {
      final plan = read(_audioPlanProvider(key));
      return plan == null || !read(audioLessonAudibleProvider(key)) ? null : buildAudioLesson(plan, narrationOf(words));
    }
    final course = read(appStateProvider.select((s) => s.activeCourse));
    final mix = AudioMix.of(widget.mix ?? '');
    return course == null || mix == null ? null : buildMix(read, course, mix, words, context.l10n);
  }

  Future<AudioLessonPlayer?> _make(Course course) async {
    final voice = await ref.read(lineVoiceProvider(course.track.voiceLocale).future);
    if (!voice.available || !mounted) return null;
    // The narration in the course's instruction language: the AI narrator (signed in), else none (never the device's
    // synthetic voice).
    await narrationReady(ref);
    if (!mounted) return null;
    final narrator = ref.read(narratorProvider);
    final words = narrationWords(course.source) ?? context.l10n;
    final narrates = narrator != null && narrator.ai;
    final lesson = _lesson(ref.read, words);
    if (lesson == null) return null;
    final player =
        AudioLessonPlayer(
            lesson: lesson,
            voice: voice,
            narrate: narrates ? narrator.say : null,
            prepareNarration: narrator is BundledNarrator ? narrator.prepareRecording : null,
            onFinished: () {
              ref.read(audioListenedProvider.notifier).markListened(course.id, lesson.id);
            },
          )
          ..speakAtTurns = speakingRequiredNow(ref)
          ..addListener(_onPlayer);
    return player;
  }

  Future<void> _toggle(Course course) async {
    var player = _player;
    if (player == null) {
      player = await _make(course);
      if (player == null || !mounted) return;
      setState(() => _player = player);
    }
    player.toggle();
  }

  /// The mission the step at [index] belongs to (a narration takes the one of the lines around it).
  static MissionLearnPlan? _originAt(AudioLesson lesson, int index) {
    for (var i = index; i >= 0; i--) {
      if (lesson.steps[i].origin case final plan?) return plan;
    }
    for (var i = index + 1; i < lesson.steps.length; i++) {
      if (lesson.steps[i].origin case final plan?) return plan;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final course = appState.activeCourse;
    final l10n = context.l10n;
    final player = _player;
    final lesson = player?.lesson ?? (course == null ? null : _lesson(ref.watch, l10n));
    if (course == null || lesson == null || lesson.steps.isEmpty) return const MissionUnavailable();
    final colors = appState.colors;
    final accent = appState.accent;
    // "Can't speak now" (or its end) changes whether turns wait for the phrase.
    ref.listen(speakingPauseProvider, (_, _) => _player?.setSpeakAtTurns(speakingRequiredNow(ref)));
    final index = (player?.index ?? 0).clamp(0, lesson.steps.length - 1);
    final step = lesson.steps[index];
    final playing = player?.playing ?? false;
    final finished = player?.finished ?? false;
    final compact = appState.learner.adventure && MediaQuery.sizeOf(context).width < 380;
    final speaking = appState.learner.adventure && (player?.awaitingSpeech ?? false);
    final origin = _originAt(lesson, index);
    final sceneId = origin == null ? SceneId.street : sceneIdForMission(origin.mission);
    final sections = lesson.sections;
    final left = finished ? Duration.zero : lesson.lengthFrom(index);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(LucideIcons.chevronDown, color: colors.textSecondary),
                    tooltip: l10n.close,
                    onPressed: () => context.popOrHome(),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.mix == null ? l10n.audioLessonLabel : l10n.audioMixLabel,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: accent.primaryText),
                        ),
                        Text(
                          lesson.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: displayStyle(size: 18, color: colors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // How far the lesson is, and roughly how long is left.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Semantics(
                label: finished ? l10n.audioFinished : l10n.audioTimeLeft(_minutes(left)),
                excludeSemantics: true,
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: SizedBox(
                          height: 6,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(color: colors.surfaceMuted),
                              FractionallySizedBox(
                                alignment: AlignmentDirectional.centerStart,
                                widthFactor: finished ? 1 : (index / (lesson.steps.length - 1).clamp(1, 1 << 30)).clamp(0.0, 1.0),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(gradient: LinearGradient(colors: [accent.primary, accent.lantern[1]])),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(finished ? l10n.audioListened : l10n.audioTimeLeft(_minutes(left)), style: TextStyle(fontSize: 12.5, color: colors.textMuted)),
                  ],
                ),
              ),
            ),
            if (sections.length > 1 && !speaking)
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 4, 13, 0),
                child: Row(
                  children: [
                    for (final section in sections)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _SectionTab(
                            label: audioSectionLabel(l10n, section),
                            active: step.section == section,
                            done: step.section.index > section.index,
                            onTap: player == null || (player.awaitingSpeech && lesson.startOf(section) > index) ? null : () => player.seek(lesson.startOf(section)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                child: LayoutBuilder(
                  builder: (context, box) => AnimatedSceneWidget(
                    key: ValueKey(sceneId),
                    sceneId: sceneId,
                    title: sceneTitle(l10n, sceneId),
                    height: box.maxHeight,
                    showTimeToggle: false,
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 44, 14, 14),
                          child: _NowPlaying(
                            track: course.track,
                            step: step,
                            origin: origin,
                            playing: playing,
                            waited: player?.waited ?? 0,
                            finished: finished,
                            checks: appState.learner.adventure ? _checks : null,
                            mix: widget.mix != null,
                            outcome: _outcome,
                            onOutcome: (value) {
                              if (origin != null && value != null) _checks.stage(ref, origin.mission);
                              setState(() => _outcome = value);
                            },
                            // The turn waits for the phrase: a take, checked where the server can.
                            speak: player != null && player.awaitingSpeech ? (index: index, next: player.spoke) : null,
                          ),
                        ),
                        if (finished)
                          Positioned.fill(
                            child: ConfettiBurst(colors: [accent.primary, colors.celebrationA, colors.celebrationB, colors.success], count: 50, origin: const Alignment(0, 0)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!speaking)
              Expanded(
                flex: 4,
                child: ListView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  children: [
                    for (var i = 0; i < lesson.steps.length; i++)
                      if (lesson.steps[i].kind == AudioStepKind.say)
                        _TranscriptLine(
                          key: _keys.putIfAbsent(i, GlobalKey.new),
                          track: course.track,
                          step: lesson.steps[i],
                          current: i == index || (lesson.steps[index].kind != AudioStepKind.say && i == _lineBefore(lesson, index)),
                          // A phrase to find from memory is not given away by the transcript before its turn.
                          hidden: !finished && i > index && _asked(lesson, i),
                          onTap: player == null || (player.awaitingSpeech && i > index) ? null : () => player.seek(i),
                        ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _Toggle(icon: LucideIcons.snail, label: l10n.audioSlowly, iconOnly: compact || appState.useLessonIcons, value: player?.slow ?? false, onChanged: player?.setSlow),
                  IconButton(
                    tooltip: l10n.audioPreviousLine,
                    onPressed: player?.previous,
                    icon: Icon(LucideIcons.skipBack, color: colors.textSecondary),
                  ),
                  Semantics(
                    button: true,
                    label: playing ? l10n.audioPause : (finished ? l10n.audioPlayAgain : l10n.audioPlay),
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => _toggle(course),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.primary,
                          boxShadow: [
                            BoxShadow(
                              color: accent.primary.withValues(alpha: playing ? 0.55 : 0.3),
                              blurRadius: playing ? 20 : 10,
                              spreadRadius: playing ? 2 : 0,
                            ),
                          ],
                        ),
                        child: Icon(playing ? LucideIcons.pause : (finished ? LucideIcons.rotateCcw : LucideIcons.play), size: 32, color: accent.onPrimary),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.audioNextLine,
                    // Not past a turn that waits for the phrase (say it, or "Can't speak now").
                    onPressed: player == null || player.awaitingSpeech ? null : player.next,
                    icon: Icon(LucideIcons.skipForward, color: colors.textSecondary),
                  ),
                  _Toggle(icon: LucideIcons.mic, label: l10n.audioTurns, iconOnly: compact, value: player?.turns ?? true, onChanged: player?.setTurns),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static int _lineBefore(AudioLesson lesson, int index) {
    for (var i = index; i >= 0; i--) {
      if (lesson.steps[i].kind == AudioStepKind.say) return i;
    }
    return -1;
  }

  /// Whether the line at [index] answers a turn from memory (the step right before it asks for it).
  static bool _asked(AudioLesson lesson, int index) => index > 0 && lesson.steps[index - 1].kind == AudioStepKind.yourTurn && lesson.steps[index - 1].fromMemory;
}

class _SectionTab extends ConsumerWidget {
  const _SectionTab({required this.label, required this.active, required this.done, required this.onTap});

  final String label;
  final bool active;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    return Semantics(
      button: onTap != null,
      selected: active,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (done) ...[Icon(LucideIcons.check, size: 12, color: colors.success), const SizedBox(width: 3)],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? accent.primaryText : (done ? colors.textSecondary : colors.textMuted),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 3,
                decoration: BoxDecoration(color: active ? accent.primary : Colors.transparent, borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What is being said now: a line (big, with its meaning and who says it), the narration, or the learner's turn
/// with its countdown — the phrase itself hidden when it is asked from memory.
class _NowPlaying extends ConsumerWidget {
  const _NowPlaying({
    required this.track,
    required this.step,
    required this.origin,
    required this.playing,
    required this.waited,
    required this.finished,
    this.speak,
    required this.checks,
    required this.mix,
    required this.outcome,
    required this.onOutcome,
  });
  final LessonSpeech? checks;
  final bool mix;
  final TakeOutcome? outcome;
  final ValueChanged<TakeOutcome?> onOutcome;

  /// The turn waits for the learner to say the phrase: the step's index, the takes so far, and what each take came to.
  final ({int index, VoidCallback next})? speak;

  final CourseTrackInfo track;
  final AudioStep step;

  /// The mission the line comes from: its meaning, and what a checked take is checked against.
  final MissionLearnPlan? origin;
  final bool playing;
  final double waited;
  final bool finished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final card = BoxDecoration(
      color: colors.surface.withValues(alpha: 0.93),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: colors.border),
    );
    Widget content;
    if (finished) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.partyPopper,
            size: 34,
            color: accent.primaryText,
          ).withMotion(context, (a) => a.scale(begin: const Offset(0.4, 0.4), curve: Curves.elasticOut, duration: 700.ms)),
          const SizedBox(height: 8),
          Text(l10n.audioFinished, style: displayStyle(size: 22, color: colors.textPrimary)),
        ],
      );
    } else {
      switch (step.kind) {
        case AudioStepKind.narrate || AudioStepKind.pause:
          content = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.messageSquareQuote, size: 20, color: colors.textMuted),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  step.kind == AudioStepKind.narrate ? step.text : '…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, height: 1.4, fontStyle: FontStyle.italic, color: colors.textSecondary),
                ),
              ),
            ],
          );
        case AudioStepKind.say || AudioStepKind.yourTurn:
          final line = step.expression!;
          final turn = step.kind == AudioStepKind.yourTurn;
          final meaning = origin?.meaningOf(line) ?? '';
          content = Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (turn)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 26,
                      child: CircularProgressIndicator(value: waited, strokeWidth: 3, color: accent.primary, backgroundColor: colors.border),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        step.fromMemory ? l10n.audioYourTurnRecall : l10n.audioYourTurn,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: accent.primaryText),
                      ),
                    ),
                  ],
                )
              else if (step.speaker != null && step.speaker!.isNotEmpty)
                Text(
                  line.byLearner ? '${step.speaker} (${l10n.audioYou})' : step.speaker!,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textMuted),
                )
              else if (line.byLearner && step.section == AudioSection.rolePlay)
                Text(
                  l10n.audioYou,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent.primaryText),
                ),
              const SizedBox(height: 8),
              // From memory: the meaning is the question; the phrase shows once it is said.
              if (turn && step.fromMemory && outcome == null)
                Text(
                  meaning,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, height: 1.3, fontWeight: FontWeight.w700, color: colors.textPrimary),
                )
              else ...[
                Opacity(
                  opacity: turn ? 0.7 : 1,
                  child: TargetText(expression: line, track: track, fontSize: 26, textAlign: TextAlign.center),
                ),
                const SizedBox(height: 6),
                Text(
                  meaning,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: colors.textSecondary),
                ),
              ],
              if (playing && !turn) ...[const SizedBox(height: 10), _Equalizer(color: accent.primary)],
              if (turn && speak != null) ...[
                const SizedBox(height: 12),
                RecordTake(
                  key: ValueKey('turn-${speak!.index}'),
                  voiceLocale: track.voiceLocale,
                  centered: true,
                  // A recall mix spans missions. Keep word checks, without
                  // grouping recordings under an unrelated mission id.
                  report: checks == null || mix ? TakeReport.none : TakeReport.mission,
                  lesson: checks,
                  check: origin == null
                      ? null
                      : checks != null
                      ? lessonTarget(line, origin!.mission, appState.content)
                      : SpeechTarget(expressionId: line.id, chapterKey: origin!.mission.chapterKey, missionKey: origin!.mission.key),
                  onAttemptLimit: checks == null
                      ? null
                      : () {
                          onOutcome(TakeOutcome.notUnderstood);
                          speak!.next();
                        },
                  onRecordStart: checks == null ? null : () => onOutcome(null),
                  onTake: checks == null ? (_) => speak!.next() : onOutcome,
                ),
                const SizedBox(height: 6),
                if (outcome != null) TextButton(onPressed: speak!.next, child: Text(outcome == TakeOutcome.understood ? l10n.next : l10n.speechSkip)) else const SpeakingHint(),
              ],
            ],
          );
      }
    }
    return Center(
      child: SingleChildScrollView(
        child: Container(
          width: double.infinity,
          padding: checks != null && speak != null ? const EdgeInsets.all(10) : const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: card,
          child: Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: context.reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: KeyedSubtree(key: ValueKey((step, finished)), child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bars that move while a line plays (decorative).
class _Equalizer extends StatelessWidget {
  const _Equalizer({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 4,
              height: 16,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
            ).withMotion(
              context,
              (a) => a
                  .animate(onPlay: (c) => c.repeat(reverse: true))
                  .scaleY(begin: 0.25, end: 1, alignment: Alignment.bottomCenter, delay: (i * 90).ms, duration: (300 + i * 40).ms, curve: Curves.easeInOut),
            ),
        ],
      ),
    );
  }
}

class _TranscriptLine extends ConsumerWidget {
  const _TranscriptLine({super.key, required this.track, required this.step, required this.current, required this.hidden, required this.onTap});

  final CourseTrackInfo track;
  final AudioStep step;
  final bool current;

  /// The phrase is still to be found from memory: only its meaning is written.
  final bool hidden;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final line = step.expression!;
    final meaning = step.origin?.shortMeaningOf(line) ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: current ? accent.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  switch (step.section) {
                    AudioSection.phraseByPhrase => LucideIcons.repeat2,
                    AudioSection.recall => LucideIcons.brain,
                    AudioSection.conversation || AudioSection.rolePlay => line.byLearner ? LucideIcons.user : LucideIcons.messageCircle,
                  },
                  size: 15,
                  color: current ? accent.primaryText : colors.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: hidden
                      ? Text(
                          meaning,
                          style: TextStyle(fontSize: 14.5, height: 1.3, fontStyle: FontStyle.italic, color: colors.textMuted),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TargetText(expression: line, track: track, fontSize: 15.5),
                            Text(meaning, style: TextStyle(fontSize: 12.5, color: colors.textMuted)),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Toggle extends ConsumerWidget {
  final bool iconOnly;
  const _Toggle({this.iconOnly = false, required this.icon, required this.label, required this.value, required this.onChanged});

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    return Semantics(
      toggled: value,
      label: label,
      button: true,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Container(
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: value ? accent.primaryText : colors.textMuted),
              if (!iconOnly) ...[
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: value ? accent.primaryText : colors.textMuted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
