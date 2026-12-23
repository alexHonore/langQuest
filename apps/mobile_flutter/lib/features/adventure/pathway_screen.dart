import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart' show Course, contentBundleProvider;
import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_face.dart';
import '../characters/clay_look.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../scenes/animated_scene.dart';
import 'journey_screen.dart';
import 'story_next.dart';
import 'story_widgets.dart';

/// Learn › the pathway, for an Adventure learner: every episode of the route, chapter by chapter (played, the one to
/// do now, to come). It also holds what Home's one button leaves out: the basics again, a played scene said again
/// (as it was, by ear, or as a whole conversation), and the level and goal the route follows. Every episode is open.
class PathwayScreen extends ConsumerStatefulWidget {
  const PathwayScreen({super.key});

  @override
  ConsumerState<PathwayScreen> createState() => _PathwayScreenState();
}

class _PathwayScreenState extends ConsumerState<PathwayScreen> {
  final _now = GlobalKey();
  bool _placed = false;

  /// Once, on arrival: bring the episode to do now into view when it sits further down the route.
  void _place() {
    if (_placed) return;
    _placed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _now.currentContext;
      if (mounted && row != null) Scrollable.ensureVisible(row, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    });
  }

  void _draft() {
    final l = context.l10n;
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
                    child: Icon(LucideIcons.info, size: 20, color: LangQuestColors.of(sheet).warning),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(l.draftChapterNotice, style: TextStyle(fontSize: 15.5, height: 1.4, color: inkOf(sheet))),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              LearnPrimaryButton(label: l.pathGotIt, color: storyPurple, onPressed: () => Navigator.pop(sheet)),
            ],
          ),
        ),
      ),
    );
  }

  /// A scene already played can be said again in more than one way: the learner picks how.
  void _again(StoryNext story, Mission mission, MissionLearnPlan plan, String title) {
    final l = context.l10n;
    final ear = story.byEar(mission, plan);
    final weak = story.weak.contains(mission.key);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) {
        final colors = LangQuestColors.of(sheet);
        void open(String route) {
          Navigator.pop(sheet);
          context.push(route);
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: displayStyle(size: 20, color: inkOf(sheet), letterSpacing: -.3)),
                ),
                if (weak) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(LucideIcons.history, size: 15, color: colors.amberText),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l.journeyFocus,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: colors.amberText),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _Way(
                          key: const ValueKey('again-scene'),
                          icon: LucideIcons.rotateCcw,
                          label: l.storyReplay,
                          warm: weak && ear == null,
                          onTap: () => open(story.routeOf(mission, plan)),
                        ),
                      ),
                      if (ear != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Way(key: const ValueKey('again-ear'), icon: LucideIcons.ear, label: l.pathByEar, warm: weak, onTap: () => open(ear)),
                        ),
                      ],
                      const SizedBox(width: 10),
                      Expanded(
                        child: _Way(
                          key: const ValueKey('again-whole'),
                          icon: LucideIcons.messagesSquare,
                          label: l.storyLesson,
                          onTap: () => open(story.whole(mission)),
                        ),
                      ),
                    ],
                  ),
                ),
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
    final course = app.activeCourse;
    final story = course == null ? null : storyNext(ref, app, course);
    if (course == null || story == null) return const SizedBox.shrink();
    final l = context.l10n;
    final colors = app.colors;
    bool played(Mission m) => story.seen.contains(m.key) || app.progress.isMissionCompleted(m.key);
    // The learner's route decides the order: the chapter met first comes first, and its episodes as they are played.
    final place = {for (final (i, m) in story.missions.indexed) m.key: i};
    int at(Mission m) => place[m.key] ?? story.missions.length;
    final chapters = [
      for (final chapter in course.chapters)
        if (chapter.missions.isNotEmpty) (chapter: chapter, missions: [...chapter.missions]..sort((a, b) => at(a).compareTo(at(b)))),
    ]..sort((a, b) => at(a.missions.first).compareTo(at(b.missions.first)));
    _place();

    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l.backHome,
                    onPressed: () => context.go('/'),
                    icon: Icon(LucideIcons.arrowLeft, color: inkOf(context)),
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(l.homePath, style: displayStyle(size: 22, color: inkOf(context), letterSpacing: -.3)),
                    ),
                  ),
                  // "Hello" and "thank you" again; orange while one of them needed help.
                  if (story.hasBasics && !story.basics)
                    Semantics(
                      container: true,
                      button: true,
                      label: l.firstReview,
                      onTap: () => context.push(story.introductory),
                      excludeSemantics: true,
                      child: TextButton.icon(
                        key: const ValueKey('path-basics'),
                        onPressed: () => context.push(story.introductory),
                        style: TextButton.styleFrom(
                          backgroundColor: story.basicsWeak ? colors.warningSoft : lilacOf(context),
                          foregroundColor: story.basicsWeak ? colors.amberText : accentOf(context),
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsetsDirectional.fromSTEB(11, 0, 14, 0),
                          shape: const StadiumBorder(),
                          visualDensity: VisualDensity.standard,
                          tapTargetSize: MaterialTapTargetSize.padded,
                          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        icon: Icon(story.basicsWeak ? LucideIcons.history : LucideIcons.sprout, size: 17),
                        label: Text(l.firstBasicsTitle),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Not learnt yet, the basics come before any scene.
                    if (story.basics) ...[
                      _PathRow(
                        key: _now,
                        tapKey: const ValueKey('path-now'),
                        thumb: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(color: lilacOf(context), borderRadius: BorderRadius.circular(14)),
                          child: Icon(LucideIcons.sprout, size: 24, color: accentOf(context)),
                        ),
                        title: l.firstBasicsTitle,
                        caption: l.firstBasicsWhat,
                        stand: _Stand.now,
                        label: story.fresh ? l.homeStartWhat(l.firstBasicsTitle) : l.homeContinueWhat(l.firstBasicsTitle),
                        onTap: () => context.push(story.introductory),
                      ),
                      const SizedBox(height: 4),
                    ],
                    for (final entry in chapters) ...[
                      _ChapterCard(
                        chapter: entry.chapter,
                        source: course.source,
                        done: entry.missions.where(played).length,
                        draft: entry.chapter.nativeReviewed ? null : _draft,
                      ),
                      const SizedBox(height: 12),
                      for (final mission in entry.missions)
                        _EpisodeRow(
                          key: !story.basics && mission.key == story.episode.key ? _now : null,
                          course: course,
                          mission: mission,
                          story: story,
                          played: played(mission),
                          again: _again,
                        ),
                      const SizedBox(height: 12),
                    ],
                    // The level, the goal and the minutes a day the route follows.
                    JourneyCard(course: course),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One way to say a played scene again: an icon in a tinted disc over two or three words. Orange marks the way that
/// suits a phrase that needed help.
class _Way extends StatelessWidget {
  const _Way({super.key, required this.icon, required this.label, required this.onTap, this.warm = false});

  final IconData icon;
  final String label;
  final bool warm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: warm ? colors.warning : colors.border, width: warm ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: warm ? colors.warningSoft : lilacOf(context)),
                  child: Icon(icon, size: 22, color: warm ? colors.amberText : accentOf(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w600, color: inkOf(context)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A chapter: its number and name, how many of its episodes were played, and a badge when nobody has reviewed it
/// yet (the badge opens what that means).
class _ChapterCard extends StatelessWidget {
  const _ChapterCard({required this.chapter, required this.source, required this.done, required this.draft});

  final Chapter chapter;
  final String source;
  final int done;
  final VoidCallback? draft;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final l = context.l10n;
    final total = chapter.missions.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 8, 12, 16),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(l.chapterLabel(chapter.chapterIndex).toUpperCase(), style: eyebrowStyle(accentOf(context), size: 12)),
                ),
                if (draft != null)
                  Semantics(
                    container: true,
                    button: true,
                    label: l.pathDraftMore(l.draftChapterNotice),
                    onTap: draft,
                    excludeSemantics: true,
                    child: InkWell(
                      key: ValueKey('path-draft-${chapter.chapterIndex}'),
                      onTap: draft,
                      borderRadius: BorderRadius.circular(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                        child: Center(
                          widthFactor: 1,
                          child: Container(
                            height: 26,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 10, 0),
                            decoration: BoxDecoration(color: colors.warningSoft, borderRadius: BorderRadius.circular(13)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.info, size: 13, color: colors.amberText),
                                const SizedBox(width: 5),
                                Text(
                                  l.pathDraftBadge,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: colors.amberText),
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
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(chapter.titleIn(source) ?? '', style: displayStyle(size: 20, color: inkOf(context), letterSpacing: -.3)),
                ),
                const SizedBox(height: 12),
                Semantics(
                  container: true,
                  label: l.homePathPlayed(done, total),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : done / total,
                            minHeight: 8,
                            backgroundColor: nightOf(context) ? Colors.white12 : const Color(0xffeeecf7),
                            color: colors.successFill,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text('$done/$total', style: displayStyle(size: 14, color: mutedOf(context), bold: false)),
                    ],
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

/// Where a row of the pathway stands for the learner.
enum _Stand {
  /// The one to do now: the purple button.
  now,

  /// Played: a green check, and a way back in.
  done,

  /// Played, with a phrase that needed help: orange, to say again.
  redo,

  /// To come: an outlined button.
  next,
}

/// One row of the pathway: a picture, a name (with a short note under it at most), and where it stands.
class _PathRow extends StatelessWidget {
  const _PathRow({
    super.key,
    this.tapKey,
    required this.thumb,
    required this.title,
    this.caption,
    required this.stand,
    required this.label,
    required this.onTap,
  });

  final Key? tapKey;
  final Widget thumb;
  final String title;
  final String? caption;
  final _Stand stand;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final now = stand == _Stand.now;
    final redo = stand == _Stand.redo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        container: true,
        button: true,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: now ? storyPurple : colors.border, width: now ? 2 : 1),
          ),
          shadowColor: const Color(0x662a2160),
          elevation: now ? 5 : 0,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: tapKey,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 12, 8),
                child: Row(
                  children: [
                    SizedBox(width: 58, height: 56, child: thumb),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w600, color: inkOf(context)),
                          ),
                          if (caption case final caption?) ...[
                            const SizedBox(height: 2),
                            Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: redo ? colors.amberText : mutedOf(context)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    switch (stand) {
                      _Stand.now => Container(
                        width: 44,
                        height: 44,
                        margin: const EdgeInsets.only(bottom: 3),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: storyPurple,
                          boxShadow: [BoxShadow(color: Color(0xff4a39c4), offset: Offset(0, 3))],
                        ),
                        child: const Icon(LucideIcons.play, size: 19, color: Colors.white),
                      ),
                      _Stand.done || _Stand.redo => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(shape: BoxShape.circle, color: redo ? colors.warningSoft : colors.successSoft),
                            child: Icon(redo ? LucideIcons.history : LucideIcons.check, size: 16, color: redo ? colors.amberText : colors.success),
                          ),
                          SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(LucideIcons.rotateCcw, size: 18, color: mutedOf(context)),
                          ),
                        ],
                      ),
                      _Stand.next => Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.border, width: 1.5),
                        ),
                        child: Icon(LucideIcons.play, size: 18, color: mutedOf(context)),
                      ),
                    },
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One episode of the route: its place with who is met there, its name, and where it stands. The one to do now and
/// those to come open straight away; a played one asks how to say it again.
class _EpisodeRow extends ConsumerWidget {
  const _EpisodeRow({super.key, required this.course, required this.mission, required this.story, required this.played, required this.again});

