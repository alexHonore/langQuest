import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart' show Course, contentBundleProvider;
import '../../core/content/content_models.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_choice.dart';
import '../adventure/journey_screen.dart';
import '../adventure/story_next.dart';
import '../adventure/story_stage.dart';
import '../adventure/story_widgets.dart';
import '../characters/clay_look.dart';
import '../course_switcher/course_switcher_sheet.dart';
import '../games/game_pool.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/mission_path_screen.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import '../missions/missions_screen.dart' show StopDots;
import '../scenes/animated_scene.dart';

/// The time Home is drawn for. It moves on when the next review falls due and when the app comes back to the front,
/// so the review card and the streak are right for a learner who left Home open or returns the next day.
final homeClockProvider = Provider.autoDispose<DateTime>((ref) {
  final now = ref.watch(clockProvider)();
  final cards = ref.watch(appStateProvider.select((s) => s.progress.cards));
  final upcoming = [
    for (final card in cards.values)
      if (card.due.isAfter(now)) card.due.difference(now),
  ];
  // Look again within the hour at the latest: a long wait would overflow a browser timer, and the day may turn.
  var wait = const Duration(hours: 1);
  for (final gap in upcoming) {
    if (gap < wait) wait = gap;
  }
  final timer = Timer(wait + const Duration(seconds: 1), ref.invalidateSelf);
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(() {
    timer.cancel();
    lifecycle.dispose();
  });
  return now;
});

/// Learn › Home: the course, the streak, the one next thing to do (a hero card with the mission's place), then the
/// way into the pathway, the review queue once there is something in it, and the games once there is something to
/// play with. An Adventure learner gets [_StoryHome]: Melo's greeting, the next episode with its one button, and two
/// tiles (review, pathway).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    final colors = appState.colors;
    final l10n = context.l10n;
    final now = ref.watch(homeClockProvider);
    if (appState.learner.adventure && appState.learner.journey == null) return const JourneyScreen();
    final next = appState.nextMission(course);
    final streak = appState.streak(now);
    final cards = appState.progress.cards.values.toList();
    final chapter = _chapterOf(course, next) ?? course.chapters.first;
    final chapterDone = chapter.missions.where((m) => appState.progress.isMissionCompleted(m.key)).length;

    final story = storyNext(ref, appState, course);
    if (story != null) {
      if (story.plan case final plan?) return _StoryHome(course: course, story: story, plan: plan, streak: streak, due: appState.dueCards(now).length);
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _TopBar(course: course, streak: streak),
            if (appState.learner.adventure) ...[const SizedBox(height: 12), JourneyCard(course: course)],
            const SizedBox(height: 20),
            if (next != null) _NextMissionCard(course: course, mission: next) else const _ChapterDoneCard(),
            const SizedBox(height: 14),
            ActionRow(
              icon: LucideIcons.map,
              tint: colors.accentText,
              title: appState.learner.adventure ? l10n.journeyExplore : l10n.homePathwayTitle,
              subtitle: '${l10n.chapterLabel(chapter.chapterIndex)} · ${l10n.pathwayChapterMissions(chapterDone, chapter.missions.length)}',
              onTap: () => context.go('/missions'),
            ),
            if (cards.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ReviewRow(due: appState.dueCards(now).length, nextDue: cards.map((c) => c.due).reduce((a, b) => a.isBefore(b) ? a : b), now: now),
            ],
            if (appState.lab != null) ...[const SizedBox(height: 12), const LabEntry()],
            // The games, once there is enough to play with (the phrases of a first Learn stop).
            if (ref.watch(gamesAvailableProvider)) ...[
              const SizedBox(height: 12),
              ActionRow(
                icon: LucideIcons.gamepad2,
                tint: colors.cyanText,
                title: l10n.gamesTitle,
                subtitle: l10n.homeGamesBody(ref.watch(gamePoolProvider).length),
                onTap: () => context.go('/play'),
              ),
            ],
            // What the story holds next, under the day's things to do.
            if (next != null && !appState.learner.adventure) _ComingUp(course: course, after: next),
          ],
        ),
      ),
    );
  }
}

