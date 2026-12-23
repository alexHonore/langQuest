import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/backend/server_skills.dart';
import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/learning/srs.dart';
import '../../core/services/app_state.dart';
import '../../core/services/learner_state.dart';
import '../../core/services/speaking_stats.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../audio/audio_screens.dart';
import '../adventure/journey_screen.dart' show levelNames;
import '../adventure/lesson_feedback.dart';
import '../adventure/story_next.dart';
import '../adventure/story_widgets.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_widgets.dart' show sceneIdForMission;
import '../mascot/melo_model.dart';
import '../scenes/animated_scene.dart';

/// Progress shows only what was measured: XP (practice, never proficiency), active days, missions completed, phrases
/// met and how firmly the review schedule holds them, and — once there is any — what was done out loud: takes the
/// server understood, live calls, audio lessons heard. For a course on the learner's account, "What you can do" lists
/// the skills the server has evidence for, on its mastery ladder. No invented word counts or levels.
///
/// Adventure learners get the simplified layout ([_StoryProgress]): the same measures, fewer of them at a glance.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    final accent = appState.accent;
    final colors = appState.colors;
    final l10n = context.l10n;
    final now = ref.watch(clockProvider)();
    final content = ref.watch(contentBundleProvider);
    final progress = appState.progress;
    final streak = appState.streak(now);
    final missionsDone = course.missions.where((m) => progress.isMissionCompleted(m.key)).length;
    final met = <String>{
      for (final m in course.missions)
        if (progress.stopsDone(m.key).contains(PathStop.learn))
          for (final e in buildLearnPlan(mission: m, track: course.track, source: course.source, character: content.characterOf(m)).phrases) e.id,
    };
    // Phrases practised in an Adventure episode have a review card from the moment their episode ends.
    met.addAll(progress.cards.keys);
    final cards = progress.cards.values.toList();
    final journey = appState.learner.journey;
    final episodes = journey == null ? 0 : course.missions.where((m) => journey.visits.contains('episode/${m.key}')).length;
    int count(PhraseStrength s) => cards.where((c) => strengthOf(c) == s).length;
    // On a new device the server may already know what the learner can do: then Progress is not "empty".
    final measured = ref.watch(skillsEnrollmentProvider) != null && (ref.watch(serverSkillsProvider).value?.isNotEmpty ?? false);
    final history = appState.learner.adventure ? ref.watch(lessonHistoryProvider).where((r) => r.course == course.id).toList() : const <LessonReview>[];
    final hasActivity = history.isNotEmpty || appState.learner.xpTotal > 0 || cards.isNotEmpty || met.isNotEmpty || measured;
    final speaking = ref.watch(speakingStatsProvider)[course.id] ?? const SpeakingStat();
    final lessons = ref.watch(audioListenedProvider)[course.id]?.length ?? 0;
    if (appState.learner.adventure) {
      return _StoryProgress(course: course, now: now, streak: streak, cards: cards, met: met.length, episodes: episodes, history: history, speaking: speaking, lessons: lessons);
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(course.track.name(appState.uiLanguage).toUpperCase(), style: eyebrowStyle(accent.primaryText)),
                          const SizedBox(height: 6),
                          Semantics(
                            header: true,
                            child: Text(l10n.progressTitle, style: displayStyle(size: 28, color: colors.textPrimary)),
                          ),
                        ],
                      ),
                    ),
                    // Settings live here: Home keeps to the one next thing to do.
                    IconButton(
                      tooltip: l10n.settings,
                      onPressed: () => context.push('/account'),
                      icon: Icon(LucideIcons.settings, size: 22, color: colors.textSecondary),
                    ),
                  ],
                ),
                if (history.isNotEmpty) LessonHistoryList(history),
                if (!hasActivity) ...[const SizedBox(height: 8), Text(l10n.progressEmpty, style: TextStyle(fontSize: 14, color: colors.textSecondary))],
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _StatTile(icon: LucideIcons.sparkles, iconColor: colors.accentText, label: l10n.xpLabel, value: '${appState.learner.xpTotal}'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatTile(
                          icon: LucideIcons.flame,
                          iconColor: colors.amber,
                          label: l10n.streakTitle,
                          value: '$streak',
                          caption: streak > 0 ? l10n.streakDays(streak) : l10n.streakPaused,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(l10n.xpNote, style: TextStyle(fontSize: 12, color: colors.textMuted)),
                const SizedBox(height: 16),
                _WeekCard(xpByDay: appState.learner.xpByDay, now: now),
                const _CanDoCard(),
                const SizedBox(height: 14),
                GlassContainer(
                  level: GlassLevel.level1,
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.missionsDoneTitle,
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary),
                            ),
                          ),
                          Text(
                            l10n.countOfTotal(missionsDone, course.missions.length),
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: accent.primaryText),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _Bar(fraction: course.missions.isEmpty ? 0 : missionsDone / course.missions.length, color: accent.primary),
                      // An episode is a short visit to a mission's scene: it counts here, not as the mission completed.
                      if (journey != null) ...[
                        const SizedBox(height: 12),
                        _TextRow(label: l10n.episodesPlayed, value: l10n.countOfTotal(episodes, course.missions.length)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GlassContainer(
                  level: GlassLevel.level1,
                  radius: 20,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.phrasesTitle,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      _CountRow(label: l10n.phrasesMet, value: met.length),
                      _CountRow(label: l10n.phrasesInReview, value: cards.length),
                      if (cards.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _StrengthRow(label: l10n.strengthLearning, value: count(PhraseStrength.learning), total: cards.length, color: colors.amber),
                        _StrengthRow(label: l10n.strengthYoung, value: count(PhraseStrength.young), total: cards.length, color: colors.cyan),
                        _StrengthRow(label: l10n.strengthSolid, value: count(PhraseStrength.solid), total: cards.length, color: colors.success),
                        const SizedBox(height: 6),
                        Text(l10n.strengthNote, style: TextStyle(fontSize: 12, color: colors.textMuted)),
                      ],
                    ],
                  ),
                ),
                // Out loud: what the server judged and the calls made, as measured on this device.
                if (speaking.checked > 0 || speaking.calls > 0 || lessons > 0) ...[const SizedBox(height: 14), _SpeakingCard(speaking: speaking, lessons: lessons)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Out loud: the takes the server understood, the live calls and the audio lessons heard, as measured on this device.
class _SpeakingCard extends ConsumerWidget {
  const _SpeakingCard({required this.speaking, required this.lessons});

  final SpeakingStat speaking;
  final int lessons;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    return GlassContainer(
      level: GlassLevel.level1,
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.progressSpeakingTitle,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary),
          ),
          const SizedBox(height: 12),
          if (speaking.checked > 0) ...[
            _TextRow(label: l10n.progressUnderstood, value: l10n.countOfTotal(speaking.understood, speaking.checked)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Bar(fraction: speaking.understood / speaking.checked, color: colors.success),
            ),
          ],
          if (speaking.calls > 0) _TextRow(label: l10n.progressCalls, value: l10n.progressCallsValue(speaking.calls, math.max(1, (speaking.seconds / 60).ceil()))),
          if (lessons > 0) _CountRow(label: l10n.progressLessons, value: lessons),
        ],
      ),
    );
  }
}

