import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_widgets.dart';
import 'scene_words.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';
import 'word_lesson.dart';

/// The topic deck is a starting point. Later lines can introduce new words,
/// different forms, or a fixed expression that cannot be derived word by word.
/// Learn that expression in context before turning on the microphone.
String meaningCheckpoint(Expression line, SpeakerForm form) => 'meaning/${form.name}/${line.id}';

bool needsMeaning(Journey path, MissionLearnPlan plan, Expression line, SpeakerForm form) {
  if (!path.isBeginner || path.visits.contains(meaningCheckpoint(line, form)) || path.independent.contains(line.id)) return false;
  final target = normalizeForCompare(line.text);
  final words = [
    for (final basics in [true, false])
      for (final deck in SceneWords.forScene(plan.track.id, plan.mission.blueprintKey, basics: basics, full: true, form: form))
        if (deck.completedBy(path))
          for (final word in deck.words) normalizeForCompare(word.text),
  ];
  // Don't stop for a second explanation of the drink, or an order made
  // entirely of just-practised chunks. Match whole words, including in RTL.
  if (words.contains(target)) return false;
  if (!line.id.startsWith('beginner/')) return true;
  final join = plan.track.primaryScript.startsWith('Han') ? '' : ' ';
  return !words.any((a) => words.any((b) => '$a$join$b' == target));
}

bool willPrepare(BuildContext context, WidgetRef ref, MissionLearnPlan plan, Expression line) {
  final learner = ref.read(appStateProvider).learner;
  final path = learner.journey;
  return learner.adventure && path != null && path.isBeginner && !skippedVocabulary(context) && needsMeaning(path, plan, line, learner.speakerForm);
}

/// Returns null when the normal turn can proceed. The caller watches appState
/// so confirming the meaning replaces this check with that very same turn.
Widget? prepareExpression(BuildContext context, WidgetRef ref, MissionLearnPlan plan, Expression line, {VoidCallback? ready, bool previewed = false}) {
  ref.watch(appStateProvider.select((app) => app.learner.journey));
  if (!willPrepare(context, ref, plan, line)) return null;
  final key = meaningCheckpoint(line, ref.read(appStateProvider).learner.speakerForm);
  return MeaningCheck(
    key: ValueKey(key),
    plan: plan,
    line: line,
    previewed: previewed,
    done: () {
      final current = ref.read(appStateProvider).learner.journey;
      if (current == null) return;
      ref.read(appStateProvider.notifier).setJourney(current.visit(key));
      ready?.call();
    },
  );
}

class MeaningCheck extends StatefulWidget {
  const MeaningCheck({
    super.key,
    required this.plan,
    required this.line,
    required this.previewed,
    required this.done,
    this.partner = false,
    this.audio,
    this.alternatives = const [],
  });
  final MissionLearnPlan plan;
  final Expression line;
  final bool partner;
  final Widget? audio;
  final List<Expression> alternatives;
  final bool previewed;
  final VoidCallback done;

  @override
  State<MeaningCheck> createState() => _MeaningCheckState();
}

class _MeaningCheckState extends State<MeaningCheck> {
  late final _answer = widget.plan.shortMeaningOf(widget.line);
  late final _options = _choices();
  late bool _quiz = widget.previewed && _options.length > 1;
  String? _picked;
  Timer? _next;

  List<String> _choices() {
    final line = widget.line;
    // A polite expansion of the same order can be a perfectly good
    // translation. Do not offer it as the one "wrong" answer.
    String comparable(String text) => ' ${normalizeForCompare(text.replaceAll(RegExp("[’']"), ' '))} ';
    final answer = comparable(_answer);
    final options = <String>{
      for (final e
          in widget.alternatives.isNotEmpty
              ? widget.alternatives
              : [...widget.plan.phrases, if (widget.partner) ...widget.plan.sceneLines.where((l) => !l.byLearner).map((l) => l.expression)])
        if (e.intentKey != line.intentKey && e.id != line.id && comparable(e.text) != comparable(line.text)) widget.plan.shortMeaningOf(e),
    }..removeWhere((m) => m.isEmpty || comparable(m).contains(answer) || answer.contains(comparable(m)));
    final other = stableShuffle(options.toList(), line.id, (s) => s);
    return stableShuffle([_answer, ...other.take(1)], 'sense/${line.id}', (s) => s);
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _choose(String value) {
    if (_next != null) return;
    setState(() => _picked = value);
    if (value == _answer) _next = Timer(const Duration(milliseconds: 560), widget.done);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = widget.plan;
    final line = widget.line;
    final small = MediaQuery.sizeOf(context).height < 680;
    final gap = SizedBox(height: small ? 10 : 18);
    final hint = plan.literalOf(line);
    final meaning = plan.shortMeaningOf(line);
    final accent = accentOf(context);

    return TurnLayout(
      content: Column(
        key: const ValueKey('learn-expression'),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!small) ...[StoryBadge(storyIcon(plan.mission), warm: true), gap],
          Text(
            _quiz
                ? l.firstMeaning
                : widget.partner
                ? l.practiceHear
                : l.newExpression,
            style: displayStyle(size: small ? 20 : 24, color: inkOf(context)),
            textAlign: TextAlign.center,
          ),
          gap,
          StoryCard(
            padding: small ? 14 : 20,
            child: Column(
              children: [
                TargetText(expression: line, track: plan.track, fontSize: small || line.text.length > 42 ? 19 : 24, textAlign: TextAlign.center),
                if (!_quiz) ...[
                  const SizedBox(height: 8),
                  Text(
                    meaning,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: accent, fontWeight: FontWeight.w600, fontSize: 17),
                  ),
                  if (hint != null && hint.length < 96) ...[
                    const SizedBox(height: 10),
                    Text(
                      '${l.literalLabel} · $hint',
                      style: TextStyle(color: mutedOf(context), fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (widget.audio == null && !line.id.startsWith('visit/') && !line.id.startsWith('beginner/') && !line.personal)
                    ListenButtons(text: line.text, expressionId: line.id, locale: plan.voiceLocale, compact: true),
                ],
                if (widget.audio != null) widget.audio!,
              ],
            ),
          ),
          if (_quiz) ...[
            gap,
            for (final value in _options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: ValueKey(('meaning-option', value)),
                    onPressed: () => _choose(value),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      foregroundColor: _picked != value
                          ? inkOf(context)
                          : value == _answer
                          ? const Color(0xff10b28d)
                          : Theme.of(context).colorScheme.error,
                      backgroundColor: lilacOf(context),
                    ),
                    child: Text(value, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                  ),
                ),
              ),
            if (_picked != null)
              Semantics(
                liveRegion: true,
                child: Text(_picked == _answer ? l.verdictUnderstood : l.abcAgain, style: TextStyle(color: accent)),
              ),
          ],
        ],
      ),
      actions: [
        if (_quiz)
          TextButton.icon(
            onPressed: _next != null
                ? null
                : () => setState(() {
                    _picked = null;
                    _quiz = false;
                  }),
            icon: const Icon(LucideIcons.bookOpen, size: 18),
            label: Text(l.reviewExpression),
          )
        else
          LearnPrimaryButton(
            key: const ValueKey('check-meaning'),
            label: _options.length > 1 ? l.checkMeaning : l.next,
            icon: LucideIcons.arrowRight,
            color: storyPurple,
            onPressed: _options.length > 1 ? () => setState(() => _quiz = true) : widget.done,
          ),
      ],
    );
  }
}