Chapter? _chapterOf(Course course, Mission? mission) {
  if (mission == null) return null;
  for (final chapter in course.chapters) {
    if (chapter.missions.any((m) => m.key == mission.key)) return chapter;
  }
  return null;
}

/// Home for an Adventure learner. One screen, one action: the purple button opens the next episode. Under it, what
/// can also be done from here, always in the same place: review what is due, and the pathway (every episode, the
/// basics, practice). Settings are in Progress.
class _StoryHome extends ConsumerWidget {
  const _StoryHome({required this.course, required this.story, required this.plan, required this.streak, required this.due});

  final Course course;
  final StoryNext story;
  final MissionLearnPlan plan;
  final int streak, due;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final height = MediaQuery.sizeOf(context).height;
    final short = height < 740;
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final name = course.track.name(appState.uiLanguage);
    final firstName = appState.learner.firstName;
    final episode = story.episode;
    final title = story.basics ? l10n.firstBasicsWhat : storyTitle(l10n, episode, plan.source);
    final who = partnerName(plan, appState.scriptDisplay);
    final phrases = story.phrases;
    final played = story.missions.where((m) => story.seen.contains(m.key) || appState.progress.isMissionCompleted(m.key)).length;
    final weak = story.weak.length + (story.basicsWeak && !story.basics ? 1 : 0);
    final facts = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: mutedOf(context));

    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        bottom: false,
        child: FitPage(
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          minimumScale: .85,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: short ? 2 : 8),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Semantics(
                        container: true,
                        button: true,
                        label: '${l10n.switchCourse}: $name, ${l10n.fromLanguage(course.source)}',
                        excludeSemantics: true,
                        child: TextButton(
                          onPressed: () => showCourseSwitcher(context),
                          style: TextButton.styleFrom(
                            foregroundColor: inkOf(context),
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.globe, size: 20, color: mutedOf(context)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(LucideIcons.chevronDown, size: 16, color: mutedOf(context)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (streak > 0) _StreakChip(streak),
                ],
              ),
              // Melo greets, in a few words. With the mascot turned off, Home starts at the episode.
              if (appState.learner.mascot) ...[
                SizedBox(height: short ? 0 : 4),
                MeloBubble(
                  bubbleKey: const ValueKey('home-greeting'),
                  title: firstName == null || firstName.isEmpty ? l10n.homeHello : l10n.meloHello(firstName),
                  line: story.fresh
                      ? l10n.homeStartNudge
                      : story.again
                      ? l10n.homeMemoryNudge
                      : l10n.homeContinueNudge,
                  trackId: appState.activeTrackId,
                  size: short ? 80 : 108,
                  lift: short ? 12 : 20,
                ),
              ],
              SizedBox(height: short ? 6 : 10),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: const [BoxShadow(color: Color(0x1a2a2160), blurRadius: 24, offset: Offset(0, 8))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StoryStage(plan: plan, height: (height * (short ? .22 : .27)).clamp(110.0, 228.0), radius: 0),
                    Padding(
                      padding: EdgeInsets.fromLTRB(18, short ? 12 : 16, 18, short ? 14 : 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            (story.basics
                                    ? l10n.firstBasicsTitle
                                    : story.talk
                                    ? '${l10n.storyAct(story.missions.indexOf(episode) + 1)} · ${l10n.storyTalk}'
                                    : story.again
                                    ? '${l10n.storyAct(story.missions.indexOf(episode) + 1)} · ${l10n.storyMemory}'
                                    : l10n.storyAct(story.missions.indexOf(episode) + 1))
                                .toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: eyebrowStyle(accentOf(context), size: 12),
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: displayStyle(size: short ? 21 : 24, color: inkOf(context), height: 1.2, letterSpacing: -.4),
                            ),
                          ),
                          if (who.isNotEmpty || phrases != null) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 16,
                              runSpacing: 4,
                              children: [
                                if (who.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.user, size: 16, color: mutedOf(context)),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: facts.copyWith(fontFamilyFallback: fontFallbackFor(course.track))),
                                      ),
                                    ],
                                  ),
                                if (phrases != null)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.messageCircle, size: 16, color: mutedOf(context)),
                                      const SizedBox(width: 6),
                                      Text(l10n.homePhrases(phrases), style: facts),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                          SizedBox(height: short ? 12 : 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // A conversation that comes back from memory can be passed: the next scene takes its place.
                              if (story.again) ...[
                                StorySquare(
                                  key: const ValueKey('home-skip'),
                                  icon: LucideIcons.skipForward,
                                  label: l10n.skipShort,
                                  onPressed: () => ref.read(appStateProvider.notifier).setJourney(story.path.visit('skip/${episode.key}')),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: TactileButton(
                                  key: const ValueKey('home-continue'),
                                  label: story.fresh ? l10n.homeStart : l10n.homeContinue,
                                  semanticLabel: story.fresh ? l10n.homeStartWhat(title) : l10n.homeContinueWhat(title),
                                  icon: LucideIcons.play,
                                  color: storyPurple,
                                  height: 60,
                                  onPressed: () => context.push(story.launch),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Shown while something is due: a review with nothing in it is not offered.
                    if (due > 0) ...[
                      Expanded(
                        child: _HomeTile(
                          key: const ValueKey('home-revise'),
                          icon: LucideIcons.history,
                          title: l10n.homeReviseTitle,
                          detail: l10n.homeDue(due),
                          warm: true,
                          compact: narrow,
                          onTap: () => context.push('/review'),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      // Orange while a played scene holds a phrase that needed help: it is worth saying again.
                      child: _HomeTile(
                        key: const ValueKey('home-path'),
                        icon: LucideIcons.route,
                        title: l10n.homePath,
                        detail: weak > 0 ? l10n.homeWeak(weak) : '$played / ${story.missions.length}',
                        label: [l10n.homePath, if (weak > 0) l10n.homeWeak(weak), l10n.homePathPlayed(played, story.missions.length)].join('. '),
                        warm: weak > 0,
                        compact: narrow && due > 0,
                        onTap: () => context.go('/missions'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of Home's two tiles: an icon in a tinted disc, a name and a count. Orange is for what is to review, purple
/// for moving on.
class _HomeTile extends StatelessWidget {
  const _HomeTile({super.key, required this.icon, required this.title, required this.detail, required this.onTap, this.label, this.warm = false, this.compact = false});

  final IconData icon;
  final String title, detail;

  /// What a screen reader says, when the count needs words ("2 / 25").
  final String? label;
  final bool warm;

  /// Two tiles side by side on a narrow phone: a smaller disc leaves the names their room.
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: label ?? '$title. $detail',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: compact ? 36 : 44,
                    height: compact ? 36 : 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: warm ? colors.warningSoft : lilacOf(context)),
                    child: Icon(icon, size: compact ? 19 : 22, color: warm ? colors.amberText : accentOf(context)),
                  ),
                  SizedBox(width: compact ? 8 : 12),
                  Expanded(
                    // A name or a count too long for its tile gets smaller: it never loses its end.
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            title,
                            maxLines: 1,
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: inkOf(context)),
                          ),
                        ),
                        const SizedBox(height: 1),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            detail,
                            maxLines: 1,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: warm ? colors.amberText : mutedOf(context)),
                          ),
                        ),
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

class _TopBar extends ConsumerWidget {
  final Course course;
  final int streak;
  const _TopBar({required this.course, required this.streak});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final name = course.track.name(appState.uiLanguage);
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              container: true,
              button: true,
              label: '${l10n.switchCourse}: $name, ${l10n.fromLanguage(course.source)}',
              excludeSemantics: true,
              child: SurfaceCard(
                radius: 18,
                padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                onTap: () => showCourseSwitcher(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The course's emblem, the one its row carries in the course picker.
                    CourseGlyph(accent: accent, glyph: course.track.emblemGlyph, size: 32, fontFallback: fontFallbackFor(course.track)),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: colors.textPrimary),
                          ),
                          Text(
                            l10n.fromLanguage(course.source),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: colors.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(LucideIcons.chevronDown, size: 16, color: colors.textMuted),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        if (streak > 0) ...[_StreakChip(streak), const SizedBox(width: 4)],
        IconButton(
          tooltip: l10n.settings,
          onPressed: () => context.push('/account'),
          icon: Icon(LucideIcons.settings, size: 22, color: colors.textSecondary),
        ),
      ],
    );
  }
}

/// The streak beside the settings gear: a flame and the number of days in a row. Shown once there is one.
class _StreakChip extends ConsumerWidget {
  final int streak;
  const _StreakChip(this.streak);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return Semantics(
      container: true,
      label: context.l10n.streakDays(streak),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: colors.warningSoft, borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.flame, color: colors.amber, size: 19),
            const SizedBox(width: 5),
            Text('$streak', style: displayStyle(size: 17, color: colors.amberText)),
          ],
        ),
      ),
    );
  }
}

