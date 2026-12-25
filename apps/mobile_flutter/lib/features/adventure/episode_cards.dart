import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/backend/narrator.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart' show EpisodeCredit;
import '../../core/services/lesson_speech.dart';
import '../../core/theme/script_fonts.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../characters/clay_look.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'encounter.dart';
import 'lesson_feedback.dart';
import 'episode.dart';
import 'mission_story.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';

class EpisodeModel extends StatelessWidget {
  const EpisodeModel({super.key, required this.plan, required this.turn, required this.choice, required this.script, required this.select, required this.say, required this.start});
  final MissionLearnPlan plan;
  final EpisodeTurn turn;
  final Expression choice;
  final ScriptDisplay script;
  final ValueChanged<Expression> select;
  final void Function(bool)? say;
  final VoidCallback start;

  Widget _phrase(BuildContext context, WordFocus? focus, double size) {
    final form = writtenAs(script, choice.text, choice.romanization);
    final focusText = form.latinLeads ? focus?.latin : focus?.native;
    final index = focusText == null ? -1 : form.lead.indexOf(focusText);
    if (index < 0 || focusText == null) return TargetText(expression: choice, track: plan.track, fontSize: size, textAlign: TextAlign.center);
    final rtl = plan.track.rtl;
    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: form.lead.substring(0, index)),
              TextSpan(
                text: focusText,
                style: TextStyle(color: accentOf(context), backgroundColor: lilacOf(context)),
              ),
              TextSpan(text: form.lead.substring(index + focusText.length)),
            ],
          ),
          textAlign: TextAlign.center,
          textDirection: !form.latinLeads && rtl ? TextDirection.rtl : TextDirection.ltr,
          style: displayStyle(size: size, color: inkOf(context), height: 1.22).copyWith(fontFamilyFallback: fontFallbackFor(plan.track)),
        ),
        if (form.under case final under?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              under,
              textAlign: TextAlign.center,
              textDirection: form.latinLeads && rtl ? TextDirection.rtl : TextDirection.ltr,
              style: TextStyle(fontSize: size * .68, color: mutedOf(context), fontFamilyFallback: fontFallbackFor(plan.track)),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final small = MediaQuery.sizeOf(context).height < 730;
    final focus = focusOf(plan.track.id, choice);
    final gap = SizedBox(height: small ? 10.0 : 19.0);
    final other = choice != turn.model;
    final note = plan.noteOf(choice) ?? plan.literalOf(choice) ?? (focus == null ? l.storyNote : l.storySwap);
    final summary = note.split(RegExp(r'(?<=[.!?])\s+')).first;
    Widget tile(Expression option) {
      final word = focusOf(plan.track.id, option);
      final selected = choice == option;
      final label = word != null ? (script.latinLeads ? word.latin ?? word.native : word.native) : writtenAs(script, option.text, option.romanization).lead;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: () => select(option),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: StoryCard(
                selected: selected,
                padding: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (MediaQuery.sizeOf(context).width >= 365 && word != null) ...[
                      Icon(option == turn.model ? LucideIcons.coffee : LucideIcons.glassWater, size: 20),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            label,
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: inkOf(context), fontFamilyFallback: fontFallbackFor(plan.track)),
                          ),
                          Text(
                            word == null
                                ? plan.shortMeaningOf(option)
                                : plan.source == 'fr'
                                ? word.fr
                                : word.en,
                            style: TextStyle(fontSize: 13, color: mutedOf(context)),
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

    return TurnLayout(
      top: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          gap,
          StoryCard(
            padding: small ? 12 : 20,
            child: Column(
              children: [
                if (!small) ...[StoryBadge(other ? LucideIcons.glassWater : storyIcon(plan.mission), warm: true), const SizedBox(height: 14)],
                KeyedSubtree(
                  key: ValueKey(choice.id),
                  child: _phrase(context, focus, choice.text.length > 45 || small ? 20 : 27),
                ).withMotion(context, (a) => a.fadeIn(duration: 240.ms).slideY(begin: .16, end: 0, duration: 270.ms)),
                const SizedBox(height: 10),
                Text(
                  plan.shortMeaningOf(choice),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: mutedOf(context), fontSize: 16),
                ),
                if (say != null) ...[const SizedBox(height: 12), StoryAudio(say!, center: true)],
              ],
            ),
          ),
          if (turn.other case final alt?) ...[
            gap,
            Text(focus == null ? l.storyReply : l.storyPickDrink, style: displayStyle(size: 20, color: inkOf(context))),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [tile(turn.model), const SizedBox(width: 10), tile(alt)]),
            ),
          ],
          gap,
          StoryTip(small ? summary : note),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () => dialogueSheet(context, plan, [for (final e in turn.replies) SceneLine(expression: e, speakerName: '')], explain: true),
          label: Text(l.journeyMore),
          icon: const Icon(LucideIcons.chevronDown, size: 17),
        ),
        LearnPrimaryButton(color: storyPurple, label: plan.characterName.isEmpty ? l.journeyTrial : l.storyTryWho(partnerName(plan, script)), icon: LucideIcons.mic, onPressed: start),
      ],
    );
  }
}

class EpisodeRecap extends StatelessWidget {
  const EpisodeRecap({
    super.key,
    required this.plan,
    required this.episode,
    this.script = ScriptDisplay.latinFirst,
    required this.replies,
    required this.report,
    this.earned,
    this.streak = 0,
    this.number,
    this.nextLook,
    required this.retry,
    required this.home,
    required this.next,
    required this.farewell,
    required this.fullDialogue,
    this.talk = false,
  });
  final MissionLearnPlan plan;
  final Episode episode;
  final ScriptDisplay script;
  final List<StoryReply> replies;
  final LessonReview? report;

