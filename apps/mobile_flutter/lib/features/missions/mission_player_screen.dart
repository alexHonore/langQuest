import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../navigation/nav.dart';
import '../../core/audio/ambience.dart';
import '../../core/audio/sound_effects.dart';
import '../../core/backend/narrator.dart';
import '../../core/backend/pronunciation_report.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/content/content_models.dart';
import '../../core/services/lesson_speech.dart';
import '../adventure/mission_story.dart';
import '../adventure/meaning_check.dart';
import '../adventure/reply_goal.dart';
import '../adventure/reply_match.dart';
import '../adventure/lesson_feedback.dart';
import '../adventure/turn_layout.dart';
import '../adventure/story_stage.dart';
import '../adventure/story_widgets.dart';
import '../../core/theme/app_theme.dart';
import '../adventure/free_turn.dart';
import '../call/call_screen.dart';
import '../characters/clay_face.dart';
import '../games/game_pool.dart';
import '../../core/layout/celebration.dart';
import '../../core/layout/motion.dart';
import '../../core/learning/srs.dart';
import '../../core/services/app_state.dart';
import '../../core/services/learner_state.dart';
import '../../core/theme/typography.dart';
import '../../core/services/speech_service.dart';
import '../../l10n/l10n.dart';
import '../learn/exercise_widgets.dart';
import '../learn/learn_content.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_providers.dart';
import '../learn/learn_widgets.dart';
import '../learn/pronunciation_report_screen.dart';
import '../learn/record_take.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import '../scenes/animated_scene.dart';
import '../scenes/scene_ambience.dart';

enum _Phase { exchange, recap, completed }

/// The Mission stop of a mission node (N2), played as the conversation it is: the lines exchanged so far stay above
/// as a thread, the character's next line arrives in a bubble, and the learner's reply joins it once given. Every
/// exchange asks only for a line the Learn stop taught: the
/// character's cue (or the meaning, when the learner speaks first), the reply chosen among three taught phrases,
/// then said out loud — where the device can record, the learner can record it and hear their take next to the
/// reference voice. For a signed-in learner whose course the server can check, the take is checked: was the reply
/// understood? (Meaning only, never a pronunciation score: ADR-006.) Completing it credits the mission once and puts
/// each phrase used into spaced review: good when chosen right the first time and, if it was checked, understood the
/// first time; otherwise hard.
class MissionPlayerScreen extends ConsumerStatefulWidget {
  final String missionKey;

  final bool rehearsal;
  const MissionPlayerScreen({super.key, required this.missionKey, this.rehearsal = false});

  @override
  ConsumerState<MissionPlayerScreen> createState() => _MissionPlayerScreenState();
}

class _MissionPlayerScreenState extends ConsumerState<MissionPlayerScreen> {
  static const _recapStep = 'recap';
  _Phase _phase = _Phase.exchange;
  int _exchange = 0;
  int? _selected;
  bool _answered = false;
  bool _usedHelp = false;
  bool _freeTurnDone = false;
  bool _localReply = false;
  bool _pendingAnswer = false;
  bool _speaking = false;
  int _utterance = 0;
  final Map<String, bool> _firstTry = {};

  /// Per reply, whether the server understood its first checked take (a take it could not judge does not count).
  final Map<String, bool> _spoken = {};

  /// The server's latest verdict on the current exchange.
  SpeechVerdict? _verdict;

  /// The current reply was given out loud and understood (no option was chosen).
  bool _answeredByVoice = false;

  /// The chosen reply has to be said (with a microphone) before the next exchange.
  bool _saidLine = false;
  late final SpeechService _speech;
  late final bool _wasCompleted;
  int _newReviewCards = 0;

  /// The mission's takes went to its pronunciation report on completing it (one AI listen for the whole mission).
  bool _reportAsked = false;
  final _checks = LessonSpeech();
  LessonReview? _review;

  /// The conversation's thread: it follows the latest line.
  final _thread = ScrollController();

  /// A reply to be said once the sound before it has played.
  Timer? _sayLater;

  /// The sound of the place, under the conversation (with sounds on).
  late final AmbienceController _ambience;