  final Course course;
  final Mission mission;
  final StoryNext story;
  final bool played;
  final void Function(StoryNext story, Mission mission, MissionLearnPlan plan, String title) again;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(learnPlanProvider(mission.key));
    // An episode whose content is not there is not offered.
    if (plan == null) return const SizedBox.shrink();
    final colors = LangQuestColors.of(context);
    final l = context.l10n;
    final title = storyTitle(l, mission, course.source);
    final who = ref.watch(contentBundleProvider).characterOf(mission);
    final weak = story.weak.contains(mission.key);
    final stand = !story.basics && mission.key == story.episode.key
        ? _Stand.now
        : weak
        ? _Stand.redo
        : played
        ? _Stand.done
        : _Stand.next;

    return _PathRow(
      tapKey: ValueKey('path-${mission.key}'),
      thumb: Stack(
        clipBehavior: Clip.none,
        children: [
          RepaintBoundary(
            child: AnimatedSceneWidget(
              sceneId: sceneIdForMission(mission),
              height: 52,
              width: 52,
              radius: 14,
              animate: false,
              showTitle: false,
              showTimeToggle: false,
            ),
          ),
          if (who != null)
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 2),
                  ),
                  child: ClayFace(look: lookOf(who, trackId: course.track.id), size: 26, idle: false),
                ),
              ),
            ),
        ],
      ),
      title: title,
      caption: stand == _Stand.redo ? l.journeyFocus : null,
      stand: stand,
      label: switch (stand) {
        _Stand.now => story.fresh ? l.homeStartWhat(title) : l.homeContinueWhat(title),
        _Stand.redo => '${l.journeyFocus}. ${l.pathReplayWhat(title)}',
        _Stand.done => l.pathReplayWhat(title),
        _Stand.next => l.homeStartWhat(title),
      },
      onTap: switch (stand) {
        _Stand.now => () => context.push(story.launch),
        _Stand.redo || _Stand.done => () => again(story, mission, plan, title),
        _Stand.next => () => context.push(story.routeOf(mission, plan)),
      },
    );
  }
}