/// Progress for an Adventure learner, in the simplified layout: the streak with its week, phrases and episodes as
/// two numbers, the chapter being played and the daily goal. What explains a number waits behind its button; the
/// detailed cards (lesson reviews, measured skills, what was said out loud) wait under "More details".
class _StoryProgress extends ConsumerStatefulWidget {
  const _StoryProgress({
    required this.course,
    required this.now,
    required this.streak,
    required this.cards,
    required this.met,
    required this.episodes,
    required this.history,
    required this.speaking,
    required this.lessons,
  });

  final Course course;
  final DateTime now;
  final int streak, met, episodes, lessons;
  final List<ReviewCard> cards;
  final List<LessonReview> history;
  final SpeakingStat speaking;

  @override
  ConsumerState<_StoryProgress> createState() => _StoryProgressState();
}

class _StoryProgressState extends ConsumerState<_StoryProgress> {
  bool _more = false;

  int _count(PhraseStrength s) => widget.cards.where((c) => strengthOf(c) == s).length;

  /// What stands behind the numbers: how many phrases were met and are in review, how firmly the schedule holds
  /// them, and what XP does and does not measure.
  void _explain() {
    final l10n = context.l10n;
    final cards = widget.cards;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        final colors = LangQuestColors.of(context);
        final small = TextStyle(fontSize: 13, height: 1.4, color: colors.textSecondary);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(l10n.progressHowMeasured, style: displayStyle(size: 20, color: colors.textPrimary)),
                ),
                const SizedBox(height: 14),
                _CountRow(label: l10n.phrasesMet, value: widget.met),
                _CountRow(label: l10n.phrasesInReview, value: cards.length),
                if (cards.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _StrengthRow(label: l10n.strengthLearning, value: _count(PhraseStrength.learning), total: cards.length, color: colors.amber),
                  _StrengthRow(label: l10n.strengthYoung, value: _count(PhraseStrength.young), total: cards.length, color: colors.cyan),
                  _StrengthRow(label: l10n.strengthSolid, value: _count(PhraseStrength.solid), total: cards.length, color: colors.success),
                ],
                const SizedBox(height: 8),
                Text(l10n.strengthNote, style: small),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: colors.border),
                ),
                Text(l10n.xpNote, style: small),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final colors = app.colors;
    final l10n = context.l10n;
    final course = widget.course;
    final cards = widget.cards;
    final ink = inkOf(context);
    final muted = mutedOf(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final story = storyNext(ref, app, course);
    final path = app.learner.journey;
    final solid = _count(PhraseStrength.solid);
    final learning = cards.length - solid;

    final now = widget.now.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - DateTime.monday));
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    bool active(DateTime d) => (app.learner.xpByDay[dayKey(d)] ?? 0) > 0;

    // The chapters in the order of the learner's route, as the pathway lists them; the one being played is drawn.
    bool played(Mission m) => (story?.seen.contains(m.key) ?? false) || app.progress.isMissionCompleted(m.key);
    final place = {for (final (i, m) in (story?.missions ?? const <Mission>[]).indexed) m.key: i};
    int at(Mission m) => place[m.key] ?? place.length;
    final chapters = [
      for (final chapter in course.chapters)
        if (chapter.missions.isNotEmpty) (chapter: chapter, missions: [...chapter.missions]..sort((a, b) => at(a).compareTo(at(b)))),
    ]..sort((a, b) => at(a.missions.first).compareTo(at(b.missions.first)));
    final current = story == null ? null : chapters.where((c) => c.missions.any((m) => m.key == story.episode.key)).firstOrNull;
    final done = story == null ? widget.episodes : course.missions.where(played).length;
    final total = course.missions.length;

    final measured = ref.watch(skillsEnrollmentProvider) != null;
    final hasMore = widget.history.isNotEmpty || measured || widget.speaking.checked > 0 || widget.speaking.calls > 0 || widget.lessons > 0;
    final firstName = app.learner.firstName;
    // Nothing practised yet: there is no streak to call paused.
    final fresh = app.learner.xpTotal == 0;

    BoxDecoration card(double radius) => BoxDecoration(color: colors.surface, border: Border.all(color: colors.border), borderRadius: BorderRadius.circular(radius));
    final label = TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted);
    final caption = TextStyle(fontSize: 12.5, color: muted);
    Widget bar(List<(int, Color)> parts, {double? fraction, Color? fill}) => ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: ColoredBox(
          color: colors.surfaceMuted,
          child: fraction != null
              ? FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: fraction.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(4)),
                  ),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (weight, color) in parts)
                      if (weight > 0) Expanded(flex: weight, child: ColoredBox(color: color)),
                  ],
                ),
        ),
      ),
    );
    Widget number(String value, {String? of}) => Text.rich(
      TextSpan(
        text: value,
        children: [
          if (of != null) TextSpan(text: of, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0, color: muted)),
        ],
      ),
      style: displayStyle(size: 36, color: ink, height: 1, letterSpacing: -.8),
    );
    Widget tile({required IconData icon, required String name, required Widget value, required Widget line, required Widget under, bool opens = false}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: muted),
              const SizedBox(width: 7),
              Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: label)),
              if (opens) Icon(LucideIcons.chevronRight, size: 18, color: muted),
            ],
          ),
          const SizedBox(height: 10),
          value,
          const SizedBox(height: 12),
          line,
          const SizedBox(height: 8),
          under,
        ],
      ),
    );
    // A count with the colour it has in the bar above it.
    Widget legend(Color color, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(text, style: caption)),
      ],
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        // Everything is built at once: the page is short, and a screen reader finds what is below the fold.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l10n.tabProgress, style: displayStyle(size: 28, color: ink, letterSpacing: -.6)),
                    ),
                  ),
                  // Settings live here: Home keeps to the one next thing to do.
                  IconButton(
                    tooltip: l10n.settings,
                    onPressed: () => context.push('/account'),
                    icon: Icon(LucideIcons.settings, size: 22, color: ink),
                  ),
                ],
              ),
              // Melo sums it up in a few words. With the mascot off, the numbers speak for themselves.
              if (app.learner.mascot)
                MeloBubble(
                  bubbleKey: const ValueKey('progress-melo'),
                  state: cards.isEmpty || widget.streak == 0 ? MeloState.welcome : MeloState.happy,
                  trackId: app.activeTrackId,
                  size: 104,
                  lift: 16,
                  titleLines: 2,
                  title: cards.isEmpty ? l10n.progressStart : l10n.progressPhrases(cards.length),
                  // Praise for a streak that is alive; an invitation once it has stopped.
                  line: widget.streak > 0
                      ? (firstName == null || firstName.isEmpty ? l10n.progressGoodWeekPlain : l10n.progressGoodWeek(firstName))
                      : cards.isNotEmpty
                      ? l10n.progressBackAtIt
                      : null,
                ),
              const SizedBox(height: 8),
              // The streak, the practice it counts, and the week day by day.
              Container(
                key: const ValueKey('progress-streak'),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                decoration: card(22),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(color: colors.warningSoft, shape: BoxShape.circle),
                          child: Icon(LucideIcons.flame, size: 22, color: colors.amber),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            container: true,
                            label: widget.streak > 0 || fresh ? l10n.streakDays(widget.streak) : l10n.streakPausedShort,
                            excludeSemantics: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l10n.streakShort(widget.streak), style: displayStyle(size: 21, color: ink, height: 1.1, letterSpacing: -.3)),
                                const SizedBox(height: 2),
                                Text(widget.streak > 0 || fresh ? l10n.streakInARow : l10n.streakPausedShort, style: TextStyle(fontSize: 13, color: muted)),
                              ],
                            ),
                          ),
                        ),
                        // XP count practice, not level: the pill opens what says so.
                        Semantics(
                          container: true,
                          button: true,
                          label: '${l10n.xpCount(app.learner.xpTotal)}. ${l10n.progressHowMeasured}',
                          excludeSemantics: true,
                          child: InkWell(
                            key: const ValueKey('progress-xp'),
                            customBorder: const StadiumBorder(),
                            onTap: _explain,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                              child: Center(
                                widthFactor: 1,
                                child: Container(
                                  height: 34,
                                  padding: const EdgeInsetsDirectional.only(start: 10, end: 12),
                                  decoration: BoxDecoration(color: lilacOf(context), borderRadius: BorderRadius.circular(17)),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(LucideIcons.sparkles, size: 16, color: accentOf(context)),
                                      const SizedBox(width: 6),
                                      Text(l10n.xpCount(app.learner.xpTotal), style: displayStyle(size: 15, color: accentOf(context))),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, box) {
                        final side = ((box.maxWidth - 6 * 8) / 7).clamp(24.0, 34.0);
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final d in days)
                              Flexible(
                                child: Semantics(
                                  container: true,
                                  label: active(d) ? l10n.dayPractised(DateFormat.EEEE(locale).format(d)) : DateFormat.EEEE(locale).format(d),
                                  excludeSemantics: true,
                                  child: Column(
                                    children: [
                                      Container(
                                        width: side,
                                        height: side,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: active(d) ? colors.amber : colors.surfaceMuted,
                                          // Today waits for its mark.
                                          border: d == today && !active(d) ? Border.all(color: colors.amberText, width: 2) : null,
                                        ),
                                        child: active(d) ? Icon(LucideIcons.check, size: 16, color: colors.onAmber) : null,
                                      ),
                                      const SizedBox(height: 6),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          DateFormat.EEEEE(locale).format(d).toUpperCase(),
                                          style: TextStyle(fontSize: 12, fontWeight: d == today ? FontWeight.w700 : FontWeight.w500, color: d == today ? ink : muted),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Phrases in review; what the number means waits behind its button.
                    Expanded(
                      child: Container(
                        key: const ValueKey('progress-phrases'),
                        decoration: card(20),
                        child: Stack(
                          children: [
                            Semantics(
                              container: true,
                              label: '${l10n.phrasesTitle}. ${cards.length}. ${l10n.phrasesLearning(learning)}, ${l10n.phrasesSolid(solid)}',
                              excludeSemantics: true,
                              child: tile(
                                icon: LucideIcons.layers,
                                name: l10n.phrasesTitle,
                                value: number('${cards.length}'),
                                line: bar([(learning, colors.amber), (solid, storyGreen)]),
                                under: Wrap(
                                  spacing: 12,
                                  runSpacing: 3,
                                  children: [legend(colors.amber, l10n.phrasesLearning(learning)), legend(storyGreen, l10n.phrasesSolid(solid))],
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              top: 0,
                              end: 0,
                              child: IconButton(
                                key: const ValueKey('progress-how'),
                                tooltip: l10n.progressHowMeasured,
                                onPressed: _explain,
                                icon: Icon(LucideIcons.circleHelp, size: 18, color: muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Episodes played on the route: the pathway holds them all.
                    Expanded(
                      child: Semantics(
                        container: true,
                        button: true,
                        label: [l10n.episodesTitle, l10n.homePathPlayed(done, total), if (current != null) l10n.chapterOfTotal(chapters.indexOf(current) + 1, chapters.length)].join('. '),
                        excludeSemantics: true,
                        child: Material(
                          color: colors.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: colors.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const ValueKey('progress-episodes'),
                            onTap: () => context.go('/missions'),
                            child: tile(
                              icon: LucideIcons.clapperboard,
                              name: l10n.episodesTitle,
                              value: number('$done', of: ' / $total'),
                              line: bar(const [], fraction: total == 0 ? 0 : done / total, fill: storyGreen),
                              under: Text(current == null ? l10n.homePath : l10n.chapterOfTotal(chapters.indexOf(current) + 1, chapters.length), style: caption),
                              opens: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (current != null && story != null) ...[
                const SizedBox(height: 12),
                // The chapter being played: its scenes in order, the played ones ticked, the next one ringed.
                Semantics(
                  container: true,
                  button: true,
                  label: '${current.chapter.titleIn(course.source) ?? l10n.chapterLabel(current.chapter.chapterIndex)}. ${l10n.homePathPlayed(current.missions.where(played).length, current.missions.length)}',
                  excludeSemantics: true,
                  child: Material(
                    color: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: colors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const ValueKey('progress-chapter'),
                      onTap: () => context.go('/missions'),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    current.chapter.titleIn(course.source) ?? l10n.chapterLabel(current.chapter.chapterIndex),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink),
                                  ),
                                ),
                                Icon(LucideIcons.chevronRight, size: 18, color: muted),
                              ],
                            ),
                            const SizedBox(height: 14),
                            LayoutBuilder(
                              builder: (context, box) {
                                const side = 38.0, least = 10.0;
                                // As many scenes as the row holds, around the one being played.
                                final room = ((box.maxWidth + least) / (side + least)).floor().clamp(1, current.missions.length);
                                final here = current.missions.indexWhere((m) => m.key == story.episode.key);
                                final first = (here - room + 2).clamp(0, current.missions.length - room);
                                final shown = current.missions.sublist(first, first + room);
                                return Row(
                                  mainAxisAlignment: shown.length > 1 ? MainAxisAlignment.spaceBetween : MainAxisAlignment.start,
                                  children: [
                                    for (final m in shown)
                                      SizedBox(
                                        width: side,
                                        height: side,
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          children: [
                                            Container(
                                              foregroundDecoration: m.key == story.episode.key && !story.basics
                                                  ? BoxDecoration(
                                                      borderRadius: BorderRadius.circular(11),
                                                      border: Border.all(color: storyPurple, width: 2.5, strokeAlign: BorderSide.strokeAlignOutside),
                                                    )
                                                  : null,
                                              child: RepaintBoundary(
                                                child: AnimatedSceneWidget(sceneId: sceneIdForMission(m), height: side, width: side, radius: 11, animate: false, showTitle: false, showTimeToggle: false),
                                              ),
                                            ),
                                            if (played(m))
                                              PositionedDirectional(
                                                end: -5,
                                                bottom: -5,
                                                child: Container(
                                                  width: 18,
                                                  height: 18,
                                                  decoration: BoxDecoration(
                                                    color: storyGreen,
                                                    shape: BoxShape.circle,
                                                    border: Border.all(color: colors.surface, width: 2),
                                                  ),
                                                  child: const Icon(LucideIcons.check, size: 10, color: Color(0xff0b3523)),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (path != null) ...[
                const SizedBox(height: 12),
                // The level and the daily time the route was built for: one tap changes them.
                Semantics(
                  container: true,
                  button: true,
                  label: '${l10n.progressGoal('${levelNames(l10n)[path.level.index]} · ${path.minutes} min')}. ${l10n.journeyEdit}',
                  excludeSemantics: true,
                  child: Material(
                    color: colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(color: colors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const ValueKey('progress-goal'),
                      onTap: () => context.push('/journey'),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 62),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(color: lilacOf(context), shape: BoxShape.circle),
                                child: Icon(LucideIcons.target, size: 20, color: accentOf(context)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${levelNames(l10n)[path.level.index]} · ${path.minutes} min',
                                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
                                ),
                              ),
                              Icon(LucideIcons.chevronRight, size: 18, color: muted),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (hasMore) ...[
                const SizedBox(height: 4),
                // Lesson reviews, measured skills and what was said out loud: one tap away, not in the way.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('progress-more'),
                    onPressed: () => setState(() => _more = !_more),
                    style: TextButton.styleFrom(foregroundColor: accentOf(context), minimumSize: const Size(48, 48)),
                    icon: Icon(_more ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18),
                    label: Text(l10n.progressMore, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 14.5, color: accentOf(context))),
                  ),
                ),
                if (_more) ...[
                  if (widget.history.isNotEmpty) LessonHistoryList(widget.history),
                  const _CanDoCard(),
                  if (widget.speaking.checked > 0 || widget.speaking.calls > 0 || widget.lessons > 0) ...[
                    const SizedBox(height: 14),
                    _SpeakingCard(speaking: widget.speaking, lessons: widget.lessons),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "What you can do": the skills the server measured for the active course, strongest first, each on the four-step
/// mastery ladder (emerging → practised → independent → durable) with the number of observations behind it. Shown
/// only for a course on the learner's account; nothing while signed out.
class _CanDoCard extends ConsumerStatefulWidget {
  const _CanDoCard();

  @override
  ConsumerState<_CanDoCard> createState() => _CanDoCardState();
}

class _CanDoCardState extends ConsumerState<_CanDoCard> {
  var _explained = false;

  static String levelOf(AppLocalizations l10n, Mastery m) => switch (m) {
    Mastery.notAttempted => '',
    Mastery.emerging => l10n.masteryEmerging,
    Mastery.practiced => l10n.masteryPracticed,
    Mastery.independent => l10n.masteryIndependent,
    Mastery.durable => l10n.masteryDurable,
  };

  static String hintOf(AppLocalizations l10n, Mastery m) => switch (m) {
    Mastery.notAttempted => '',
    Mastery.emerging => l10n.masteryHintEmerging,
    Mastery.practiced => l10n.masteryHintPracticed,
    Mastery.independent => l10n.masteryHintIndependent,
    Mastery.durable => l10n.masteryHintDurable,
  };

  @override
  Widget build(BuildContext context) {
    // Signed out, or a course not on the account: nothing to show (no empty card, no loading row).
    if (ref.watch(skillsEnrollmentProvider) == null) return const SizedBox.shrink();
    final skills = ref.watch(serverSkillsProvider);
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final content = ref.watch(contentBundleProvider);
    final language = appState.uiLanguage;
    final muted = TextStyle(fontSize: 13, height: 1.4, color: colors.textMuted);

    final list = skills.value;
    final List<Widget> body;
    if (list != null) {
      body = list.isEmpty
          ? [Text(l10n.progressCanDoEmpty, style: muted)]
          : [
              for (final skill in list)
                _SkillRow(
                  name: content.skill(skill.key)?.name(language) ?? skill.key,
                  cefr: content.skill(skill.key)?.cefr ?? '',
                  level: levelOf(l10n, skill.mastery),
                  step: skill.step,
                  evidence: l10n.progressEvidenceCount(skill.evidence),
                ),
            ];
    } else if (skills.hasError && (!skills.isLoading || skills.retrying)) {
      // Failed: said at once, while the provider keeps retrying on its own; Try again reloads now.
      body = [
        Text(l10n.progressCanDoFailed, style: muted),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: () => ref.invalidate(serverSkillsProvider),
            child: Text(
              l10n.callTryAgain,
              style: TextStyle(fontWeight: FontWeight.w700, color: accent.primaryText),
            ),
          ),
        ),
      ];
    } else {
      body = [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: colors.textMuted)),
          ),
        ),
      ];
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GlassContainer(
        level: GlassLevel.level1,
        radius: 20,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(
                l10n.progressCanDoTitle,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: 4),
            Text(l10n.progressCanDoNote, style: TextStyle(fontSize: 12.5, height: 1.4, color: colors.textSecondary)),
            const SizedBox(height: 12),
            ...body,
            if (skills.value?.isNotEmpty ?? false) ...[
              const SizedBox(height: 2),
              Semantics(
                container: true,
                button: true,
                expanded: _explained,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _explained = !_explained),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.progressHowMeasured,
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: accent.primaryText),
                          ),
                        ),
                        Icon(_explained ? LucideIcons.chevronUp : LucideIcons.chevronDown, size: 18, color: accent.primaryText),
                      ],
                    ),
                  ),
                ),
              ),
              if (_explained) ...[
                for (final m in Mastery.values.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: _Ladder(step: m.index),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '${levelOf(l10n, m)} · ',
                                  style: TextStyle(fontWeight: FontWeight.w700, color: colors.textPrimary),
                                ),
                                TextSpan(text: hintOf(l10n, m)),
                              ],
                            ),
                            style: TextStyle(fontSize: 13, height: 1.4, color: colors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(l10n.progressHowMeasuredNote, style: muted),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// One skill: its name and CEFR band, then the ladder, the level and the evidence. One semantics node.
class _SkillRow extends ConsumerWidget {
  const _SkillRow({required this.name, required this.cefr, required this.level, required this.step, required this.evidence});

  final String name;
  final String cefr;
  final String level;
  final int step;
  final String evidence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    // Its own node (the card is one list item, which would otherwise merge every row into one label).
    return Semantics(
      container: true,
      label: context.l10n.progressSkillLabel(name, level, step, evidence),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.3, color: colors.textPrimary),
                  ),
                ),
                if (cefr.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: colors.border),
                    ),
                    child: Text(
                      cefr,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: colors.textMuted),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                _Ladder(step: step),
                const SizedBox(width: 10),
                Flexible(
                  child: Text('$level · $evidence', style: TextStyle(fontSize: 12.5, color: colors.textSecondary)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Four segments, the first [step] lit: emerging, practised, independent, durable.
class _Ladder extends ConsumerWidget {
  const _Ladder({required this.step});

  final int step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final lit = [colors.amber, colors.cyan, colors.success, colors.success];
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 4; i++)
            Container(
              width: 16,
              height: 6,
              margin: EdgeInsetsDirectional.only(end: i == 3 ? 0 : 3),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: i < step ? lit[step - 1] : colors.surfaceMuted),
            ),
        ],
      ),
    );
  }
}

class _StatTile extends ConsumerWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? caption;
  const _StatTile({required this.icon, required this.iconColor, required this.label, required this.value, this.caption});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return SurfaceCard(
      lift: 1,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: icon, color: iconColor, size: 32),
              const SizedBox(width: 8),
              Flexible(child: Text(label.toUpperCase(), style: eyebrowStyle(colors.textMuted, size: 11))),
            ],
          ),
          const SizedBox(height: 10),
          Text(value, style: displayStyle(size: 30, color: colors.textPrimary)),
          if (caption != null) Text(caption!, maxLines: 2, style: TextStyle(fontSize: 12, color: colors.textSecondary)),
        ],
      ),
    );
  }
}

class _WeekCard extends ConsumerWidget {
  final Map<String, int> xpByDay;
  final DateTime now;
  const _WeekCard({required this.xpByDay, required this.now});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final today = DateTime(now.toLocal().year, now.toLocal().month, now.toLocal().day);
    final monday = today.subtract(Duration(days: today.weekday - DateTime.monday));
    final days = [for (var i = 0; i < 7; i++) DateTime(monday.year, monday.month, monday.day + i)];
    return GlassContainer(
      level: GlassLevel.level1,
      radius: 20,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.thisWeek,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textPrimary),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in days)
                Flexible(
                  child: Builder(
                    builder: (context) {
                      final active = (xpByDay[dayKey(d)] ?? 0) > 0;
                      final isToday = d == today;
                      final label = DateFormat.E(locale).format(d);
                      return Semantics(
                        label: '${DateFormat.MMMMEEEEd(locale).format(d)}${active ? ' ✓' : ''}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: active ? colors.amber : colors.surfaceMuted,
                                border: isToday ? Border.all(color: colors.amberText, width: 2) : null,
                              ),
                              child: Icon(active ? LucideIcons.check : LucideIcons.circle, size: 15, color: active ? colors.onAmber : colors.textMuted),
                            ),
                            const SizedBox(height: 6),
                            // Large text sizes: the day's name shrinks to fit its seventh of the row.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                                  color: isToday ? colors.textPrimary : colors.textMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends ConsumerWidget {
  final double fraction;
  final Color color;
  const _Bar({required this.fraction, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: fraction.clamp(0.0, 1.0),
        minHeight: 6,
        backgroundColor: colors.surfaceMuted,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }
}

class _CountRow extends ConsumerWidget {
  final String label;
  final int value;
  const _CountRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13.5, color: colors.textSecondary)),
          ),
          Text(
            '$value',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: colors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _TextRow extends ConsumerWidget {
  final String label;
  final String value;
  const _TextRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: TextStyle(fontSize: 13.5, color: colors.textSecondary)),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: colors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _StrengthRow extends ConsumerWidget {
  final String label;
  final int value;
  final int total;
  final Color color;
  const _StrengthRow({required this.label, required this.value, required this.total, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textPrimary),
                ),
              ),
              Text(
                '$value',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          _Bar(fraction: total == 0 ? 0 : value / total, color: color),
        ],
      ),
    );
  }
}
