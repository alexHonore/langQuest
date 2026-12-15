import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart';
import '../../core/layout/fit_page.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../adventure/story_stage.dart';
import '../call/call_portrait.dart' show roleIn;
import '../scenes/animated_scene.dart';
import 'learn_content.dart';
import 'learn_widgets.dart';

/// The cold open of an episode, before its first line: the place, what is happening there, who the learner is about
/// to meet and what they will be able to say by the end. The narrator reads the situation (where narration is on);
/// the place's sound comes in under it.
class EpisodeBriefing extends ConsumerWidget {
  const EpisodeBriefing({super.key, required this.plan, this.titleAction});

  final MissionLearnPlan plan;

  /// A small control after the place's name on the stage (the place's sound button).
  final Widget? titleAction;

  /// An episode is briefed when there is something to say: a situation, or someone to meet.
  static bool briefs(MissionLearnPlan plan) => plan.mission.sceneNoteIn(plan.source) != null || plan.characterName.isNotEmpty;

  /// What the learner will be able to say, by its meaning: the mission's replies (else the learner's own lines), at
  /// most six.
  static List<String> repliesOf(MissionLearnPlan plan) {
    final lines = plan.exchanges.isNotEmpty
        ? [for (final x in plan.exchanges) x.answer]
        : [for (final line in plan.sceneLines.where((l) => l.byLearner)) line.expression];
    return {for (final line in lines) plan.meaningOf(line).trim()}.where((m) => m.isNotEmpty).take(6).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final sceneId = sceneIdForMission(plan.mission);
    final note = plan.mission.sceneNoteIn(plan.source);
    final character = plan.character;
    // A role in the learner's language where the cast has one (an English role would be out of place in French).
    final role = character == null ? '' : roleIn(ref.watch(contentBundleProvider), character.key, '', appState.uiLanguage);
    final replies = appState.learner.adventure ? repliesOf(plan).take(2).toList() : repliesOf(plan);
    final height = appState.learner.adventure
        ? (MediaQuery.sizeOf(context).height * .255).clamp(100.0, 260.0)
        : (MediaQuery.sizeOf(context).height * .23).clamp(140.0, 230.0);
    final label = TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textMuted);

    return FitPage(
      alignment: Alignment.topCenter,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (appState.learner.adventure)
            Stack(
              children: [
                StoryStage(plan: plan, height: height),
                if (titleAction != null) Positioned(top: 6, right: 6, child: titleAction!),
              ],
            )
          else
            AnimatedSceneWidget(
              sceneId: sceneId,
              title: sceneTitle(l10n, sceneId),
              height: height,
              showTimeToggle: false,
              titleAction: titleAction,
              child: plan.characterName.isEmpty
                  ? null
                  : Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          // The character walks in.
                          child: CharacterBadge(name: plan.characterName, speaking: false, size: (height * 0.46).clamp(56.0, 96.0), look: plan.characterLook)
                              .withMotion(
                                context,
                                (a) => a.fadeIn(delay: 300.ms, duration: 500.ms).slideX(begin: 0.4, end: 0, duration: 700.ms, curve: Curves.easeOutCubic),
                              ),
                        ),
                      ),
                    ),
            ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text(plan.mission.titleIn(plan.source) ?? '', style: displayStyle(size: 24, color: colors.textPrimary)),
          ),
          if (note != null) ...[
            const SizedBox(height: 10),
            // The situation, as the narrator reads it.
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              decoration: BoxDecoration(color: colors.surfaceMuted, borderRadius: BorderRadius.circular(14)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(LucideIcons.volume2, size: 18, color: accent.primaryText),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(note, style: TextStyle(fontSize: 15, height: 1.4, color: colors.textPrimary)),
                  ),
                ],
              ),
            ).withMotion(context, (a) => a.fadeIn(duration: 300.ms)),
          ],
          if (!appState.learner.adventure && plan.characterName.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(l10n.briefingMeet, style: label),
            const SizedBox(height: 8),
            Row(
              children: [
                CharacterBadge(name: plan.characterName, speaking: false, size: 48, look: plan.characterLook, showName: false, idle: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.characterName,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: colors.textPrimary),
                      ),
                      if (role.isNotEmpty) Text(role, style: TextStyle(fontSize: 13.5, color: colors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (replies.isNotEmpty && (!appState.learner.adventure || MediaQuery.sizeOf(context).height >= 680)) ...[
            const SizedBox(height: 18),
            Text(l10n.briefingYouWillSay, style: label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, reply) in replies.indexed)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: accent.primary.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      reply,
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: accent.primaryText),
                    ),
                  ).withMotion(context, (a) => a.fadeIn(delay: (120 * i).ms, duration: 260.ms).scaleXY(begin: 0.9, end: 1, duration: 260.ms)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
