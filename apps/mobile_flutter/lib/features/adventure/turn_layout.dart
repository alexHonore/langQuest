import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/typography.dart';
import 'story_widgets.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';

/// Keep the active turn and controls on screen. Long transcripts and language
/// notes live in a separate sheet. Retain access to oversized accessibility text.
class TurnLayout extends StatelessWidget {
  const TurnLayout({super.key, required this.content, required this.actions, this.top = false});
  final bool top;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, size) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: size.maxHeight),
              child: Align(alignment: top ? Alignment.topCenter : Alignment.center, child: content),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: actions),
      ),
    ],
  );
}

void dialogueSheet(BuildContext context, MissionLearnPlan plan, Iterable<SceneLine> lines, {bool explain = false}) {
  final l = context.l10n;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8, maxWidth: 560),
    builder: (context) => SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        children: [
          Text(explain ? l.journeyMore : l.journeyScript, style: Theme.of(context).textTheme.titleLarge),
          if (plan.mission.sceneNoteIn(plan.source) case final note?) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Text(note)),
          for (final line in lines) ...[
            LineBubble(
              expression: line.expression,
              track: plan.track,
              meaning: plan.meaningOf(line.expression),
              byLearner: line.byLearner,
              speakerName: line.speakerName,
              speakerLook: plan.characterLook,
              fontSize: 19,
              footer: ListenButtons(text: line.expression.text, expressionId: line.expression.id, locale: plan.voiceLocale, compact: true),
            ),
            if (plan.noteOf(line.expression) case final note?) Padding(padding: const EdgeInsets.fromLTRB(10, 0, 10, 14), child: Text(note)),
          ],
        ],
      ),
    ),
  );
}

/// One utterance, with a graduated hint. When help fades a learner can always
/// retrieve it, without leaving the conversation or changing their level.
class TurnLine extends ConsumerStatefulWidget {
  const TurnLine({super.key, required this.plan, required this.line, required this.heading, required this.history, this.onHelp, this.byLearner = false, this.allowFade = true});
  final MissionLearnPlan plan;
  final Expression line;
  final String heading;
  final Iterable<SceneLine> history;
  final VoidCallback? onHelp;
  final bool byLearner, allowFade;

  @override
  ConsumerState<TurnLine> createState() => _TurnLineState();
}

class _TurnLineState extends ConsumerState<TurnLine> {
  bool _revealed = false;
  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final l = context.l10n;
    final plan = widget.plan;
    final line = widget.line;
    final course = app.activeCourse;
    final hidden = widget.allowFade && !_revealed && course != null && (app.learner.journey?.fadeHelp(course, line) ?? false);
    final small = MediaQuery.sizeOf(context).height < 680;
    final note = plan.noteOf(line);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.only(top: small ? 4 : 12, bottom: small ? 3 : 10),
          child: Text(
            widget.heading,
            textAlign: TextAlign.center,
            style: displayStyle(size: 15, color: accentOf(context)),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TargetText(
            expression: line,
            track: plan.track,
            fontSize: line.text.length > 42
                ? 20
                : small
                ? 24
                : 29,
            textAlign: TextAlign.center,
          ),
        ),
        if (hidden)
          TextButton.icon(
            onPressed: () {
              widget.onHelp?.call();
              setState(() => _revealed = true);
            },
            icon: const Icon(LucideIcons.eye, size: 17),
            label: Text(l.journeyTranslate),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text(
              plan.shortMeaningOf(line),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, height: 1.3, color: mutedOf(context)),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: ListenButtons(text: line.text, expressionId: line.id, locale: plan.voiceLocale, compact: true),
            ),
            IconButton(
              tooltip: l.journeyScript,
              onPressed: () {
                widget.onHelp?.call();
                dialogueSheet(context, plan, widget.history);
              },
              icon: const Icon(LucideIcons.messagesSquare, size: 19),
            ),
          ],
        ),
        if (!hidden && (note != null || plan.shortMeaningOf(line) != plan.meaningOf(line)))
          TextButton.icon(
            onPressed: () {
              widget.onHelp?.call();
              dialogueSheet(context, plan, widget.history.where((s) => s.expression.id == line.id), explain: true);
            },
            icon: const Icon(LucideIcons.lightbulb, size: 17),
            label: Text(l.journeyMore),
          ),
      ],
    ).withMotion(context, (a) => a.fadeIn(duration: 200.ms).slideX(begin: widget.byLearner ? 0.06 : -0.06, end: 0, duration: 230.ms, curve: Curves.easeOut));
  }
}