  /// How the character takes the learner's latest reply (a nod, or a puzzled look).
  ClayCue? _cue;
  int _cues = 0;
  ClayCue _reaction(bool pleased) => ClayCue(pleased ? ClayReaction.pleased : ClayReaction.puzzled, ++_cues);

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    _ambience = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    final appState = ref.read(appStateProvider);
    _wasCompleted = appState.progress.isMissionCompleted(widget.missionKey);
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    final saved = appState.checkpoint(widget.missionKey, PathStop.mission);
    if (widget.rehearsal && plan != null) {
      final support = appState.learner.journey?.support ?? const <String>{};
      final target = plan.exchanges.indexWhere((x) => support.contains(x.answer.id));
      if (target >= 0) _exchange = target;
    } else if (plan != null && saved != null && saved.activity == LessonActivity.mission) {
      _resume(plan, saved);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!widget.rehearsal) ref.read(appStateProvider.notifier).missionOpened(widget.missionKey);
      if (plan != null && plan.exchanges.isNotEmpty) _saveCheckpoint(plan);
      if (plan != null && plan.exchanges.isNotEmpty && _phase != _Phase.completed && ref.read(appStateProvider).learner.placeSounds) {
        if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) _ambience.play(place);
      }
      if (_phase == _Phase.exchange) _introduce();
    });
    if (_exchange > 0) _followThread();
  }

  /// The scene's sound button: the learner's setting, heard (or silenced) at once.
  void _setPlaceSounds(MissionLearnPlan plan, bool on) {
    ref.read(appStateProvider.notifier).setPlaceSounds(on);
    if (!on) {
      _ambience.stop();
    } else if (_phase != _Phase.completed) {
      if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) _ambience.play(place);
    }
  }

  void _resume(MissionLearnPlan plan, LessonCheckpoint saved) {
    final exchanges = plan.exchanges;
    final count = saved.completedSteps.length;
    if (count == 0 || count > exchanges.length) return;
    final nextId = count == exchanges.length ? _recapStep : exchanges[count].answer.id;
    final completed = [for (final exchange in exchanges.take(count)) exchange.answer.id];
    if (saved.stepId != nextId || !listEquals(saved.completedSteps, completed)) return;

    _exchange = count == exchanges.length ? count - 1 : count;
    if (count == exchanges.length) _phase = _Phase.recap;
    for (final id in completed) {
      if (saved.firstTry[id] case final correct?) _firstTry[id] = correct;
      if (saved.spoken[id] case final understood?) _spoken[id] = understood;
    }
  }

  @override
  void dispose() {
    _sayLater?.cancel();
    _ambience.stop();
    _speech.stop();
    _thread.dispose();
    super.dispose();
  }

  /// Brings the newest line of the thread into view (after the frame that added it).
  void _followThread() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_thread.hasClients) return;
      final end = _thread.position.maxScrollExtent;
      if (context.reduceMotion) {
        _thread.jumpTo(end);
      } else {
        _thread.animateTo(end, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
      }
    });
  }

  /// Says [line] in the course's voice (the server's AI voice signed in, else the device's), interrupting the
  /// narration. Part of an introduction when [token] is given; a new utterance otherwise.
  Future<void> _say(Expression line, {int? token}) async {
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    if (plan == null) return;
    final id = token ?? ++_utterance;
    if (token == null) ref.read(narratorProvider)?.stop();
    final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
    if (!voice.available || !mounted || id != _utterance) return;
    setState(() => _speaking = true);
    await voice.say(text: line.text, expressionId: line.id);
    if (mounted && id == _utterance) setState(() => _speaking = false);
  }

  /// The exchange read aloud as it appears: on the first, the scene's context; then "Karim says", the cue in the
  /// course's voice and "What do you answer?" — or "How do you say “…”?" when the learner speaks first. Without
  /// narration (Settings › Display, or no voice for the instruction language), only the cue is said.
  Future<void> _introduce({bool asked = false}) async {
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    if (plan == null || _exchange >= plan.exchanges.length) return;
    final token = ++_utterance;
    bool live() => mounted && token == _utterance && _phase == _Phase.exchange && !_answered;
    final exchange = plan.exchanges[_exchange];
    if (willPrepare(context, ref, plan, exchange.answer)) return;
    final cue = exchange.cue;
    await narrationReady(ref);
    if (!live()) return;
    final read = readAloudFor(ref, asked: asked);
    final note = _exchange == 0 ? plan.mission.sceneNoteIn(plan.source) : null;
    if (read != null) {
      final learner = ref.read(appStateProvider).learner;
      final question = learner.adventure
          ? replyGoal(read.words, plan, exchange.answer, expert: learner.journey?.directConversation == true)
          : cue == null
          ? read.words.missionHowDoYouSay(plan.promptMeaningOf(exchange.answer))
          : read.words.missionWhatDoYouAnswer;
      read.narrator.prepare(question);
      if (note != null) {
        await read.narrator.say(note);
        if (!live()) return;
      }
      if (cue == null) {
        await read.narrator.say(question);
        return;
      }
      await read.narrator.say(read.words.missionCue(plan.characterName));
      if (!live()) return;
      await _say(cue, token: token);
      if (!live()) return;
      await read.narrator.say(question);
      return;
    }
    if (cue != null) await _say(cue, token: token);
  }

  /// Plays [sfx] when the learner has sounds on (`SoundEffects`); whether it is heard.
  bool _sound(Sfx sfx) => ref.read(soundEffectsProvider).play(sfx);

  /// Says [line] once a sound that was [heard] has played (the two never overlap); at once otherwise.
  void _sayAfter(bool heard, Expression line) {
    _sayLater?.cancel();
    if (!heard) {
      _say(line);
      return;
    }
    _sayLater = Timer(SoundEffects.pauseAfter, () {
      if (mounted) _say(line);
    });
  }

  void _choose(MissionExchange exchange, int index) {
    if (_answered) return;
    final correct = index == exchange.answerIndex;
    setState(() {
      _selected = index;
      _firstTry.putIfAbsent(exchange.answer.id, () => correct);
      _answered = correct;
      _cue = _reaction(correct);
    });
    _followThread();
    final heard = _sound(correct ? Sfx.correct : Sfx.wrong);
    if (correct) _sayAfter(heard, exchange.answer);
  }

  void _defer(MissionLearnPlan plan) {
    final id = plan.exchanges[_exchange].answer.id;
    _spoken[id] = false;
    _firstTry[id] = false;
    _nextExchange(plan);
  }

  void _nextExchange(MissionLearnPlan plan) {
    _checks.stage(ref, plan.mission);
    _utterance++;
    _sayLater?.cancel();
    _speech.stop();
    _saidLine = false;
    final state = ref.read(appStateProvider);
    final path = state.learner.journey;
    if (state.learner.adventure && path != null) {
      final id = plan.exchanges[_exchange].answer.id;
      final independent = _answeredByVoice && !_usedHelp && _spoken[id] == true;
      if (!_localReply &&
          (independent ||
              _spoken[id] == false ||
              _firstTry[id] == false ||
              (_usedHelp && !state.progress.quietMissions.contains(widget.missionKey) && !path.independent.contains(id)))) {
        ref.read(appStateProvider.notifier).setJourney(path.observe(id, withoutHelp: independent));
      }
    }
    if (widget.rehearsal) {
      context.popOrHome();
      return;
    }
    _localReply = false;
    _pendingAnswer = false;
    _usedHelp = false;
    setState(() {
      _selected = null;
      _answered = false;
      _speaking = false;
      _verdict = null;
      _answeredByVoice = false;
      if (_exchange < plan.exchanges.length - 1) {
        _exchange++;
      } else {
        _phase = _Phase.recap;
      }
    });
    _saveCheckpoint(plan);
    _followThread();
    if (_phase == _Phase.exchange) _introduce();
  }

  void _saveCheckpoint(MissionLearnPlan plan) {
    if (widget.rehearsal) return;
    final atRecap = _phase == _Phase.recap;
    final completed = [for (final exchange in plan.exchanges.take(atRecap ? plan.exchanges.length : _exchange)) exchange.answer.id];
    ref
        .read(appStateProvider.notifier)
        .saveCheckpoint(
          widget.missionKey,
          LessonCheckpoint(
            LessonActivity.mission,
            atRecap ? _recapStep : plan.exchanges[_exchange].answer.id,
            completedSteps: completed,
            firstTry: Map.of(_firstTry),
            spoken: Map.of(_spoken),
          ),
        );
  }

  /// The learner answered out loud before choosing: understood is the right reply given unaided (first try, good);
  /// not understood keeps the options, and the reply goes to review as hard.
  void _onSpokenAnswer(MissionExchange exchange, SpeechVerdict verdict) {
    if (_answered) return;
    if (verdict.kind == SpeechVerdictKind.understood) {
      _firstTry.putIfAbsent(exchange.answer.id, () => true);
      _spoken.putIfAbsent(exchange.answer.id, () => true);
      setState(() {
        _answered = true;
        _answeredByVoice = true;
        _selected = exchange.answerIndex;
        _verdict = verdict;
        _cue = _reaction(true);
      });
      _followThread();
      _sayAfter(_sound(Sfx.correct), exchange.answer);
    } else if (verdict.kind == SpeechVerdictKind.notUnderstood) {
      _spoken.putIfAbsent(exchange.answer.id, () => false);
      setState(() {
        _verdict = verdict;
        _cue = _reaction(false);
      });
    }
  }

  void _onVerdict(MissionExchange exchange, SpeechVerdict verdict) {
    if (verdict.kind == SpeechVerdictKind.understood || verdict.kind == SpeechVerdictKind.notUnderstood) {
      _spoken.putIfAbsent(exchange.answer.id, () => verdict.understood);
    }
    setState(() {
      _verdict = verdict;
      if (verdict.kind == SpeechVerdictKind.understood || verdict.kind == SpeechVerdictKind.notUnderstood) _cue = _reaction(verdict.understood);
    });
  }

  void _complete(MissionLearnPlan plan) {
    _sayLater?.cancel();
    _ambience.stop();
    _sound(Sfx.complete);
    final before = ref.read(appStateProvider).progress.cards.length;
    ref.read(appStateProvider.notifier).completeMission(widget.missionKey, {
      for (final x in plan.exchanges) x.answer.id: (_firstTry[x.answer.id] ?? true) && (_spoken[x.answer.id] ?? true) ? ReviewRating.good : ReviewRating.hard,
    });
    // The pronunciation report: every take of the mission (its scene and its replies), listened to once, now.
    if (ref.read(appStateProvider).learner.adventure) {
      _review = _checks.finish(ref, plan.mission, includeMissionTakes: true);
    }
    final hasTakes = _review == null && ref.read(missionTakesProvider.notifier).takesFor(reportKeyOf(widget.missionKey)).isNotEmpty;
    final reportAsked = hasTakes && ref.read(pronunciationReporterProvider) != null;
    if (reportAsked) unawaited(ref.read(reportRequestsProvider.notifier).request(chapterKey: plan.mission.chapterKey, missionKey: widget.missionKey));
    setState(() {
      _newReviewCards = ref.read(appStateProvider).progress.cards.length - before;
      _reportAsked = reportAsked;
      _phase = _Phase.completed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null || plan.exchanges.isEmpty) return const MissionUnavailable();
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final sceneId = sceneIdForMission(plan.mission);
    final height = MediaQuery.sizeOf(context).height;
    final stage = appState.learner.adventure ? (height * .25).clamp(90.0, 208.0) : (height * 0.19).clamp(96.0, 168.0);
    final placeSounds = ref.watch(appStateProvider.select((s) => s.learner.placeSounds));
    final segments = plan.exchanges.length + 1;
    final current = switch (_phase) {
      _Phase.exchange => _exchange,
      _Phase.recap => plan.exchanges.length,
      _Phase.completed => segments,
    };

    if (appState.learner.adventure && _phase == _Phase.exchange) {
      return Theme(
        data: buildAppTheme(appState.callColors, appState.callAccent, isDark: true),
        child: Scaffold(
          body: DecoratedBox(
            decoration: const BoxDecoration(gradient: storyNight),
            child: SafeArea(
              child: Column(
                children: [
                  LearnTopBar(
                    title: '${plan.characterName} · ${sceneTitle(l10n, sceneId)}',
                    step: current + 1,
                    total: segments,
                    fraction: current / segments,
                    onClose: () => context.popOrHome(),
                  ),
                  if (height >= 520)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Stack(
                        children: [
                          StoryStage(plan: plan, height: stage, speaking: _speaking && !_answered, cue: _cue, night: true),
                          if (ambienceOf(sceneId) != null)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: PlaceSoundButton(on: placeSounds, onChanged: (on) => _setPlaceSounds(plan, on)),
                            ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: _exchangeView(plan, plan.exchanges[_exchange])),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            LearnTopBar(
              title: plan.mission.titleIn(plan.source) ?? '',
              step: (current + 1).clamp(1, segments),
              total: segments,
              fraction: current / segments,
              onClose: () => context.popOrHome(),
            ),
            // The stage: the place of the conversation, with who the learner is talking to, who reacts to each reply.
            if (_phase == _Phase.exchange)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: AnimatedSceneWidget(
                  sceneId: sceneId,
                  title: sceneTitle(l10n, sceneId),
                  height: stage,
                  showTimeToggle: false,
                  titleAction: ambienceOf(sceneId) == null ? null : PlaceSoundButton(on: placeSounds, onChanged: (on) => _setPlaceSounds(plan, on)),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 20, top: 6, bottom: 6),
                      // The name under the face grows with the text size; in a short stage both shrink to fit.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: CharacterBadge(
                          name: plan.characterName,
                          speaking: _speaking && !_answered,
                          size: (stage * 0.6).clamp(52.0, 96.0),
                          look: plan.characterLook,
                          cue: _cue,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: switch (_phase) {
                  _Phase.exchange => _exchangeView(plan, plan.exchanges[_exchange]),
                  _Phase.recap => _recapView(plan),
                  _Phase.completed => _completedView(plan),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _exchangeView(MissionLearnPlan plan, MissionExchange exchange) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final cue = exchange.cue;
    final wrong = _selected != null && _selected != exchange.answerIndex;
    final voice = ref.watch(lineVoiceNowProvider(plan.voiceLocale));
    voice?.prepareRecording(cue?.id);
    voice?.prepareRecording(exchange.answer.id);
    final quiet = appState.progress.quietMissions.contains(widget.missionKey);
    final canAnswerOutLoud =
        !quiet &&
        appState.content.referenceFor(exchange.answer.id) != null &&
        ref.watch(speechCheckerProvider) != null &&
        ref.watch(takeRecorderFactoryProvider) != null;
    final waitingForTake = _answered && !_answeredByVoice && !quiet && speakingRequired(ref) && !_saidLine;

    if (appState.learner.adventure) return _adventureExchange(plan, exchange, quiet: quiet, canAnswerOutLoud: canAnswerOutLoud, waiting: waitingForTake);

    // Where the conversation happens, then what was exchanged before, as its thread.
    final thread = <Widget>[
      if (plan.mission.sceneNoteIn(plan.source) case final note?)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Text(
            note,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.4, fontStyle: FontStyle.italic, color: colors.textMuted),
          ),
        ),
      for (final past in plan.exchanges.take(_exchange)) ...[
        if (past.cue case final said?)
          LineBubble(
            expression: said,
            track: plan.track,
            meaning: plan.meaningOf(said),
            byLearner: false,
            speakerName: plan.characterName,
            speakerLook: plan.characterLook,
            faded: true,
            fontSize: 16,
          ),
        LineBubble(expression: past.answer, track: plan.track, meaning: plan.meaningOf(past.answer), byLearner: true, faded: true, fontSize: 16),
      ],
    ];

    // The character's line to answer, or what to say when the learner speaks first.
    final Widget prompt = cue != null
        ? LineBubble(
            expression: cue,
            track: plan.track,
            meaning: plan.meaningOf(cue),
            byLearner: false,
            speakerName: l10n.missionCue(plan.characterName),
            speakerLook: plan.characterLook,
            speaking: _speaking && !_answered,
            fontSize: 19,
            footer: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ListenButtons(text: cue.text, expressionId: cue.id, locale: plan.voiceLocale, compact: true),
                  ),
                ),
                ReadAloudButton(onPressed: () => _introduce(asked: true)),
              ],
            ),
          )
        : Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: BoxDecoration(color: colors.surfaceMuted, borderRadius: BorderRadius.circular(18)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.missionHowDoYouSay(plan.promptMeaningOf(exchange.answer)),
                    style: TextStyle(fontSize: 17.5, height: 1.3, fontWeight: FontWeight.w600, color: colors.textPrimary),
                  ),
                ),
                ReadAloudButton(onPressed: () => _introduce(asked: true)),
              ],
            ),
          );

    final List<Widget> turn;
    // The microphone, in the dock under the conversation: it stays in place while the lines above scroll.
    Widget? microphone;
    if (_answered) {
      // Say it: the reply, now the learner's own line in the thread, with its meaning and the voice to copy.
      turn = [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _answeredByVoice || quiet ? LucideIcons.circleCheck : LucideIcons.mic,
              size: 16,
              color: _answeredByVoice ? colors.success : accent.primaryText,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _answeredByVoice ? l10n.missionAnsweredOutLoud : (quiet ? l10n.missionYourReply : l10n.missionSayIt),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _answeredByVoice ? colors.success : accent.primaryText),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            children: [
              TargetText(expression: exchange.answer, track: plan.track, fontSize: 30, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                plan.meaningOf(exchange.answer),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.3, color: colors.textSecondary),
              ),
              const SizedBox(height: 12),
              ListenButtons(text: exchange.answer.text, expressionId: exchange.answer.id, locale: plan.voiceLocale),
              // Said out loud and understood already: what was heard. Recording paused for this mission: the way back.
              if (_answeredByVoice && _verdict?.heard != null) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.verdictHeard(_verdict!.heard!),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: colors.textSecondary),
                ),
              ] else if (quiet) ...[
                const SizedBox(height: 10),
                ResumeRecordingButton(missionKey: widget.missionKey),
              ],
            ],
          ),
        ).withMotion(context, (a) => a.fadeIn(duration: 220.ms).slideX(begin: 0.08, end: 0, duration: 260.ms, curve: Curves.easeOutCubic)),
      ];
      if (!_answeredByVoice && !quiet) {
        microphone = RecordTake(
          key: ValueKey('take-$_exchange'),
          onRecordStart: () => setState(() => _saidLine = false),
          voiceLocale: plan.voiceLocale,
          centered: true,
          check: SpeechTarget(expressionId: exchange.answer.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key),
          onVerdict: (verdict) => _onVerdict(exchange, verdict),
          onTake: (_) => setState(() => _saidLine = true),
          onContinueWithoutRecording: waitingForTake
              ? () {
                  ref.read(appStateProvider.notifier).setMissionQuiet(widget.missionKey, true);
                  _nextExchange(plan);
                }
              : null,
        );
      }
    } else {
      turn = [
        if (cue != null) ...[
          const SizedBox(height: 4),
          Text(l10n.missionWhatDoYouAnswer, style: displayStyle(size: 17, color: colors.textPrimary, bold: false)),
          const SizedBox(height: 6),
        ],
        // The replies to choose from (tests reach them by this key: the thread above may hold the same words).
        Column(
          key: const ValueKey('replies'),
          children: [
            for (var i = 0; i < exchange.options.length; i++)
              OptionTile(
                semantics: exchange.options[i].displayLabel(display: appState.scriptDisplay),
                locale: contentLanguageOf(plan.track),
                state: _selected == i ? (i == exchange.answerIndex ? OptionState.right : OptionState.wrong) : OptionState.idle,
                onTap: () => _choose(exchange, i),
                child: TargetText(expression: exchange.options[i], track: plan.track, fontSize: 17),
              ),
          ],
        ),
        if (wrong)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(l10n.missionWrong, style: TextStyle(fontSize: 13.5, color: colors.error)).withMotion(context, (a) => a.fadeIn(duration: 200.ms)),
          ),
      ];
      // With a server that checks speech: answer out loud first, the options above are the fallback.
      if (canAnswerOutLoud) {
        microphone = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.mic, size: 16, color: accent.primaryText),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    l10n.missionAnswerOutLoud,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: accent.primaryText),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              l10n.missionAnswerOutLoudHint,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, height: 1.35, color: colors.textSecondary),
            ),
            const SizedBox(height: 4),
            RecordTake(
              key: ValueKey('answer-$_exchange'),
              voiceLocale: plan.voiceLocale,
              centered: true,
              check: SpeechTarget(expressionId: exchange.answer.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key),
              onVerdict: (verdict) => _onSpokenAnswer(exchange, verdict),
            ),
          ],
        );
      }
    }

    final onward = _answered && !waitingForTake
        ? LearnPrimaryButton(
            label: _answeredByVoice || quiet ? l10n.next : l10n.sceneISaidIt,
            icon: _answeredByVoice || quiet ? LucideIcons.chevronRight : LucideIcons.check,
            onPressed: () => _nextExchange(plan),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _thread,
            padding: const EdgeInsets.only(top: 12, bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...thread, prompt, ...turn]),
          ),
        ),
        if (microphone != null || onward != null) ConversationDock(children: [?microphone, ?onward]),
      ],
    );
  }

  Widget _adventureExchange(MissionLearnPlan plan, MissionExchange exchange, {required bool quiet, required bool canAnswerOutLoud, required bool waiting}) {
    final app = ref.watch(appStateProvider);
    final l = context.l10n;
    final check = _answered || _localReply
        ? null
        : prepareExpression(
            context,
            ref,
            plan,
            exchange.answer,
            ready: () {
              _usedHelp = true;
              _introduce();
            },
          );
    if (check != null) return check;
    final colors = app.callColors;
    final canRecall = canAnswerOutLoud || (!quiet && ref.watch(takeRecorderFactoryProvider) != null);
    final line = _answered || _localReply ? exchange.answer : exchange.cue;
    void assess(bool matched) {
      final path = app.learner.journey;
      final id = exchange.answer.id;
      if (path != null) ref.read(appStateProvider.notifier).setJourney(path.selfCheck(id, matched: matched));
      _firstTry.putIfAbsent(id, () => matched && !_usedHelp);
      _nextExchange(plan);
    }

    final expert = app.learner.journey?.directConversation == true;
    final flexible = app.learner.journey?.startsInDialogue == true;
    final goal = replyGoal(narrationWords(plan.source) ?? l, plan, exchange.answer, expert: expert);
    final wrong = _selected != null && _selected != exchange.answerIndex;
    final visible = <SceneLine>[
      for (final x in plan.exchanges.take(_exchange + 1)) ...[
        if (x.cue case final cue?) SceneLine(expression: cue, speakerName: plan.characterName),
        if (x != exchange || _answered || _localReply) SceneLine(expression: x.answer, speakerName: l.you),
      ],
    ];
    Future<void> choices() async {
      _usedHelp = true;
      final selected = await showModalBottomSheet<int>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * .84),
        builder: (context) => SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            children: [
              Text(goal, style: displayStyle(size: 18, color: app.colors.textPrimary)),
              const SizedBox(height: 12),
              for (final (i, option) in exchange.options.indexed)
                OptionTile(
                  semantics: option.displayLabel(display: app.scriptDisplay),
                  locale: contentLanguageOf(plan.track),
                  state: wrong && i == _selected ? OptionState.wrong : OptionState.idle,
                  onTap: () => Navigator.pop(context, i),
                  child: TargetText(expression: option, track: plan.track, fontSize: 18),
                ),
            ],
          ),
        ),
      );
      if (mounted && selected != null && !_answered && _phase == _Phase.exchange && plan.exchanges[_exchange] == exchange) _choose(exchange, selected);
    }

    void stopAudio() {
      _utterance++;
      _sayLater?.cancel();
      ref.read(narratorProvider)?.stop();
      setState(() {
        _saidLine = false;
        _speaking = false;
      });
    }

    return TurnLayout(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (line != null)
            TurnLine(
              key: ValueKey('$_exchange-$_answered-$_localReply'),
              plan: plan,
              line: line,
              byLearner: _answered || _localReply,
              heading: _localReply
                  ? (_answered ? l.exampleResponse : l.journeyExplained)
                  : _answered
                  ? (_answeredByVoice ? l.missionAnsweredOutLoud : l.missionYourReply)
                  : plan.characterName,
              history: visible,
              allowFade: !_answered && !_localReply,
              onHelp: () {
                if (!_answered) _usedHelp = true;
              },
            )
          else ...[
            Text(l.journeyMemory, style: displayStyle(size: 15, color: app.callAccent.primaryText)),
            const SizedBox(height: 10),
            Text(
              goal,
              textAlign: TextAlign.center,
              style: displayStyle(size: 21, color: colors.textPrimary),
            ),
            ReadAloudButton(onPressed: () => _introduce(asked: true)),
          ],
          if (wrong && !_localReply)
            Text(
              l.missionWrong,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.error),
            ),
          if (_localReply)
            Text(_answered ? l.verdictUnderstood : l.journeyCompare, textAlign: TextAlign.center)
          else if (!_answered && exchange.cue != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                goal,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary),
              ),
            ),
        ],
      ),
      actions: [
        if (!_answered) ...[
          if (canRecall) ...[
            RecordTake(
              key: ValueKey('answer-$_exchange'),
              voiceLocale: plan.voiceLocale,
              centered: true,
              lesson: _checks,
              isEquivalent: flexible ? (heard) => acceptsParaphrase(plan, exchange.answer, heard) : null,
              onEquivalent: () {
                // Correct for practice. No independent grade or recording
                // against the reference sentence for a different wording.
                _firstTry.putIfAbsent(exchange.answer.id, () => true);
                setState(() {
                  _localReply = true;
                  _answered = true;
                  _answeredByVoice = true;
                  _cue = _reaction(true);
                });
              },
              onAttemptLimit: () => _defer(plan),
              onRecordStart: () {
                stopAudio();
                setState(() => _localReply = false);
              },
              onPending: (v) => setState(() => _pendingAnswer = v),
              check: canAnswerOutLoud
                  ? SpeechTarget(expressionId: exchange.answer.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key)
                  : null,
              onTake: (outcome) {
                if (outcome == TakeOutcome.recorded || outcome == TakeOutcome.unchecked) setState(() => _localReply = true);
              },
              onVerdict: (verdict) => _onSpokenAnswer(exchange, verdict),
            ),
            if (_localReply)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  TextButton(onPressed: () => assess(false), child: Text(l.journeyPracticeAgain)),
                  FilledButton(onPressed: () => assess(true), child: Text(l.journeyGotIt)),
                ],
              )
            else if (!_pendingAnswer)
              TextButton.icon(onPressed: choices, icon: const Icon(LucideIcons.list, size: 18), label: Text(l.journeyChoices)),
          ] else
            LearnPrimaryButton(label: l.journeyChoices, icon: LucideIcons.list, onPressed: choices),
        ] else ...[
          if (!_answeredByVoice && !quiet)
            RecordTake(
              key: ValueKey('take-$_exchange'),
              voiceLocale: plan.voiceLocale,
              centered: true,
              lesson: _checks,
              isEquivalent: flexible ? (heard) => acceptsParaphrase(plan, exchange.answer, heard) : null,
              onEquivalent: () => setState(() => _saidLine = true),
              onAttemptLimit: () => _defer(plan),
              onRecordStart: stopAudio,
              check: SpeechTarget(expressionId: exchange.answer.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key),
              onVerdict: (v) => _onVerdict(exchange, v),
              onTake: (_) => setState(() => _saidLine = true),
              onContinueWithoutRecording: waiting
                  ? () {
                      ref.read(appStateProvider.notifier).setMissionQuiet(widget.missionKey, true);
                      _nextExchange(plan);
                    }
                  : null,
            ),
          if (quiet) ResumeRecordingButton(missionKey: widget.missionKey),
          if (!waiting)
            LearnPrimaryButton(label: widget.rehearsal ? l.missionComplete : l.next, icon: LucideIcons.chevronRight, onPressed: () => _nextExchange(plan)),
        ],
      ],
    );
  }

  Widget _recapView(MissionLearnPlan plan) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    if (appState.learner.adventure) {
      final path = appState.learner.journey;
      if (!_freeTurnDone && path != null && path.minutes >= 10) {
        return FreeTurn(plan: plan, path: path, done: () => setState(() => _freeTurnDone = true));
      }
      final answers = plan.exchanges.map((e) => e.answer);
      final independent = answers.where((e) => path?.independent.contains(e.id) == true).length;
      final review = answers.where((e) => path?.support.contains(e.id) == true);
      return TurnLayout(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeloWidget(state: MeloState.happy, courseTrackId: appState.activeTrackId, size: 82),
            const SizedBox(height: 12),
            Text(l10n.journeySummary, style: displayStyle(size: 23, color: colors.textPrimary)),
            const SizedBox(height: 12),
            Text('${l10n.journeyIndependent} · $independent / ${answers.length}', textAlign: TextAlign.center),
            if (review.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('${l10n.journeyFocus} · ${review.length}', style: TextStyle(color: appState.accent.primaryText)),
              const SizedBox(height: 6),
              TargetText(expression: review.first, track: plan.track, textAlign: TextAlign.center, fontSize: 21),
              Text(plan.shortMeaningOf(review.first), textAlign: TextAlign.center),
            ],
            TextButton.icon(
              onPressed: () => dialogueSheet(context, plan, plan.sceneLines),
              icon: const Icon(LucideIcons.messagesSquare, size: 18),
              label: Text(l10n.journeyScript),
            ),
          ],
        ),
        actions: [
          LearnPrimaryButton(
            label: _wasCompleted ? l10n.missionComplete : '${l10n.missionComplete} (${l10n.xpGain(XpAmounts.missionCompleted)})',
            icon: LucideIcons.sparkles,
            onPressed: () => _complete(plan),
          ),
        ],
      );
    }
    final answers = <String, MissionExchange>{for (final x in plan.exchanges) x.answer.id: x};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        Row(
          children: [
            MeloWidget(state: MeloState.happy, courseTrackId: appState.activeTrackId, size: 48),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(l10n.missionRecapTitle, style: displayStyle(size: 22, color: colors.textPrimary)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(
            children: [
              for (final x in answers.values)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      // How the reply went: right the first time (and understood, where it was checked), or to review.
                      Icon(
                        (_firstTry[x.answer.id] ?? true) && (_spoken[x.answer.id] ?? true) ? LucideIcons.circleCheck : LucideIcons.rotateCcw,
                        size: 18,
                        color: (_firstTry[x.answer.id] ?? true) && (_spoken[x.answer.id] ?? true) ? colors.success : colors.amberText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TargetText(expression: x.answer, track: plan.track, fontSize: 17),
                            const SizedBox(height: 2),
                            Text(plan.meaningOf(x.answer), style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                          ],
                        ),
                      ),
                      ListenButtons(text: x.answer.text, expressionId: x.answer.id, locale: plan.voiceLocale, compact: true, slow: false),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LearnPrimaryButton(
            label: _wasCompleted ? l10n.missionComplete : '${l10n.missionComplete} (${l10n.xpGain(XpAmounts.missionCompleted)})',
            icon: LucideIcons.sparkles,
            onPressed: () => _complete(plan),
          ),
        ),
      ],
    );
  }

  Widget _completedView(MissionLearnPlan plan) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final course = appState.activeCourse;
    final next = course == null ? null : appState.nextMission(course);
    if (appState.learner.adventure) {
      final talk = ref.watch(liveCallCourseProvider) != null && ref.watch(missionOnServerProvider(widget.missionKey));
      return Stack(
        children: [
          TurnLayout(
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MeloWidget(state: MeloState.celebrate, courseTrackId: appState.activeTrackId, size: 90),
                const SizedBox(height: 12),
                Text(
                  l10n.missionCompleted,
                  style: displayStyle(size: 25, color: colors.textPrimary),
                  textAlign: TextAlign.center,
                ),
                Text(_wasCompleted ? l10n.missionXpOnce : l10n.xpGain(XpAmounts.missionCompleted), style: displayStyle(size: 19, color: accent.primaryText)),
                if (_newReviewCards > 0) Text(l10n.missionJoinReview(_newReviewCards), textAlign: TextAlign.center),
                if (_review != null)
                  MissionReviewLink(_review!)
                else if (_reportAsked)
                  TextButton.icon(
                    onPressed: () => context.push(reportRoute(widget.missionKey)),
                    icon: const Icon(LucideIcons.audioLines, size: 18),
                    label: Text(l10n.speechReview),
                  ),
                if (talk)
                  TextButton.icon(
                    onPressed: () => context.pushReplacement('/call/${widget.missionKey}'),
                    icon: const Icon(LucideIcons.phoneCall, size: 18),
                    label: Text(l10n.missionTryLiveCall),
                  ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => context.go('/'), child: Text(l10n.journeyStages)),
              if (next != null && next.key != widget.missionKey)
                LearnPrimaryButton(
                  label: continuationLabel(l10n, next, plan.source),
                  icon: LucideIcons.arrowRight,
                  onPressed: () => context.pushReplacement('/learn/${next.key}/scene'),
                ),
            ],
          ),
          Positioned.fill(child: ConfettiBurst(colors: [accent.primary, colors.celebrationA, colors.celebrationB, colors.success, colors.amber])),
        ],
      );
    }
    final completed = Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeloWidget(
              state: MeloState.celebrate,
              courseTrackId: appState.activeTrackId,
              size: 110,
            ).withMotion(context, (a) => a.scale(begin: const Offset(0.6, 0.6), duration: 650.ms, curve: Curves.elasticOut)),
            const SizedBox(height: 20),
            Text(
              switch (appState.learner.firstName) {
                final name? => l10n.missionCompletedNamed(name),
                null => l10n.missionCompleted,
              },
              textAlign: TextAlign.center,
              style: displayStyle(size: 28, color: colors.textPrimary),
            ),
            const SizedBox(height: 8),
            if (_wasCompleted)
              Text(
                l10n.missionXpOnce,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: accent.primaryText),
              )
            else
              CountUp(
                value: XpAmounts.missionCompleted,
                builder: (context, xp) => Text(
                  l10n.xpGain(xp),
                  textAlign: TextAlign.center,
                  style: displayStyle(size: 24, color: accent.primaryText),
                ),
              ),
            if (_newReviewCards > 0) ...[
              const SizedBox(height: 6),
              Text(
                l10n.missionJoinReview(_newReviewCards),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: colors.textSecondary),
              ),
            ],
            if (_spoken.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.mic, size: 15, color: colors.success),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      l10n.missionSpokenSummary(_spoken.values.where((understood) => understood).length, _spoken.length),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: colors.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            if (_reportAsked) ...[const SizedBox(height: 18), MissionReportCard(chapterKey: plan.mission.chapterKey, missionKey: widget.missionKey)],
            const SizedBox(height: 28),
            if (next != null && next.key != widget.missionKey)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LearnPrimaryButton(
                  label: l10n.missionNext,
                  icon: LucideIcons.chevronRight,
                  onPressed: () => context.pushReplacement('/path/${next.key}'),
                ),
              ),
            if (ref.watch(liveCallCourseProvider) != null && ref.watch(missionOnServerProvider(widget.missionKey)))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: OutlinedButton.icon(
                  onPressed: () => context.pushReplacement('/call/${widget.missionKey}'),
                  icon: const Icon(LucideIcons.phoneCall, size: 18),
                  label: Text(l10n.missionTryLiveCall),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: accent.primaryText,
                    side: BorderSide(color: accent.primary),
                  ),
                ),
              )
            // Signed out on a course with live calls: the same practice, behind a free account.
            else if (ref.watch(callsNeedAccountProvider))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: OutlinedButton.icon(
                  onPressed: () => context.push('/account'),
                  icon: const Icon(LucideIcons.phoneCall, size: 18),
                  label: Text(l10n.missionLiveCallAccount),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: accent.primaryText,
                    side: BorderSide(color: accent.primary),
                  ),
                ),
              ),
            // The same phrases, another way: the games (once there is enough to play with).
            if (ref.watch(gamesAvailableProvider))
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: accent.primaryText),
                onPressed: () => context.go('/play'),
                icon: const Icon(LucideIcons.gamepad2, size: 18),
                label: Text(l10n.pathPlayGames, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => context.popOrHome(),
              child: Text(
                l10n.missionBackToPath,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: accent.primaryText),
              ),
            ),
          ],
        ),
      ),
    );
    return Stack(
      children: [
        completed,
        Positioned.fill(child: ConfettiBurst(colors: [accent.primary, colors.celebrationA, colors.celebrationB, colors.success, colors.amber])),
      ],
    );
  }
}
