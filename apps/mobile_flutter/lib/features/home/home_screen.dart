import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart' show Course, contentBundleProvider;
import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_choice.dart';
import '../adventure/journey_screen.dart';
import '../adventure/beginner_lesson.dart';
import '../adventure/story_stage.dart';
import '../adventure/story_widgets.dart';
import '../characters/clay_look.dart';
import '../course_switcher/course_switcher_sheet.dart';
import '../games/game_pool.dart';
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
/// play with. Minimal by owner direction: no greeting heading, no quick-speak.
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

    if (appState.learner.adventure && course.missions.isNotEmpty) {
      final path = appState.learner.journey!;
      final missions = path.itinerary(course);
      final seen = path.visits.where((v) => v.startsWith('episode/')).map((s) => s.substring(8)).toSet();
      final upcoming = missions.where((m) => !seen.contains(m.key) && !appState.progress.isMissionCompleted(m.key)).firstOrNull;
      // A returning beginner can have visits from the previous, harder route.
      // Lead from the basics into the chosen scene even if they tried it then.
      final foundations = path.isBeginner ? BeginnerLesson.foundations(course) : null;
      final hasBasics = foundations != null;
      final basics = hasBasics && path.needsBasics;
      final episode = basics ? missions.first : upcoming ?? next ?? missions.first;
      final previous = missions.where((m) => m.key == seen.lastOrNull).firstOrNull;
      final cafe = missions.where((m) => m.blueprintKey == 'cafe_order_drink').firstOrNull;
      final hasWords = BeginnerLesson.hasDrink(course.track.id);
      final offerFirstWord =
          path.isBeginner &&
          hasWords &&
          cafe != null &&
          (basics || episode != cafe) &&
          (seen.contains(cafe.key) || appState.progress.isMissionCompleted(cafe.key)) &&
          !path.visits.contains('first/${cafe.key}/done');
      final guided = path.guidedOpening(episode);
      final startDrink = guided && episode == cafe && hasWords;
      final inProgress = basics ? path.started(Journey.basicsKey) : guided && path.started(episode.key);
      // Short beginner excerpts have their own ids, outside the mission's
      // full expressions. Reuse the existing review slot for these, too.
      bool needsPractice(BeginnerLesson? lesson) => lesson?.steps.any((s) => path.support.contains(s.model.id)) ?? false;
      bool needsReview(Mission mission) {
        if (mission.expressions.any((e) => path.support.contains(e.id))) return true;
        if (!path.isBeginner || !const {'cafe_order_drink', 'market_ask_price'}.contains(mission.blueprintKey)) return false;
        final guide = ref.watch(learnPlanProvider(mission.key));
        return guide != null && (needsPractice(BeginnerLesson.of(guide)) || needsPractice(BeginnerLesson.of(guide, tea: true)));
      }

      final weak = path.support.isEmpty ? null : missions.where(needsReview).firstOrNull;
      final reviewBasics = hasBasics && !offerFirstWord && (needsPractice(foundations) || (previous == null && weak == null));
      final practice = offerFirstWord ? cafe : weak ?? previous ?? episode;
      final guidedReview = path.guidedOpening(practice);
      final plan = ref.watch(learnPlanProvider(episode.key));
      final full = previous ?? episode;
      final height = MediaQuery.sizeOf(context).height;
      final short = height < 740;
      final due = appState.dueCards(now).length;
      final title = course.track.name(appState.uiLanguage);
      final name = plan == null ? '' : partnerName(plan);
      if (plan != null) {
        final location = sceneTitle(l10n, sceneIdForMission(episode));
        final introductory = '/episode/${episode.key}?basics=1';
        final launch = basics
            ? introductory
            : plan.exchanges.isEmpty
            ? '/learn/${episode.key}/scene'
            : '/episode/${episode.key}';
        void openActivity(BuildContext sheet, String route) {
          Navigator.pop(sheet);
          context.push(route);
        }

        return Scaffold(
          backgroundColor: paperOf(context),
          body: SafeArea(
            bottom: false,
            child: FitPage(
              alignment: Alignment.topCenter,
              padding: EdgeInsets.fromLTRB(short ? 12 : 18, 0, short ? 12 : 18, 6),
              minimumScale: .85,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => showCourseSwitcher(context),
                            style: TextButton.styleFrom(foregroundColor: inkOf(context), padding: EdgeInsets.zero),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(LucideIcons.globe, size: 18),
                                const SizedBox(width: 9),
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(LucideIcons.chevronDown, size: 15),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (streak > 0) _StreakChip(streak),
                      IconButton(onPressed: () => context.push('/account'), tooltip: l10n.settings, icon: const Icon(LucideIcons.settings, size: 21)),
                    ],
                  ),
                  SizedBox(height: short ? 3 : 10),
                  StoryCard(
                    padding: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StoryStage(plan: plan, height: (height * .19).clamp(92.0, 185.0), radius: 0),
                        Padding(
                          padding: EdgeInsets.all(short ? 10 : 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${basics ? l10n.firstBasicsTitle : l10n.storyAct(missions.indexOf(episode) + 1)}   /   $location'.toUpperCase(),
                                style: eyebrowStyle(accentOf(context), size: 12),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                basics ? l10n.firstBasicsWhat : storyTitle(l10n, episode, plan.source),
                                style: displayStyle(size: short ? 20 : 25, color: inkOf(context)),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                basics
                                    ? l10n.firstBasicsGoal
                                    : startDrink
                                    ? l10n.firstCafeGoal
                                    : guided && episode.blueprintKey == 'market_ask_price'
                                    ? l10n.firstPriceGoal
                                    : guided
                                    ? l10n.firstOpening
                                    : storyGoal(l10n, plan),
                                maxLines: short ? 3 : 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15.5, color: mutedOf(context), height: 1.38),
                              ),
                              SizedBox(height: short ? 8 : 14),
                              LearnPrimaryButton(
                                label: inProgress
                                    ? l10n.firstResume
                                    : basics
                                    ? l10n.firstBasics
                                    : startDrink
                                    ? l10n.firstStart
                                    : name.isEmpty
                                    ? l10n.journeyStart
                                    : l10n.storyMeetWho(name),
                                icon: LucideIcons.play,
                                color: storyPurple,
                                onPressed: () => context.push(launch),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: short ? 6 : 10),
                  if (appState.lab != null) const LabEntry(),
                  if (due > 0) ...[
                    const SizedBox(height: 8),
                    ActionRow(
                      key: const ValueKey('home-revise'),
                      icon: LucideIcons.history,
                      tint: colors.amberText,
                      title: l10n.homeReviseTitle,
                      // A session takes twelve phrases at most, at about three a minute.
                      subtitle: l10n.homeReviseDue(due, (due.clamp(1, maxReviewsPerSession) / 3).ceil()),
                      trailing: Container(
                        constraints: const BoxConstraints(minWidth: 26),
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: colors.amber, borderRadius: BorderRadius.circular(13)),
                        child: Text('$due', style: TextStyle(color: colors.onAmber, fontWeight: FontWeight.w700, fontSize: 13.5)),
                      ),
                      onTap: () => context.push('/review'),
                    ),
                  ],
                  if (!basics || offerFirstWord) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => context.push(
                          reviewBasics
                              ? introductory
                              : practice.learnerExpressions.isEmpty
                              ? '/path/${practice.key}'
                              : guidedReview
                              ? '/episode/${practice.key}'
                              : '/episode/${practice.key}?ear=1',
                        ),
                        child: StoryCard(
                          padding: short ? 8 : 12,
                          child: Row(
                            children: [
                              const StoryBadge(LucideIcons.ear),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reviewBasics
                                          ? l10n.firstReview
                                          : offerFirstWord
                                          ? l10n.firstCafeReview
                                          : weak != null
                                          ? l10n.journeyFocus
                                          : guidedReview
                                          ? l10n.storyReplay
                                          : l10n.storyPrep,
                                      style: displayStyle(size: 16, color: inkOf(context)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      reviewBasics
                                          ? l10n.firstBasicsWhat
                                          : offerFirstWord
                                          ? l10n.firstCafeGoal
                                          : guidedReview || weak != null
                                          ? storyTitle(l10n, practice, plan.source)
                                          : l10n.storyPractice,
                                      style: TextStyle(color: mutedOf(context), fontSize: 14, height: 1.35),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(LucideIcons.chevronRight, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: () => context.go('/missions'),
                          icon: const Icon(LucideIcons.map, size: 19),
                          label: Text(l10n.journeyExplore, textAlign: TextAlign.center),
                        ),
                      ),
                      Expanded(
                        child: TextButton.icon(
                          icon: const Icon(LucideIcons.layoutGrid, size: 18),
                          label: Text(l10n.practiceTitle, textAlign: TextAlign.center),
                          onPressed: () => showModalBottomSheet<void>(
                            context: context,
                            useSafeArea: true,
                            isScrollControlled: true,
                            showDragHandle: true,
                            builder: (sheet) => SafeArea(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (hasBasics && !basics && !reviewBasics)
                                      TextButton.icon(
                                        onPressed: () => openActivity(sheet, '/episode/${missions.first.key}?basics=1'),
                                        icon: const Icon(LucideIcons.sprout, size: 18),
                                        label: Text(l10n.firstReview),
                                      ),
                                    ActionRow(
                                      icon: LucideIcons.messagesSquare,
                                      tint: accentOf(context),
                                      title: l10n.storyLesson,
                                      subtitle: full.titleIn(plan.source) ?? l10n.journeyStart,
                                      onTap: () => openActivity(sheet, '/path/${full.key}'),
                                    ),
                                    if (previous != null)
                                      TextButton.icon(
                                        onPressed: () => openActivity(sheet, '/episode/${previous.key}'),
                                        icon: const Icon(LucideIcons.rotateCcw, size: 18),
                                        label: Text(l10n.storyReplay),
                                      ),
                                    const SizedBox(height: 12),
                                    JourneyCard(course: course),
                                    if (cards.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      _ReviewRow(
                                        due: appState.dueCards(now).length,
                                        nextDue: cards.map((c) => c.due).reduce((a, b) => a.isBefore(b) ? a : b),
                                        now: now,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      }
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