  /// What this run has just earned, as chips under the outcome, with the days in a row.
  final EpisodeCredit? earned;
  final int streak;
  final VoidCallback retry, home;

  /// The episode that comes next, its place on the route and the face of who is met there.
  final Mission? next;
  final int? number;
  final ClayLook? nextLook;
  final VoidCallback? farewell, fullDialogue;

  /// The scene's whole conversation is the step that comes next ([fullDialogue] opens it): the card announces it
  /// and the way forward leads there, before the next episode.
  final bool talk;
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final conversation = talk ? fullDialogue : null;
    final height = MediaQuery.sizeOf(context).height;
    final small = height < 740;
    final ending = conversationEnding(narrationWords(plan.source) ?? l, plan, episode, replies);
    final alt = episode.turns.last.other?.id == replies.last.line.id;
    final title = replies.last.mode == ReplyMode.deferred
        ? l.reviewReady
        : switch (episode.visit) {
            Visit.cafe => l.storyOrderDone,
            Visit.market => alt ? l.journeyDeclined : l.journeyPurchased,
            Visit.weekend => alt ? l.journeyRescheduled : l.journeyDeclined,
            null => l.storyWin,
          };
    final gap = SizedBox(height: small ? 8.0 : 14.0);
    // The exchange as it ended. A long one, or a short screen, keeps the last reply: the whole of it is one tap away.
    final shown = small || replies.length > 2 || episode.farewell.length > 1 ? [replies.last] : replies;
    final melo = height < 620
        ? 0.0
        : small
        ? 76.0
        : (height * .17).clamp(96.0, 160.0);
    return TurnLayout(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (melo > 0)
            Center(
              child: MeloWidget(state: replies.last.mode == ReplyMode.deferred ? MeloState.happy : MeloState.celebrate, courseTrackId: plan.track.id, size: melo),
            ).withMotion(context, (a) => a.scale(begin: const Offset(.5, .5), curve: Curves.easeOutBack, duration: 520.ms)),
          Semantics(
            header: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: displayStyle(size: small ? 23 : 28, color: inkOf(context)),
            ),
          ),
          if (earned case final earned? when earned.xp > 0 || earned.newCards > 0) ...[gap, EarnedLine(earned, streak: streak)],
          if (episode.farewell.isEmpty && ending != null) ...[
            gap,
            Text(
              ending,
              textAlign: TextAlign.center,
              style: TextStyle(color: mutedOf(context), fontSize: small ? 14 : 15, height: 1.3),
            ),
          ],
          SizedBox(height: small ? 10 : 22),
          for (final reply in shown) ...[
            SaidBubble(reply.line, track: plan.track, fontSize: small ? 16 : 17),
            // How each reply was said: alone and understood in green, to say again in orange, the rest plainly.
            SaidNote(
              switch (reply.mode) {
                ReplyMode.independent => l.storySolo,
                ReplyMode.helped => l.storyHelped,
                ReplyMode.model => l.storyRead,
                ReplyMode.deferred => l.practiceLater,
                ReplyMode.local => l.storyLocal,
                ReplyMode.typed => l.storyTyped,
              },
              icon: switch (reply.mode) {
                ReplyMode.independent => LucideIcons.circleCheck,
                ReplyMode.local => LucideIcons.mic,
                ReplyMode.typed => LucideIcons.keyboard,
                ReplyMode.deferred => LucideIcons.history,
                _ => LucideIcons.lightbulb,
              },
              tone: switch (reply.mode) {
                ReplyMode.independent => StoryTone.good,
                ReplyMode.deferred => StoryTone.again,
                _ => StoryTone.plain,
              },
            ),
            gap,
          ],
          if (episode.farewell.isNotEmpty) ...[
            HeardBubble(plan: plan, lines: episode.farewell, fontSize: small ? 15.5 : 16.5, say: farewell == null ? null : (_) => farewell!()),
            gap,
          ],
          if (report != null) MissionReviewLink(report!),
          if (conversation != null) ...[
            SizedBox(height: small ? 0 : 6),
            NextCard(mission: plan.mission, title: talkTitle(l, plan, script), look: plan.characterLook),
          ] else if (next case final next?) ...[
            SizedBox(height: small ? 0 : 6),
            NextCard(mission: next, title: storyTitle(l, next, plan.source), number: number, look: nextLook),
          ],
          gap,
        ],
      ),
      actions: [
        StoryForward(
          label: l.practiceNext,
          onPressed: conversation ?? home,
          backLabel: l.episodeAgain,
          back: () => storyWays(
            context,
            title: l.storyOptions,
            ways: [
              (key: const ValueKey('again-retry'), icon: LucideIcons.rotateCcw, label: l.storyRetry, warm: false, onTap: retry),
              // The whole conversation is offered here once it is no longer the way forward.
              if (fullDialogue case final full? when conversation == null)
                (key: const ValueKey('again-full'), icon: LucideIcons.messagesSquare, label: l.firstDialogue, warm: false, onTap: full),
              (
                key: const ValueKey('again-script'),
                icon: LucideIcons.scrollText,
                label: l.taleDialogue,
                warm: false,
                onTap: () => dialogueSheet(context, plan, episode.transcript(plan, replies)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
