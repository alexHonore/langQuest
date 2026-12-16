import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../navigation/nav.dart';
import '../../core/audio/ambience.dart';
import '../../core/backend/narrator.dart';
import '../../core/backend/server_voice.dart';
import '../../core/backend/speech_check.dart';
import '../../core/layout/motion.dart';
import '../../core/services/app_state.dart';
import '../../core/services/learner_state.dart';
import '../../core/services/lesson_speech.dart';
import '../../core/services/speech_service.dart';
import '../../l10n/l10n.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import '../scenes/animated_scene.dart';
import '../scenes/scene_ambience.dart';
import '../adventure/turn_layout.dart';
import '../adventure/story_stage.dart';
import '../adventure/story_widgets.dart';
import '../characters/clay_face.dart';
import '../adventure/encounter.dart';
import 'episode_briefing.dart';
import 'learn_content.dart';
import 'learn_logic.dart';
import 'learn_providers.dart';
import 'learn_widgets.dart';
import 'record_take.dart';

/// L1 — "watch it happen": the mission's dialogue plays line by line. The character's lines are heard (device
/// voice when one exists for the variety, labelled synthetic), every line shows in the target script with its
/// romanization and meaning, and on the learner's own lines the learner shadows it out loud (and, where the device
/// can record, records it to hear next to the reference). Nothing is scored and nothing is asked yet. The lines
/// already heard stay above as the thread of the conversation, under the place where it happens; the thread scrolls,
/// so the line being taught is never cut at any text size.
class SceneLessonScreen extends ConsumerStatefulWidget {
  final String missionKey;
  const SceneLessonScreen({super.key, required this.missionKey});

  @override
  ConsumerState<SceneLessonScreen> createState() => _SceneLessonScreenState();
}

class _SceneLessonScreenState extends ConsumerState<SceneLessonScreen> {
  int _index = 0;
  final _checks = LessonSpeech();
  bool _speaking = false;
  int _utterance = 0;
  late final SpeechService _speech;

  /// The learner's line has to be said (with a microphone) before moving on.
  bool _saidLine = false;

  /// The conversation so far, above the line being taught: it follows the newest line.
  final _thread = ScrollController();

  /// The episode's cold open, before its first line (not when the scene is resumed).
  bool _briefing = false;

  /// The narrator has read the situation (in the cold open): the first line does not read it again.
  bool _situationRead = false;

