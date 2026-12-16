import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/audio/sound_effects.dart';
import '../../core/audio/word_clips.dart';
import '../../core/backend/server_voice.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../games/abc_round.dart';
import '../learn/learn_content.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'beginner_lesson.dart';
import 'lesson_practice.dart';
import 'practice_speech.dart';
import 'practice_workshop.dart';
import 'scene_words.dart';
import 'story_widgets.dart';
import 'turn_layout.dart';

// An explicit skip applies only to the currently open lesson.
class _Skipped extends InheritedWidget {
  const _Skipped({required super.child});
  @override
  bool updateShouldNotify(_Skipped oldWidget) => false;
}

bool skippedVocabulary(BuildContext context) => context.getInheritedWidgetOfExactType<_Skipped>() != null;

/// Do not mount the dialogue, start its audio or initialise its recorder
/// until the beginner has seen the words. A skip is local to this visit.
class WordLesson extends ConsumerStatefulWidget {
  const WordLesson({
    super.key,
    required this.missionKey,
    required this.child,
    this.prepared,
    this.scene = PracticeScene.short,
    this.basics = false,
    this.full = false,
    this.sound = true,
  });
  final String missionKey;
  final Widget child;
  final Widget? prepared;
  final PracticeScene scene;
  final bool basics, full, sound;

  @override
  ConsumerState<WordLesson> createState() => _WordLessonState();
}

class _WordLessonState extends ConsumerState<WordLesson> {
  bool _skipped = false;
  bool _skipWorkshop = false;
  // Freeze this at entry. The last answer marks a resumed scene complete
  // before its ending is shown, and must not put practice over that ending.
  late final bool _resume =
      (widget.scene == PracticeScene.foundations || widget.scene == PracticeScene.guided) &&
      ref.read(appStateProvider).learner.journey!.started(widget.basics ? Journey.basicsKey : widget.missionKey);

  @override
  Widget build(BuildContext context) {
    final learner = ref.watch(appStateProvider.select((s) => s.learner));
    final journey = learner.journey;
    if (_skipped) return _Skipped(child: widget.child);
    if (!learner.adventure || journey == null || !(journey.isBeginner || journey.quickVocabulary)) return widget.child;
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null) return widget.child;
    final decks = SceneWords.forScene(plan.track.id, plan.mission.blueprintKey, basics: widget.basics, full: widget.full, form: learner.speakerForm);
    // Resume an existing guided encounter at the chosen line. In particular
    // don't send learners back to a new exercise after a version upgrade.
    if (_resume) return widget.child;
    // The original 'words/' flag only covered picture questions. Give
    // returning beginners the spoken sequence once, in the chosen form.
    String cycle(SceneWords deck) => 'practice/${learner.speakerForm.name}/words/${deck.key}';
    final deck = decks.where((d) => journey.isBeginner ? !journey.visits.contains(cycle(d)) : !d.completedBy(journey)).firstOrNull;
    if (deck == null) {
      if (!journey.isBeginner || _skipWorkshop || decks.isEmpty) return widget.child;
      final practice = LessonPractice.planFor(
        plan,
        journey,
        learner.speakerForm,
        widget.scene,
        decks,
        foundations: widget.basics ? BeginnerLesson.foundations(ref.watch(appStateProvider).activeCourse!) : null,
      );
      final next = practice.steps.indexWhere((step) => !journey.visits.contains(step.key));
      if (next == -1) return widget.prepared ?? widget.child;
      return PracticeWorkshop(
        key: ValueKey((plan.track.id, plan.source, practice.steps[next].key)),
        plan: plan,
        step: practice.steps[next],
        index: next,
        total: practice.steps.length,
        sound: widget.sound,
        skip: () => setState(() => _skipWorkshop = true),
      );
    }
    return _PracticeWords(
      key: ValueKey((plan.track.id, plan.source, deck.key, journey.level)),
      quick: journey.quickVocabulary,
      plan: plan,
      deck: deck,
      sound: widget.sound,
      skip: () => setState(() => _skipped = true),
      complete: () {
        final current = ref.read(appStateProvider).learner.journey;
        if (current == null) return;
        final next = journey.quickVocabulary ? current.visit(deck.recallCheckpoint) : current.visit(deck.checkpoint).visit(cycle(deck));
        ref.read(appStateProvider.notifier).setJourney(next);
      },
    );
  }
}