/// The hero: the next mission's place (alive), where it sits in the course, how far along it is, and one button.
class _NextMissionCard extends ConsumerWidget {
  final Course course;
  final Mission mission;
  const _NextMissionCard({required this.course, required this.mission});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final plan = ref.watch(learnPlanProvider(mission.key));
    if (plan == null) return const SizedBox.shrink();
    final stops = stopsOfPlan(plan, compact: appState.learner.adventure);
    final done = appState.stopsDone(mission.key);
    final doneCount = done.where(stops.contains).length;
    final checkpoint = appState.progress.latestCheckpoint(mission.key, stops);
    final nextStopValue =
        checkpoint?.stop ?? (appState.learner.adventure && done.contains(PathStop.learn) ? PathStop.mission : nextStop(stops, done)) ?? PathStop.mission;
    final index = course.indexOfMission(mission.key);
    final chapter = _chapterOf(course, mission);
    final sceneId = sceneIdForMission(mission);
    final title = mission.titleIn(course.source) ?? '';
    final eyebrow = [if (chapter != null) l10n.chapterLabel(chapter.chapterIndex), l10n.missionLabel(index + 1)].join(' · ');

    return SurfaceCard(
      padding: EdgeInsets.zero,
      lift: 2,
      clip: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSceneWidget(
            sceneId: sceneId,
            title: sceneTitle(l10n, sceneId),
            height: 164,
            radius: 0,
            showTimeToggle: false,
            child: Stack(
              children: [
                // Who the learner meets in this mission, waiting in the place; Melo beside.
                if (plan.characterName.isNotEmpty)
                  Positioned(
                    right: 18,
                    bottom: 8,
                    child: CharacterBadge(name: plan.characterName, speaking: false, size: 72, look: plan.characterLook),
                  ),
                Positioned(
                  left: plan.characterName.isNotEmpty ? 12 : null,
                  right: plan.characterName.isNotEmpty ? null : 12,
                  bottom: 2,
                  child: MeloWidget(state: MeloState.welcome, courseTrackId: appState.activeTrackId, size: plan.characterName.isNotEmpty ? 56 : 70),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: l10n.homeNextMission,
                  child: Text(eyebrow.toUpperCase(), style: eyebrowStyle(colors.accentText)),
                ),
                const SizedBox(height: 6),
                Text(title, style: displayStyle(size: 24, color: colors.textPrimary)),
                if (mission.sceneNoteIn(course.source) case final note?) ...[
                  const SizedBox(height: 6),
                  Text(
                    note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, height: 1.4, color: colors.textSecondary),
                  ),
                ],
                const SizedBox(height: 14),
                StopDots(stops: stops, done: done, next: nextStopValue),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ExcludeSemantics(
                        child: ProgressPill(value: stops.isEmpty ? 0 : doneCount / stops.length, color: colors.successFill, height: 8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      l10n.homeStepsProgress(doneCount, stops.length),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: doneCount > 0 ? colors.success : colors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                LearnPrimaryButton(
                  label: checkpoint != null
                      ? l10n.resumeLesson
                      : (done.isEmpty ? l10n.pathStartStop(stopLabel(l10n, nextStopValue)) : l10n.pathContinueStop(stopLabel(l10n, nextStopValue))),
                  icon: LucideIcons.play,
                  onPressed: () => context.push(MissionPathScreen.routeFor(mission.key, nextStopValue, checkpoint: checkpoint)),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton.icon(
                    onPressed: () => context.push('/path/${mission.key}'),
                    icon: const Icon(LucideIcons.listChecks, size: 17),
                    label: Text(l10n.homeViewMission),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterDoneCard extends ConsumerWidget {
  const _ChapterDoneCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    return SurfaceCard(
      lift: 2,
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          MeloWidget(state: MeloState.celebrate, courseTrackId: appState.activeTrackId, size: 76),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.homeChapterDone, style: displayStyle(size: 21, color: colors.textPrimary)),
                const SizedBox(height: 4),
                Text(l10n.homeChapterDoneBody, style: TextStyle(fontSize: 14, height: 1.4, color: colors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends ConsumerWidget {
  final int due;
  final DateTime nextDue;
  final DateTime now;
  const _ReviewRow({required this.due, required this.nextDue, required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final local = nextDue.toLocal();
    final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
    final when = sameDay ? DateFormat.Hm(locale).format(local) : DateFormat.MMMEd(locale).format(local);
    return ActionRow(
      icon: LucideIcons.bookOpen,
      tint: colors.amberText,
      title: l10n.homeReviewTitle,
      subtitle: due > 0 ? l10n.reviewsDue(due) : l10n.nextReviewAt(when),
      highlight: due > 0,
      onTap: due > 0 ? () => context.push('/review') : null,
    );
  }
}

/// Opens the course switcher sheet (Home's course chip).
void showCourseSwitcher(BuildContext context) {
  showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (_) => const CourseSwitcherSheet());
}

/// The story's next missions after the one to do now, each with who the learner will meet there: a reason to come
/// back. A preview only (they open in turn, from the pathway).
class _ComingUp extends ConsumerWidget {
  final Course course;
  final Mission after;
  const _ComingUp({required this.course, required this.after});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    final bundle = ref.watch(contentBundleProvider);
    final index = course.indexOfMission(after.key);
    if (index < 0) return const SizedBox.shrink();
    final upcoming = course.missions.skip(index + 1).take(2).toList();
    if (upcoming.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.homeComingUp, style: displayStyle(size: 16, color: colors.textPrimary, bold: false)),
          ),
          const SizedBox(height: 10),
          for (final (i, mission) in upcoming.indexed)
            Builder(
              builder: (context) {
                final who = bundle.characterOf(mission);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      if (who != null)
                        CharacterBadge(
                          name: who.name,
                          speaking: false,
                          size: 44,
                          look: lookOf(who, trackId: course.track.id),
                          showName: false,
                          idle: false,
                        )
                      else
                        SizedBox.square(dimension: 44, child: Icon(LucideIcons.mapPin, color: colors.textMuted)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l10n.missionLabel(index + 2 + i).toUpperCase(), style: eyebrowStyle(colors.textMuted)),
                            Text(
                              mission.titleIn(course.source) ?? '',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: colors.textPrimary),
                            ),
                            if (who != null) Text(l10n.homeWithCharacter(who.name), style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
