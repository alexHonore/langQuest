import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/accents.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../adventure/pathway_screen.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/mission_path_screen.dart';
import '../scenes/animated_scene.dart';

/// Learn › the pathway: each chapter is a journey through the course's places. Missions are stops on a winding road:
/// a green check when done, the brand purple (with its place and the stop to take) for the next one, a lock for those
/// ahead. A mission opens once the one before it is completed; a locked one says which mission to finish first.
class MissionsScreen extends ConsumerWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    // An Adventure learner's pathway is the list of episodes, with the practice Home leaves out.
    if (appState.learner.adventure && appState.learner.journey != null && course.missions.isNotEmpty) return const PathwayScreen();
    final colors = appState.colors;
    final l10n = context.l10n;
    final next = appState.nextMission(course);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: l10n.backHome,
                  onPressed: () => context.go('/'),
                  icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(course.track.name(appState.uiLanguage), style: displayStyle(size: 22, color: colors.textPrimary)),
                        Text(l10n.fromLanguage(course.source), style: TextStyle(fontSize: 13, color: colors.textMuted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            for (final chapter in course.chapters) ...[
              const SizedBox(height: 16),
              _ChapterHeader(chapter: chapter, source: course.source, done: chapter.missions.where((m) => appState.progress.isMissionCompleted(m.key)).length),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) => Column(
                  children: [
                    for (final (i, mission) in chapter.missions.indexed)
                      _PathNode(
                        width: box.maxWidth,
                        index: i,
                        isFirst: i == 0,
                        isLast: i == chapter.missions.length - 1,
                        mission: mission,
                        number: course.indexOfMission(mission.key) + 1,
                        completed: appState.progress.isMissionCompleted(mission.key),
                        isNext: next?.key == mission.key,
                        unlocked: appState.isUnlocked(course, mission.key),
                        lockedBy: course.indexOfMission(mission.key) > 0 ? course.missions[course.indexOfMission(mission.key) - 1] : null,
                        source: course.source,
                        previousDone: i > 0 && appState.progress.isMissionCompleted(chapter.missions[i - 1].key),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A chapter: a purple banner with its name and how far the learner is in it, and — for a draft — that nobody has
/// reviewed it yet.
class _ChapterHeader extends ConsumerWidget {
  const _ChapterHeader({required this.chapter, required this.source, required this.done});

  final Chapter chapter;
  final String source;
  final int done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final total = chapter.missions.length;
    const onBrand = Colors.white;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            color: LangQuestColors.brandPrimary,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              const BoxShadow(color: LangQuestColors.brandPrimaryEdge, offset: Offset(0, 4)),
              BoxShadow(color: colors.shadow, blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.chapterLabel(chapter.chapterIndex).toUpperCase(), style: eyebrowStyle(onBrand.withValues(alpha: 0.85))),
              const SizedBox(height: 4),
              Text(chapter.titleIn(source) ?? '', style: displayStyle(size: 22, color: onBrand)),
              const SizedBox(height: 12),
              ExcludeSemantics(
                child: ProgressPill(value: total == 0 ? 0 : done / total, color: Colors.white, track: Colors.white.withValues(alpha: 0.25), height: 8),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.chapterProgress(done, total),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: onBrand.withValues(alpha: 0.92)),
              ),
            ],
          ),
        ),
        if (!chapter.nativeReviewed) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(color: colors.warningSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(LucideIcons.info, size: 16, color: colors.warning),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.draftChapterNotice, style: TextStyle(fontSize: 13, height: 1.35, color: colors.warning)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Where the node of the [index]th mission of a chapter sits across the width (0–1): a gentle S-curve.
double _nodeX(int index) => 0.5 + 0.22 * math.sin(index * math.pi / 2);

const _nodeSize = 68.0;
const _nodeTop = 18.0;

class _PathNode extends ConsumerWidget {
  const _PathNode({
    required this.width,
    required this.index,
    required this.isFirst,
    required this.isLast,
    required this.mission,
    required this.number,
    required this.completed,
    required this.isNext,
    required this.unlocked,
    required this.lockedBy,
    required this.source,
    required this.previousDone,
  });

  final double width;
  final int index;
  final bool isFirst;
  final bool isLast;
  final Mission mission;
  final int number;
  final bool completed;
  final bool isNext;
  final bool unlocked;
  final Mission? lockedBy;
  final String source;
  final bool previousDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final plan = ref.watch(learnPlanProvider(mission.key));
    final stops = plan == null ? const <PathStop>[] : stopsOfPlan(plan, compact: appState.learner.adventure);
    final done = appState.stopsDone(mission.key);
    final checkpoint = isNext ? appState.progress.latestCheckpoint(mission.key, stops) : null;
    final nextActivity = isNext ? (checkpoint?.stop ?? (appState.learner.adventure && done.contains(PathStop.learn) ? PathStop.mission : nextStop(stops, done))) : null;
    final title = mission.titleIn(source) ?? '';
    final sceneId = sceneIdForMission(mission);

    void open() {
      if (unlocked) {
        context.push(nextActivity == null ? '/path/${mission.key}' : MissionPathScreen.routeFor(mission.key, nextActivity, checkpoint: checkpoint));
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.missionLocked(lockedBy?.titleIn(source) ?? '')), duration: const Duration(seconds: 2)));
      }
    }

    final x = _nodeX(index) * width;
    final prevX = isFirst ? x : (_nodeX(index) + _nodeX(index - 1)) / 2 * width;
    final nextX = isLast ? x : (_nodeX(index) + _nodeX(index + 1)) / 2 * width;
    // The picture of the place sits on the side with more room.
    final thumbOnLeft = _nodeX(index) > 0.5 || (_nodeX(index) == 0.5 && index % 4 == 2);
    const thumbW = 104.0;
    const thumbH = 70.0;
    final thumbLeft = thumbOnLeft ? math.max(0.0, x - _nodeSize / 2 - 22 - thumbW) : math.min(width - thumbW, x + _nodeSize / 2 + 22);
    final labelWidth = math.min(176.0, width * 0.5);

    final node = _NodeDisc(completed: completed, isNext: isNext, unlocked: unlocked, number: number);
    final Widget below;
    if (isNext) {
      final nextStopValue = nextActivity ?? PathStop.mission;
      below = SurfaceCard(
        lift: 2,
        tint: colors.accent,
        onTap: open,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.missionLabel(number).toUpperCase(), style: eyebrowStyle(colors.accentText, size: 11.5)),
            const SizedBox(height: 4),
            Text(title, style: displayStyle(size: 19, color: colors.textPrimary)),
            if (stops.isNotEmpty) ...[const SizedBox(height: 10), StopDots(stops: stops, done: done, next: nextActivity)],
            const SizedBox(height: 14),
            LearnPrimaryButton(
              label: checkpoint != null
                  ? l10n.resumeLesson
                  : (done.isEmpty ? l10n.pathStartStop(stopLabel(l10n, nextStopValue)) : l10n.pathContinueStop(stopLabel(l10n, nextStopValue))),
              icon: LucideIcons.play,
              onPressed: open,
            ),
          ],
        ),
      );
    } else {
      below = SizedBox(
        width: labelWidth,
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w700, color: unlocked ? colors.textPrimary : colors.textMuted),
            ),
            if (completed) ...[
              const SizedBox(height: 2),
              Text(
                l10n.missionDone,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: colors.success),
              ),
            ],
          ],
        ),
      );
    }

    return Semantics(
      container: true,
      button: true,
      label:
          '${l10n.missionLabel(number)}. $title${unlocked ? '' : ', ${l10n.lockedSemantics}'}${stops.isEmpty ? '' : '. ${l10n.stopsDoneSemantics(done.where(stops.contains).length, stops.length)}'}',
      excludeSemantics: true,
      child: CustomPaint(
        painter: _RoadPainter(
          from: Offset(prevX, 0),
          node: Offset(x, _nodeTop + _nodeSize / 2),
          toX: nextX,
          isFirst: isFirst,
          isLast: isLast,
          walkedIn: completed || isNext || previousDone,
          walkedOut: completed,
          walked: colors.successFill.withValues(alpha: 0.55),
          ahead: colors.border,
        ),
        child: Stack(
          children: [
            // The place, small: alive for the next mission, still for the others (dimmed while locked).
            Positioned(
              left: thumbLeft,
              top: _nodeTop + _nodeSize / 2 - thumbH / 2,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: unlocked ? 1 : 0.45,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.surface, width: 3),
                      boxShadow: [BoxShadow(color: colors.shadow, blurRadius: 10, offset: const Offset(0, 3))],
                    ),
                    child: RepaintBoundary(
                      child: AnimatedSceneWidget(sceneId: sceneId, height: thumbH, width: thumbW, radius: 13, animate: false, showTitle: false, showTimeToggle: false),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(top: _nodeTop, bottom: isNext ? 26 : 22),
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: x - _nodeSize / 2),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(onTap: open, behavior: HitTestBehavior.opaque, child: node),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (isNext)
                    below
                  else
                    Padding(
                      padding: EdgeInsets.only(left: (x - labelWidth / 2).clamp(0.0, math.max(0.0, width - labelWidth))),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(onTap: open, behavior: HitTestBehavior.opaque, child: below),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A stop on the road: a pressable disc with depth.
class _NodeDisc extends ConsumerWidget {
  const _NodeDisc({required this.completed, required this.isNext, required this.unlocked, required this.number});

  final bool completed;
  final bool isNext;
  final bool unlocked;
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = ref.watch(appStateProvider.select((s) => s.colors));
    final Color face = completed ? colors.successFill : (isNext ? colors.accent : colors.surfaceMuted);
    final Color ink = completed || isNext ? Colors.white : colors.textMuted;
    final disc = Container(
      width: _nodeSize,
      height: _nodeSize,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: face,
        border: isNext ? Border.all(color: Colors.white, width: 3) : null,
        boxShadow: [
          BoxShadow(color: completed || isNext ? CourseAccent.edgeOf(face) : colors.border, offset: const Offset(0, 5)),
          if (isNext) BoxShadow(color: colors.accent.withValues(alpha: 0.35), blurRadius: 0, spreadRadius: 8),
        ],
      ),
      child: completed
          ? const Icon(LucideIcons.check, size: 32, color: Colors.white)
          : isNext
          ? const Icon(LucideIcons.bookOpen, size: 28, color: Colors.white)
          : unlocked
          ? Text('$number', style: displayStyle(size: 22, color: ink))
          : Icon(LucideIcons.lock, size: 24, color: ink),
    );
    if (!isNext) return disc;
    // The next stop breathes, gently (not under reduced motion).
    return disc.withMotion(
      context,
      (a) => a.animate(onPlay: (c) => c.repeat(reverse: true)).scaleXY(begin: 1, end: 1.05, duration: const Duration(milliseconds: 900), curve: Curves.easeInOut),
    );
  }
}

/// The road through one row: from where the previous row left it, down to this row's node, then on to where the next
/// row picks it up. Green where the learner has walked, quiet grey ahead.
class _RoadPainter extends CustomPainter {
  _RoadPainter({
    required this.from,
    required this.node,
    required this.toX,
    required this.isFirst,
    required this.isLast,
    required this.walkedIn,
    required this.walkedOut,
    required this.walked,
    required this.ahead,
  });

  final Offset from;
  final Offset node;
  final double toX;
  final bool isFirst;
  final bool isLast;
  final bool walkedIn;
  final bool walkedOut;
  final Color walked;
  final Color ahead;

  @override
  void paint(Canvas canvas, Size size) {
    Paint road(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    if (!isFirst) {
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx, node.dy * 0.6, node.dx, node.dy * 0.4, node.dx, node.dy);
      canvas.drawPath(path, road(walkedIn ? walked : ahead));
    }
    if (!isLast) {
      final end = Offset(toX, size.height);
      final mid = (size.height - node.dy);
      final path = Path()
        ..moveTo(node.dx, node.dy)
        ..cubicTo(node.dx, node.dy + mid * 0.6, end.dx, size.height - mid * 0.4, end.dx, end.dy);
      canvas.drawPath(path, road(walkedOut ? walked : ahead));
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.from != from || old.node != node || old.toX != toX || old.walkedIn != walkedIn || old.walkedOut != walkedOut || old.walked != walked || old.ahead != ahead;
}

/// The stops of a mission, in order (learn · practise · play · mission): checked when done; the next one stands out.
class StopDots extends ConsumerWidget {
  final List<PathStop> stops;
  final Set<PathStop> done;
  final PathStop? next;
  const StopDots({super.key, required this.stops, required this.done, this.next});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final next = this.next ?? nextStop(stops, done);
    return ExcludeSemantics(
      child: Wrap(
        spacing: 5,
        runSpacing: 6,
        children: [
          for (final stop in stops)
            Container(
              padding: const EdgeInsets.fromLTRB(6, 4, 9, 4),
              decoration: BoxDecoration(
                color: done.contains(stop) ? colors.successSoft : (stop == next ? colors.accentSoft : colors.surfaceMuted),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (done.contains(stop))
                    Icon(LucideIcons.circleCheck, size: 14, color: colors.success)
                  else
                    Container(
                      width: 9,
                      height: 9,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: stop == next ? colors.accent : Colors.transparent,
                        border: Border.all(color: stop == next ? colors.accent : colors.borderStrong, width: 1.5),
                      ),
                    ),
                  const SizedBox(width: 4),
                  // Flexible: at the largest text sizes a chip may be as wide as the card, and its label wraps.
                  Flexible(
                    child: Text(
                      stopLabel(l10n, stop),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: stop == next || done.contains(stop) ? FontWeight.w700 : FontWeight.w500,
                        color: done.contains(stop) ? colors.success : (stop == next ? colors.accentText : colors.textMuted),
                      ),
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
