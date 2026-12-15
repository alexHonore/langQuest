import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/audio/sound_effects.dart';
import '../../core/backend/server_voice.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_widgets.dart';
import 'beginner_lesson.dart';
import 'lesson_practice.dart';
import 'meaning_check.dart';
import 'practice_speech.dart';
import 'scene_words.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';

/// One mounted activity at a time. Speech, timers and hints never carry over
/// from a previous prompt, even if the following step uses the same phrase.
class PracticeWorkshop extends ConsumerStatefulWidget {
  const PracticeWorkshop({
    super.key,
    required this.plan,
    required this.step,
    required this.index,
    required this.total,
    required this.sound,
    required this.skip,
  });
  final MissionLearnPlan plan;
  final PracticeStep step;
  final int index, total;
  final bool sound;
  final VoidCallback skip;

  @override
  ConsumerState<PracticeWorkshop> createState() => _PracticeWorkshopState();
}

class _PracticeWorkshopState extends ConsumerState<PracticeWorkshop> {
  late final SpeechService _speech;
  late final ClipPlayer? _player;
  bool _show = false, _finished = false;
  PracticeStep get step => widget.step;
  MissionLearnPlan get plan => widget.plan;
  Expression get line => step.line!;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    if (_player case final player?) _speech.addStopListener(player.stop);
    if (widget.sound && (step.kind == PracticeKind.listen || step.kind == PracticeKind.meaning)) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
        if (mounted && !_finished) _listen(voice)?.call(false);
      });
    }
  }

  void Function(bool)? _listen(LineVoice? voice) {
    if (line.personal) return null;
    // A spoken word card (`word/…`, see `LessonPractice`) is no course line: its own bundled clip.
    final file = BeginnerLesson.assetOf(line) ?? (line.id.startsWith('word/') ? wordClip(plan.track.id, line.text) : null);
    if (file != null && _player != null) {
      return (slow) {
        _speech.stop();
        _player.play(bundledClipUrl(file), rate: slow ? .55 : .88);
      };
    }
    final id = line.id.startsWith('visit/') || line.id.startsWith('word/') ? null : line.id;
    if (voice == null || !voice.canSay(expressionId: id)) return null;
    return (slow) {
      _speech.stop();
      voice.say(text: line.text, expressionId: id, slow: slow);
    };
  }

  @override
  void dispose() {
    _speech.stop();
    if (_player case final player?) {
      _speech.removeStopListener(player.stop);
      player.dispose();
    }
    super.dispose();
  }

  void _done({bool deferred = false}) {
    if (_finished || !mounted) return;
    _finished = true;
    _speech.stop();
    final learner = ref.read(appStateProvider).learner;
    var path = learner.journey!.visit(step.key);
    if (step.kind == PracticeKind.meaning) path = path.visit(meaningCheckpoint(line, learner.speakerForm));
    if (deferred && step.kind == PracticeKind.say) path = path.selfCheck(line.id, matched: false);
    ref.read(appStateProvider.notifier).setJourney(path);
  }

  void _feedback(bool correct) {
    if (widget.sound) ref.read(soundEffectsProvider).play(correct ? Sfx.correct : Sfx.wrong);
  }

  Widget _activity() {
    final l = context.l10n;
    if (step.kind == PracticeKind.match) return _MatchWords(plan: plan, step: step, done: _done, feedback: _feedback);
    final listen = _listen(ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value);
    final audio = listen == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FittedBox(fit: BoxFit.scaleDown, child: StoryAudio(listen, center: true)),
          );
    if (step.kind == PracticeKind.build) return _Arrange(plan: plan, step: step, done: _done, feedback: _feedback, audio: audio);
    if (step.kind == PracticeKind.meaning || step.kind == PracticeKind.listen) {
      return MeaningCheck(
        plan: plan,
        line: line,
        previewed: false,
        partner: step.kind == PracticeKind.listen,
        audio: audio,
        alternatives: step.words,
        done: _done,
      );
    }
    final recall = step.kind == PracticeKind.remember;
    final small = MediaQuery.sizeOf(context).height < 680;
    return TurnLayout(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step.picture case final art?)
            Image.asset('assets/words/$art.png', height: small ? 74 : 106, excludeFromSemantics: true)
          else
            StoryBadge(recall ? LucideIcons.brain : LucideIcons.mic, warm: true),
          const SizedBox(height: 14),
          _Title(
            recall
                ? l.practiceRemember
                : hasPlaceholder(line) && !line.personal
                ? l.practicePrefix
                : step.kind == PracticeKind.keyword
                ? l.rehearseWord
                : l.rehearseLine,
          ),
          const SizedBox(height: 16),
          StoryCard(
            child: Column(
              children: [
                if (!recall || _show) ...[
                  TargetText(expression: line, track: plan.track, fontSize: small || line.text.length > 36 ? 21 : 26, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                ],
                Text(
                  plan.shortMeaningOf(line),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: accentOf(context), fontSize: recall ? 21 : 17, fontWeight: FontWeight.w600),
                ),
                if (!recall || _show)
                  audio
                else
                  TextButton.icon(
                    key: const ValueKey('practice-hint'),
                    onPressed: () => setState(() => _show = true),
                    icon: const Icon(LucideIcons.lightbulb, size: 18),
                    label: Text(l.practiceReveal),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [PracticeSpeech(plan: plan, line: line, done: _done, onLimit: () => _done(deferred: true))],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 540),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: l.close,
                      onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                      icon: const Icon(LucideIcons.x, size: 21),
                    ),
                    Expanded(
                      child: Text(
                        l.practiceTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: inkOf(context), fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('skip-workshop'),
                      onPressed: widget.skip,
                      child: Text(l.arrivalSkip, style: TextStyle(color: accentOf(context))),
                    ),
                  ],
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    color: const Color(0xff15ac8f),
                    backgroundColor: lilacOf(context),
                    value: (widget.index + 1) / widget.total,
                  ),
                ),
                Expanded(
                  child: _activity().withMotion(context, (a) => a.fadeIn(duration: 170.ms).slideY(begin: .02, end: 0, duration: 170.ms)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    liveRegion: true,
    child: Text(
      title,
      textAlign: TextAlign.center,
      style: displayStyle(size: MediaQuery.sizeOf(context).height < 680 ? 21 : 25, color: inkOf(context)),
    ),
  );
}