class _PracticeWords extends ConsumerStatefulWidget {
  const _PracticeWords({
    super.key,
    required this.plan,
    required this.deck,
    required this.quick,
    required this.sound,
    required this.skip,
    required this.complete,
  });
  final MissionLearnPlan plan;
  final SceneWords deck;
  final bool sound, quick;
  final VoidCallback skip, complete;

  @override
  ConsumerState<_PracticeWords> createState() => _PracticeWordsState();
}

class _PracticeWordsState extends ConsumerState<_PracticeWords> {
  late final SpeechService _speech;
  late final ClipPlayer? _player;
  late final List<Expression?> _audio;
  late final List<int> _indices;
  AbcRound? _round;
  bool _say = false;
  Timer? _advance;
  int? _playing;
  int _generation = 0;
  SceneWords get deck => widget.deck;
  MissionLearnPlan get plan => widget.plan;

  @override
  void initState() {
    super.initState();
    _indices = List.generate(deck.words.length, (i) => i);
    _speech = ref.read(speechServiceProvider);
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    if (_player case final player?) _speech.addStopListener(player.stop);
    final course = ref.read(appStateProvider).activeCourse!;
    final models = [
      for (final lesson in [BeginnerLesson.foundations(course), BeginnerLesson.of(plan), if (plan.track.id == 'russian') BeginnerLesson.of(plan, tea: true)])
        if (lesson != null)
          for (final step in lesson.steps) step.model,
      for (final mission in course.missions) ...mission.expressions,
    ];
    _audio = [for (final i in _indices) deck.audioFor(i, models)];
  }

  @override
  void dispose() {
    _advance?.cancel();
    _stop();
    if (_player case final player?) {
      _speech.removeStopListener(player.stop);
      player.dispose();
    }
    super.dispose();
  }

  void _stop() {
    _generation++;
    _playing = null;
    _speech.stop();
  }

  // Like the ABCs, a device voice is offered only for the exact variety.
  // Prefer an existing whole-word recording whenever there is one.
  VoidCallback? _listen(int i) {
    final model = _audio[i];
    final file = deck.clipFor(plan.track.id, i) ?? (model == null ? null : BeginnerLesson.assetOf(model));
    final voice = ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value;
    final recorded = _player != null;
    final line = file == null && model != null && voice?.canSay(expressionId: model.id) == true;
    if (line) {
      voice?.prepareRecording(model.id);
    } else if (recorded) {
      prepareClip(_player, bundledClipUrl(file ?? wordClip(plan.track.id, deck.words[i].text)));
    }
    final locale = plan.voiceLocale;
    if (!recorded && !line && (locale == null || ref.watch(voiceAvailableProvider(locale)).asData?.value != true)) return null;
    return () async {
      _stop();
      final token = _generation;
      setState(() => _playing = i);
      try {
        Future<void> word() =>
            sayWord(speech: _speech, player: _player, track: plan.track.id, text: deck.words[i].text, locale: locale, original: file, rate: .88);
        if (line) {
          await voice!.say(text: model.text, expressionId: model.id, onFailure: word);
        } else {
          await word();
        }
      } finally {
        if (mounted && token == _generation) setState(() => _playing = null);
      }
    };
  }

  void _choose(int i) {
    final round = _round!;
    if (round.correct || round.done) return;
    _stop();
    setState(() => round.choose(i));
    if (widget.sound) ref.read(soundEffectsProvider).play(round.correct ? Sfx.correct : Sfx.wrong);
    if (!round.correct) return;
    _advance = Timer(const Duration(milliseconds: 720), () {
      if (!mounted) return;
      setState(() {
        round.advance();
        _say = !widget.quick && !round.done && !round.current.picture && !round.current.retry;
      });
      if (round.done) widget.complete();
    });
  }

  void _start() {
    _stop();
    setState(() {
      _round = AbcRound.forWords(_indices, DateTime.now().microsecondsSinceEpoch, recallOnly: widget.quick, ordered: !widget.quick);
      _say = !widget.quick;
    });
  }