  /// The sound of the place, under the scene (with sounds on).
  late final AmbienceController _ambience;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
    _ambience = AmbienceController(ref.read(ambienceLoopFactoryProvider));
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    final saved = ref.read(appStateProvider).checkpoint(widget.missionKey, PathStop.learn);
    if (plan != null && saved != null && saved.activity == LessonActivity.scene) {
      final resumed = plan.sceneLines.indexWhere((line) => line.expression.id == saved.stepId);
      if (resumed >= 0) _index = resumed;
    }
    _briefing = plan != null && plan.sceneLines.isNotEmpty && _index == 0 && saved == null && EpisodeBriefing.briefs(plan);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (plan != null && plan.sceneLines.isNotEmpty && ref.read(appStateProvider).learner.placeSounds) {
        if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) _ambience.play(place);
      }
      if (_briefing) {
        _readSituation();
      } else {
        _speakCurrent();
      }
    });
    if (_index > 0) _followThread();
  }

  @override
  void dispose() {
    _ambience.stop();
    _speech.stop();
    _thread.dispose();
    super.dispose();
  }

  /// The cold open: the narrator reads the situation, once.
  Future<void> _readSituation() async {
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    final note = plan?.mission.sceneNoteIn(plan.source);
    if (note == null) return;
    final token = ++_utterance;
    await narrationReady(ref);
    if (!mounted || token != _utterance || !_briefing) return;
    final read = readAloudFor(ref);
    if (read == null) return;
    _situationRead = true;
    await read.narrator.say(note);
  }

  /// The scene's sound button: the learner's setting, heard (or silenced) at once.
  void _setPlaceSounds(MissionLearnPlan plan, bool on) {
    ref.read(appStateProvider.notifier).setPlaceSounds(on);
    if (!on) {
      _ambience.stop();
    } else if (ambienceOf(sceneIdForMission(plan.mission)) case final place?) {
      _ambience.play(place);
    }
  }

  /// Into the scene: its first line.
  void _enter() {
    ref.read(narratorProvider)?.stop();
    setState(() => _briefing = false);
    _speakCurrent();
  }

  /// Brings the line being taught into view (after the frame that added it).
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

  Future<void> _speakCurrent({bool slow = false}) async {
    final plan = ref.read(learnPlanProvider(widget.missionKey));
    if (plan == null) return;
    final token = ++_utterance;
    ref.read(narratorProvider)?.stop();
    // Read aloud: the scene's context before its first line, and "Your line — say it out loud" before the learner's.
    await narrationReady(ref);
    if (!mounted || token != _utterance) return;
    final read = readAloudFor(ref);
    if (read != null) {
      final note = _index == 0 && !_situationRead ? plan.mission.sceneNoteIn(plan.source) : null;
      if (note != null) await read.narrator.say(note);
      if (!mounted || token != _utterance) return;
      if (plan.sceneLines[_index].byLearner && !(ref.read(appStateProvider).learner.adventure && ref.read(appStateProvider).progress.quietMissions.contains(widget.missionKey))) {
        await read.narrator.say(read.words.sceneYourLine);
      }
      if (!mounted || token != _utterance) return;
    }
    // The course's voice: the server's AI voice (signed in), else the device's, else none.
    final voice = await ref.read(lineVoiceProvider(plan.voiceLocale).future);
    if (!voice.available || !mounted || token != _utterance) return;
    setState(() => _speaking = true);
    final line = plan.sceneLines[_index].expression;
    await voice.say(text: line.text, expressionId: line.id, slow: slow);
    // A newer line may have started meanwhile; only the latest utterance clears the speaking state.
    if (mounted && token == _utterance) setState(() => _speaking = false);
  }

  void _next(MissionLearnPlan plan) {
    _checks.stage(ref, plan.mission);
    final save = ref.read(appStateProvider.notifier);
    if (_index < plan.sceneLines.length - 1) {
      _saidLine = false;
      setState(() => _index++);
      save.saveCheckpoint(widget.missionKey, LessonCheckpoint(LessonActivity.scene, plan.sceneLines[_index].expression.id));
      _followThread();
      _speakCurrent();
    } else {
      _utterance++;
      _speech.stop();
      if (ref.read(appStateProvider).learner.adventure && plan.exchanges.isNotEmpty) {
        save.completeStop(widget.missionKey, PathStop.learn);
        final step = Encounter.of(plan) == null ? 'mission' : 'choice';
        context.pushReplacement('/$step/${widget.missionKey}');
        return;
      }
      if (plan.phrases.firstOrNull case final phrase?) {
        save.saveCheckpoint(widget.missionKey, LessonCheckpoint(LessonActivity.cards, phrase.id));
      }
      context.pushReplacement('/learn/${widget.missionKey}/cards');
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(learnPlanProvider(widget.missionKey));
    if (plan == null || plan.sceneLines.isEmpty) return const MissionUnavailable();
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final accent = appState.accent;
    final l10n = context.l10n;
    final index = _index.clamp(0, plan.sceneLines.length - 1);
    final line = plan.sceneLines[index];
    final voice = ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value;
    final hasVoice = voice?.canSay(expressionId: line.expression.id) ?? false;
    for (final upcoming in plan.sceneLines.skip(index).take(2)) {
      voice?.prepareRecording(upcoming.expression.id);
    }
    final learnerTurn = line.byLearner;
    final meloState = _speaking ? MeloState.curious : (learnerTurn ? MeloState.welcome : MeloState.companion);
    final sceneId = sceneIdForMission(plan.mission);
    final isLast = index == plan.sceneLines.length - 1;
    final note = plan.noteOf(line.expression);
    final quiet = appState.progress.quietMissions.contains(widget.missionKey);
    final waiting = learnerTurn && !quiet && speakingRequired(ref) && !_saidLine;
    final title = l10n.sceneTitle(plan.mission.titleIn(plan.source) ?? '');

    // The place's sound button, after its name on the stage (none where the place has no sound).
    final placeSound = ambienceOf(sceneId) == null ? null : PlaceSoundButton(on: appState.learner.placeSounds, onChanged: (on) => _setPlaceSounds(plan, on));

    if (_briefing) {
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            children: [
              LearnTopBar(title: title, step: 1, total: plan.sceneLines.length, onClose: () => context.popOrHome()),
              Expanded(
                child: EpisodeBriefing(plan: plan, titleAction: placeSound),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: LearnPrimaryButton(label: l10n.briefingEnter, icon: LucideIcons.chevronRight, onPressed: _enter),
              ),
            ],
          ),
        ),
      );
    }

    // The learner's line: the microphone waits in the dock, under the conversation.
    final microphone = learnerTurn && !quiet
        ? RecordTake(
            key: ValueKey('take-$index'),
            centered: true,
            lesson: appState.learner.adventure ? _checks : null,
            onAttemptLimit: () => _next(plan),
            onRecordStart: () {
              if (appState.learner.adventure) {
                _utterance++;
                ref.read(narratorProvider)?.stop();
              }
              setState(() => _saidLine = false);
            },
            voiceLocale: plan.voiceLocale,
            check: SpeechTarget(expressionId: line.expression.id, chapterKey: plan.mission.chapterKey, missionKey: plan.mission.key),
            onTake: (_) => setState(() => _saidLine = true),
            onContinueWithoutRecording: waiting
                ? () {
                    ref.read(appStateProvider.notifier).setMissionQuiet(widget.missionKey, true);
                    _next(plan);
                  }
                : null,
          )
        : null;
    final onward = waiting
        ? null
        : LearnPrimaryButton(
            label: appState.learner.adventure
                ? (isLast ? (Encounter.of(plan) == null ? l10n.journeyTrial : l10n.journeyChallenge) : l10n.next)
                : learnerTurn && !quiet
                ? l10n.sceneISaidIt
                : (isLast ? l10n.sceneLearnPhrases : l10n.next),
            icon: LucideIcons.chevronRight,
            onPressed: () => _next(plan),
          );

    if (appState.learner.adventure) {
      final h = MediaQuery.sizeOf(context).height;
      final stage = (h * .27).clamp(88.0, 238.0);
      return Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            children: [
              LearnTopBar(title: plan.mission.titleIn(plan.source) ?? '', step: index + 1, total: plan.sceneLines.length, onClose: () => context.popOrHome()),
              if (h >= 520)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Stack(
                    children: [
                      StoryStage(plan: plan, height: stage, speaking: _speaking && !learnerTurn, cue: _saidLine && learnerTurn ? ClayCue(ClayReaction.pleased, index) : null),
                      if (placeSound != null) Positioned(top: 6, right: 6, child: placeSound),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: TurnLayout(
                    content: Column(
                      key: ValueKey(index),
                      children: [
                        const SizedBox(height: 10),
                        StoryDialogue(
                          plan: plan,
                          line: line.expression,
                          name: learnerTurn ? (quiet ? l10n.missionYourReply : l10n.sceneYourLine) : line.speakerName,
                          ai: ref.watch(lineVoiceProvider(plan.voiceLocale)).asData?.value.aiFor(line.expression.id) ?? false,
                          say: hasVoice ? (slow) => _speakCurrent(slow: slow) : null,
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: l10n.journeyScript,
                              onPressed: () => dialogueSheet(context, plan, plan.sceneLines.take(index + 1)),
                              icon: const Icon(LucideIcons.messagesSquare, size: 18),
                            ),
                            Flexible(
                              child: TextButton.icon(
                                icon: const Icon(LucideIcons.lightbulb, size: 18),
                                label: Text(l10n.journeyMore),
                                onPressed: () => dialogueSheet(context, plan, [line], explain: true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ).withMotion(context, (a) => a.fadeIn(duration: 240.ms).slideX(begin: learnerTurn ? .06 : -.06, end: 0, duration: 280.ms)),
                    actions: [
                      if (learnerTurn && quiet) ResumeRecordingButton(missionKey: widget.missionKey),
                      ?microphone,
                      ?onward,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            LearnTopBar(title: title, step: index + 1, total: plan.sceneLines.length, onClose: () => context.popOrHome()),
            // The place, with who is speaking: the character, or the learner.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Builder(
                builder: (context) {
                  final height = (MediaQuery.sizeOf(context).height * 0.17).clamp(96.0, 150.0);
                  final badge = (height * 0.42).clamp(40.0, 60.0);
                  return AnimatedSceneWidget(
                    sceneId: sceneId,
                    title: sceneTitle(l10n, sceneId),
                    height: height,
                    showTimeToggle: false,
                    titleAction: placeSound,
                    child: Stack(
                      children: [
                        Center(
                          child: CharacterBadge(
                            name: learnerTurn ? l10n.you : line.speakerName,
                            speaking: _speaking && !learnerTurn,
                            size: badge,
                            look: plan.characterLook,
                            learner: learnerTurn,
                          ),
                        ),
                        Positioned(
                          left: 8,
                          bottom: 6,
                          child: MeloWidget(state: meloState, courseTrackId: appState.activeTrackId, size: (badge * 0.8).clamp(34.0, 52.0)),
                        ),
                        if (hasVoice)
                          Positioned(
                            right: 10,
                            top: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: const Color(0xB30B0913), borderRadius: BorderRadius.circular(10)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.audioLines, size: 12, color: Colors.white70),
                                  const SizedBox(width: 4),
                                  Text(l10n.syntheticVoice, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            // The conversation so far, then the line being taught: who says it, target text (+ romanization),
            // meaning, and the note when there is one.
            Expanded(
              child: SingleChildScrollView(
                controller: _thread,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final past in plan.sceneLines.take(index))
                      LineBubble(
                        expression: past.expression,
                        track: plan.track,
                        meaning: plan.meaningOf(past.expression),
                        byLearner: past.byLearner,
                        speakerName: past.speakerName,
                        speakerLook: plan.characterLook,
                        faded: true,
                        fontSize: 16,
                      ),
                    Padding(
                      key: ValueKey(index),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      child: Column(
                        crossAxisAlignment: learnerTurn ? CrossAxisAlignment.center : CrossAxisAlignment.start,
                        children: [
                          Text(
                            learnerTurn ? l10n.sceneYourLine : line.speakerName,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: learnerTurn ? accent.primaryText : colors.textMuted),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: TargetText(
                              expression: line.expression,
                              track: plan.track,
                              fontSize: learnerTurn ? 30 : 24,
                              textAlign: learnerTurn ? TextAlign.center : TextAlign.start,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            plan.meaningOf(line.expression),
                            textAlign: learnerTurn ? TextAlign.center : TextAlign.start,
                            style: TextStyle(fontSize: 15, height: 1.3, color: colors.textSecondary),
                          ),
                          if (note != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              note,
                              textAlign: learnerTurn ? TextAlign.center : TextAlign.start,
                              style: TextStyle(fontSize: 12.5, color: colors.textMuted),
                            ),
                          ],
                          const SizedBox(height: 10),
                          ListenButtons(text: line.expression.text, expressionId: line.expression.id, locale: plan.voiceLocale, compact: true),
                          if (learnerTurn && quiet) ...[const SizedBox(height: 20), ResumeRecordingButton(missionKey: widget.missionKey)],
                        ],
                      ),
                      // Each line arrives from its speaker's side, as in a conversation.
                    ).withMotion(context, (a) => a.fadeIn(duration: 260.ms).slideX(begin: learnerTurn ? 0.1 : -0.1, end: 0, duration: 300.ms, curve: Curves.easeOutCubic)),
                  ],
                ),
              ),
            ),
            if (microphone != null || onward != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ConversationDock(children: [?microphone, ?onward]),
              ),
          ],
        ),
      ),
    );
  }
}