class _MatchWords extends StatefulWidget {
  const _MatchWords({required this.plan, required this.step, required this.done, required this.feedback});
  final MissionLearnPlan plan;
  final PracticeStep step;
  final VoidCallback done;
  final ValueChanged<bool> feedback;

  @override
  State<_MatchWords> createState() => _MatchWordsState();
}

class _MatchWordsState extends State<_MatchWords> {
  late PairsState _game;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final pairs = [for (final line in widget.step.words) (id: line.id, phrase: practiceText(widget.plan, line), meaning: widget.plan.shortMeaningOf(line))];
    _game = PairsState.start(pairs, widget.step.key);
    if (_game.phrases.indexed.every((p) => _game.meanings[p.$1].pairId == p.$2.pairId)) {
      _game = PairsState(phrases: _game.phrases, meanings: [..._game.meanings.skip(1), _game.meanings.first]);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _pick(PairsCard card) {
    if (_game.finished || _game.matched.contains(card.pairId)) return;
    _timer?.cancel();
    final count = _game.matched.length;
    setState(() => _game = _game.tap(card));
    if (_game.matched.length > count || _game.wrongKeys.isNotEmpty) widget.feedback(_game.wrongKeys.isEmpty);
    if (_game.finished) {
      _timer = Timer(const Duration(milliseconds: 650), widget.done);
    } else if (_game.wrongKeys.isNotEmpty) {
      _timer = Timer(const Duration(milliseconds: 850), () => setState(() => _game = _game.clearWrong()));
    }
  }

  Widget _card(PairsCard card) {
    final active = _game.selected == card;
    final matched = _game.matched.contains(card.pairId);
    final wrong = _game.wrongKeys.contains(card.key);
    final color = matched
        ? const Color(0xff109d81)
        : wrong
        ? const Color(0xffd45558)
        : accentOf(context);
    final highlighted = active || wrong || matched;
    final line = widget.step.words.firstWhere((e) => e.id == card.pairId);
    return Expanded(
      child: Semantics(
        selected: active,
        child: Material(
          color: highlighted
              ? color.withValues(alpha: .1)
              : nightOf(context)
              ? lilacOf(context)
              : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(width: highlighted ? 2 : 1, color: highlighted ? color : color.withValues(alpha: .2)),
          ),
          child: InkWell(
            key: ValueKey('pair-${card.key}'),
            borderRadius: BorderRadius.circular(18),
            onTap: matched ? null : () => _pick(card),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height < 680 ? 65 : 84),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (matched || wrong)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: Icon(matched ? LucideIcons.check : LucideIcons.x, size: 16, color: color),
                      ),
                    Flexible(
                      child: card.side == PairSide.phrase
                          ? TargetText(expression: line, track: widget.plan.track, fontSize: 17, textAlign: TextAlign.center)
                          : Text(
                              card.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: inkOf(context)),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TurnLayout(
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (MediaQuery.sizeOf(context).height > 700) ...[const StoryBadge(LucideIcons.link, warm: true), const SizedBox(height: 12)],
        _Title(context.l10n.practiceMatch),
        const SizedBox(height: 20),
        for (final (i, card) in _game.phrases.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_card(card), const SizedBox(width: 10), _card(_game.meanings[i])]),
            ),
          ),
      ],
    ),
    actions: [
      SizedBox(
        height: 42,
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Text(
              _game.finished
                  ? context.l10n.verdictUnderstood
                  : _game.wrongKeys.isNotEmpty
                  ? context.l10n.practiceTry
                  : '',
              style: TextStyle(color: accentOf(context), fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Arrange extends StatefulWidget {
  const _Arrange({required this.plan, required this.step, required this.done, required this.feedback, required this.audio});
  final MissionLearnPlan plan;
  final PracticeStep step;
  final VoidCallback done;
  final ValueChanged<bool> feedback;
  final Widget audio;

  @override
  State<_Arrange> createState() => _ArrangeState();
}

class _ArrangeState extends State<_Arrange> {
  late final _original = shuffledTiles(widget.step.tiles, widget.step.key);
  late TilesState _tiles = _original;
  late bool _gap = _tiles.answer.length > 2;
  late final int _blank = _tiles.answer.length ~/ 2;
  bool _show = false;
  String? _picked;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _choose(TileItem tile) {
    if (_timer != null) return;
    if (_gap) {
      setState(() => _picked = tile.text);
      final correct = tile.text == _tiles.answer[_blank];
      widget.feedback(correct);
      if (correct) {
        _timer = Timer(const Duration(milliseconds: 650), () {
          setState(() {
            _timer = null;
            _gap = false;
            _picked = null;
            _show = false;
          });
        });
      }
    } else {
      setState(() => _tiles = _tiles.isPlaced(tile) ? _tiles.remove(tile) : _tiles.place(tile));
    }
  }

  void _check() {
    if (_timer != null) return;
    setState(() => _tiles = _tiles.check());
    final correct = _tiles.verdict == TilesVerdict.correct;
    widget.feedback(correct);
    if (correct) _timer = Timer(const Duration(milliseconds: 650), widget.done);
  }

  Widget _piece(TileItem tile, bool placed) {
    final failed = _gap && _picked == tile.text && _picked != _tiles.answer[_blank];
    final error = Theme.of(context).colorScheme.error;
    final accent = accentOf(context);
    return OutlinedButton(
      key: ValueKey('${placed ? 'placed' : 'tile'}-${tile.index}'),
      onPressed: () => _choose(tile),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        foregroundColor: failed
            ? error
            : placed
            ? accent
            : inkOf(context),
        side: BorderSide(color: failed ? error : accent.withValues(alpha: placed ? .75 : .25)),
        backgroundColor: placed || nightOf(context) ? lilacOf(context) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
      child: Text(tile.text, textAlign: TextAlign.center),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final plan = widget.plan;
    final line = widget.step.line!;
    final small = MediaQuery.sizeOf(context).height < 680;
    final dir = plan.track.rtl && practiceText(plan, line) == line.text ? TextDirection.rtl : TextDirection.ltr;
    final correct = _timer != null;
    final wrong = _gap ? _picked != null && !correct : _tiles.verdict == TilesVerdict.wrong;
    final answer = _tiles.answer;
    final choices = <String>{};
    final gap = SizedBox(height: small ? 10 : 18);
    return TurnLayout(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Title(_gap ? l.practiceFill : l.practiceBuild),
          gap,
          Text(
            plan.shortMeaningOf(line),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: small ? 17 : 19, fontWeight: FontWeight.w600, color: accentOf(context)),
          ),
          gap,
          StoryCard(
            padding: 12,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 62, minWidth: double.infinity),
              child: Center(
                child: _gap
                    ? Text(
                        [
                          for (final (i, s) in answer.indexed)
                            if (i != _blank || correct) s else '____',
                        ].join(' '),
                        textDirection: dir,
                        textAlign: TextAlign.center,
                        style: displayStyle(size: 21, color: inkOf(context)),
                      )
                    : _tiles.placed.isEmpty
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final _ in answer)
                            Flexible(
                              child: Container(width: 46, height: 4, margin: const EdgeInsets.symmetric(horizontal: 4), color: lilacOf(context)),
                            ),
                        ],
                      )
                    : Wrap(
                        alignment: WrapAlignment.center,
                        textDirection: dir,
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final i in _tiles.placed) _piece(_tiles.bank.firstWhere((t) => t.index == i), true)],
                      ),
              ),
            ),
          ),
          gap,
          Wrap(
            alignment: WrapAlignment.center,
            textDirection: dir,
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final tile in _tiles.bank)
                if (_gap ? choices.add(tile.text) : !_tiles.isPlaced(tile)) _piece(tile, false),
            ],
          ),
          if (correct || wrong) ...[
            gap,
            Semantics(
              liveRegion: true,
              child: Text(
                correct ? l.verdictUnderstood : l.practiceTry,
                textAlign: TextAlign.center,
                style: TextStyle(color: correct ? const Color(0xff109d81) : accentOf(context), fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
          if (_show || wrong) ...[gap, TargetText(expression: line, track: plan.track, fontSize: 19, textAlign: TextAlign.center)],
          widget.audio,
        ],
      ),
      actions: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!_show && !wrong)
              Flexible(
                child: TextButton.icon(
                  key: const ValueKey('practice-hint'),
                  onPressed: () => setState(() => _show = true),
                  icon: const Icon(LucideIcons.lightbulb, size: 18),
                  label: Text(l.practiceReveal),
                ),
              ),
            if (_tiles.placed.isNotEmpty && !correct)
              IconButton(tooltip: l.practiceClear, onPressed: () => setState(() => _tiles = _original), icon: const Icon(LucideIcons.rotateCcw, size: 20)),
          ],
        ),
        if (!_gap)
          LearnPrimaryButton(
            key: const ValueKey('check-tiles'),
            label: l.practiceCheck,
            color: storyPurple,
            icon: LucideIcons.check,
            onPressed: _tiles.placed.length == answer.length && !correct ? _check : null,
          ),
      ],
    );
  }
}