  String _meaning(int i) => deck.expression(i).meaningIn(plan.source)!.meaning;
  Widget _word(int i, double size, {bool center = true}) =>
      TargetText(expression: deck.expression(i), track: plan.track, fontSize: size, textAlign: center ? TextAlign.center : TextAlign.start);

  Widget _art(int i, double size) {
    final tint = const [Color(0xffffead4), Color(0xffdff7f2), Color(0xffe8e4ff)][i % 3];
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .09),
      decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(size * .34)),
      child: Image.asset(
        'assets/words/${deck.words[i].idea.picture}.png',
        excludeFromSemantics: true,
      ).withMotion(context, (a) => a.scale(begin: const Offset(.83, .83), end: const Offset(1, 1), duration: 350.ms, curve: Curves.easeOutBack)),
    );
  }

  String _label(int i) => deck.expression(i).displayLabel(display: ref.watch(appStateProvider.select((s) => s.scriptDisplay)));

  Widget _preview(int i, bool compact) {
    final hear = _listen(i);
    final accent = accentOf(context);
    return Semantics(
      button: hear != null,
      excludeSemantics: true,
      label: '${_label(i)}. ${_meaning(i)}',
      hint: hear == null ? null : context.l10n.storyAgain,
      onTap: hear,
      child: Material(
        color: nightOf(context) ? lilacOf(context) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _playing == i ? accent : const Color(0x256754ea), width: 1.5),
        ),
        child: InkWell(
          key: ValueKey('word-card-$i'),
          onTap: hear,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: EdgeInsets.all(compact ? 9 : 14),
            child: Row(
              children: [
                _art(i, compact ? 58 : 80),
                SizedBox(width: compact ? 10 : 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _word(i, compact ? 18 : 22, center: false),
                      const SizedBox(height: 3),
                      Text(
                        _meaning(i),
                        style: TextStyle(fontSize: compact ? 14 : 16, color: mutedOf(context)),
                      ),
                    ],
                  ),
                ),
                if (hear != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(_playing == i ? LucideIcons.audioLines : LucideIcons.volume2, color: accent, size: 21, semanticLabel: context.l10n.storyAgain),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(int i, bool compact) {
    final round = _round!;
    final selected = round.picked == i;
    final picture = !round.current.picture;
    final tint = !selected
        ? accentOf(context)
        : round.correct
        ? const Color(0xff0c9c80)
        : const Color(0xffd45558);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: selected ? tint : const Color(0x306754ea), width: selected ? 2 : 1),
    );
    return Semantics(
      button: true,
      selected: selected,
      excludeSemantics: true,
      label: picture ? _meaning(i) : _label(i),
      onTap: () => _choose(i),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Material(
          shape: shape,
          color: selected
              ? tint.withValues(alpha: .11)
              : nightOf(context)
              ? lilacOf(context)
              : Colors.white,
          child: InkWell(
            key: ValueKey('word-pick-$i'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => _choose(i),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 7 : 11),
              child: Row(
                children: [
                  if (picture) ...[_art(i, compact ? 46 : 72), const SizedBox(width: 14)],
                  Expanded(
                    child: picture
                        ? Text(
                            _meaning(i),
                            style: displayStyle(size: compact ? 17 : 19, color: inkOf(context)),
                          )
                        : _word(i, compact ? 18 : 20, center: false),
                  ),
                  Icon(
                    selected ? (round.correct ? LucideIcons.circleCheck : LucideIcons.circleX) : LucideIcons.circle,
                    color: selected ? tint : tint.withValues(alpha: .32),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final round = _round;
    if (round != null && round.done) return const SizedBox.shrink();
    final prompt = round?.current;
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final compact = height < 680 || MediaQuery.sizeOf(context).width < 355;
    final ink = inkOf(context);
    final accent = accentOf(context);
    final question = prompt == null
        ? null
        : prompt.picture
        ? l.wordRecall
        : l.wordSpot;
    final title = widget.quick
        ? l.quickWords
        : widget.deck.key == 'foundations'
        ? l.wordFirst
        : l.sceneWords;
    final gap = SizedBox(height: compact ? 10 : 17);

    Widget exercise(AbcPrompt p) {
      final i = p.word;
      final hear = !p.picture ? _listen(i) : null;
      if (_say) {
        return Column(
          key: ValueKey(('say', i)),
          mainAxisSize: MainAxisSize.min,
          children: [
            _art(i, compact ? 84 : 136),
            gap,
            Text(
              l.rehearseWord,
              style: displayStyle(size: compact ? 18 : 20, color: accent),
            ),
            const SizedBox(height: 8),
            _word(i, compact ? 25 : 31),
            const SizedBox(height: 6),
            Text(
              _meaning(i),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, color: mutedOf(context)),
            ),
            if (hear != null) IconButton.filledTonal(tooltip: l.storyAgain, onPressed: hear, icon: const Icon(LucideIcons.volume2)),
          ],
        ).withMotion(context, (a) => a.fadeIn(duration: 160.ms));
      }
      return Column(
        key: ValueKey(round!.index),
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              question!,
              textAlign: TextAlign.center,
              style: displayStyle(size: compact ? 21 : 25, color: ink),
            ),
          ),
          gap,
          if (p.picture) ...[
            _art(i, compact ? 78 : 132),
            const SizedBox(height: 8),
            Text(
              _meaning(i),
              style: displayStyle(size: compact ? 21 : 25, color: accent),
            ),
          ] else
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(child: _word(i, compact ? 24 : 30)),
                if (hear != null)
                  IconButton(
                    tooltip: l.storyAgain,
                    onPressed: hear,
                    icon: Icon(LucideIcons.volume2, color: accent),
                  ),
              ],
            ),
          gap,
          for (final option in round.choices) _option(option, compact),
        ],
      ).withMotion(context, (a) => a.fadeIn(duration: 160.ms).slideY(begin: .025, end: 0, duration: 210.ms));
    }

    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 540),
            padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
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
                        title,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    TextButton(
                      onPressed: widget.skip,
                      child: Text(l.arrivalSkip, style: TextStyle(color: accent)),
                    ),
                  ],
                ),
                if (round != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LinearProgressIndicator(
                      minHeight: 6,
                      value: (round.index + (round.correct ? 1 : 0)) / round.length,
                      color: const Color(0xff15ac8f),
                      backgroundColor: lilacOf(context),
                    ),
                  ),
                Expanded(
                  child: TurnLayout(
                    content: prompt != null
                        ? exercise(prompt)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (height >= 740) ...[
                                Center(
                                  child: MeloWidget(state: MeloState.curious, courseTrackId: plan.track.id, size: 94),
                                ),
                                const SizedBox(height: 10),
                              ],
                              Semantics(
                                header: true,
                                child: Text(
                                  deck.key == 'foundations' ? l.abcLearn : storyTitle(l, plan.mission, plan.source),
                                  style: displayStyle(size: compact ? 23 : 28, color: ink),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              gap,
                              for (final i in _indices) ...[
                                _preview(i, compact).withMotion(context, (a) => a.slideY(begin: .07, end: 0, curve: Curves.easeOut, duration: 270.ms)),
                                if (i != _indices.last) SizedBox(height: compact ? 9 : 14),
                              ],
                            ],
                          ),
                    actions: [
                      if (round == null)
                        LearnPrimaryButton(
                          key: const ValueKey('practise-words'),
                          label: l.abcPlay,
                          icon: LucideIcons.arrowRight,
                          color: storyPurple,
                          onPressed: _start,
                        )
                      else if (_say)
                        PracticeSpeech(
                          key: ValueKey(('word-take', prompt!.word)),
                          plan: plan,
                          line: deck.expression(prompt.word),
                          onLimit: () {
                            _stop();
                            setState(() {
                              round.reviewCurrent();
                              _say = false;
                            });
                          },
                          done: () {
                            _stop();
                            setState(() => _say = false);
                          },
                        )
                      else if (round.picked != null)
                        SizedBox(
                          height: 46,
                          child: Center(
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                round.correct ? l.verdictUnderstood : l.abcAgain,
                                style: displayStyle(size: 17, color: round.correct ? const Color(0xff0c9c80) : accent),
                              ),
                            ),
                          ),
                        )
                      else
                        TextButton.icon(
                          onPressed: () {
                            _stop();
                            setState(() => _round = null);
                          },
                          icon: const Icon(LucideIcons.bookOpen, size: 18),
                          label: Text(l.abcReplay),
                          style: TextButton.styleFrom(foregroundColor: accent),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
