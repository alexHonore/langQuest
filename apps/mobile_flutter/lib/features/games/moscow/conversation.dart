import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/audio/clip_player.dart';
import '../../../core/audio/word_clips.dart';
import '../../../core/audio/course_speech.dart';
import '../../../core/audio/take_recorder.dart';
import '../../../core/backend/account.dart';
import '../../../core/backend/moscow_usage.dart';
import '../../../core/backend/server_voice.dart';
import '../../../core/backend/speech_check.dart';
import '../../../core/content/content_bundle.dart';
import '../../../core/learning/learner_brief.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/learner_store.dart';
import '../../../core/services/speech_service.dart';
import '../../call/call_screen.dart' show liveCallCourseProvider;
import '../../call/call_session.dart';
import '../../learn/record_take.dart';
import 'city_controls.dart';
import 'dialogue.dart';
import 'microphone.dart';
import 'guest.dart';
import 'bubble.dart';
import 'neighborhood.dart';
import 'preferences.dart';

// A grant for local playback must never authorize an upload. Version the
// disclosure separately from the avatar, progress and account sync.
enum _VoiceUse {
  cloudflare(
    'Quand vous relâchez le bouton, votre réponse audio est envoyée à Cloudflare pour être transcrite. Le jeu utilise le texte pour vérifier votre réponse ou poursuivre la conversation. Gemini reçoit via OpenRouter le texte des répliques et des suggestions du jeu pour les lire à voix haute.',
  ),
  local('Vous pouvez écouter votre voix et la comparer au modèle sur cet appareil. Aucun enregistrement n’est envoyé.'),
  online('Votre réponse audio est envoyée au service de reconnaissance vocale de LangQuest pour être vérifiée. Le jeu ne conserve pas votre enregistrement.'),
  retained('Votre réponse audio est envoyée au service de reconnaissance vocale de LangQuest pour être vérifiée. Votre compte conserve les enregistrements.');

  const _VoiceUse(this.disclosure);
  final String disclosure;
  String get key => 'langquest.moscow.microphone.v1.$name';
}

class StreetConversation extends ConsumerStatefulWidget {
  const StreetConversation({
    super.key,
    required this.person,
    required this.course,
    required this.prefs,
    required this.world,
    required this.level,
    required this.player,
    this.familiar = false,
    this.usual,
    this.practice,
    this.done = 0,
    this.keyboard = false,
    this.onTurn,
    this.onLeave,
  });
  final Neighbor person;
  final Course course;
  final CitySettings prefs;
  final Neighborhood world;
  final int level;
  final ClipPlayer? player;
  final bool familiar;
  final String? usual;
  final Phrase? practice;
  // Words of [practice] already produced in the Carnet before speaking.
  final int done;
  // The on-screen keyboard is up. The screen says so: its Scaffold hides the
  // inset from everything below it, so this was always read as false here.
  final bool keyboard;
  final void Function(String? drink, bool assisted)? onTurn;
  // Ends the encounter and returns to the walk.
  final VoidCallback? onLeave;
  @override
  ConsumerState<StreetConversation> createState() => StreetConversationState();
}

class StreetConversationState extends ConsumerState<StreetConversation> {
  late StreetDialogue dialogue = _newDialogue();
  StreetDialogue _newDialogue() =>
      StreetDialogue(widget.person, widget.course, level: level, familiar: widget.familiar, usual: widget.usual, practice: widget.practice)..resume(widget.done);
  late final SpeechService speech;
  ClipPlayer? get player => widget.player;
  bool get autoVoice => widget.prefs.autoVoice ?? ref.read(appStateProvider).learner.readAloud;
  void _arm() {
    if (autoVoice) prepareReplies(player);
  }

  final history = <Map<String, String>>[];
  Phrase? guestSuggestion, guestReply;
  final input = TextEditingController();
  bool slowVoice = false, waitingForVoice = false;
  CallSession? session;
  CallLine? liveLine;
  RecordedTake? preview;
  String? message, heard;
  bool translated = false, hint = false, typing = false, busy = false, recording = false, talking = false;
  int choice = 0, playId = 0;
  int get level => widget.level;
  bool get locked => recording || busy;
  bool get finished => dialogue.exchange.finished || session?.characterEnded == true;
  Reply get model => dialogue.exchange.replies[choice];
  Phrase get prompt {
    if (guestReply case final reply?) return reply;
    final live = liveLine;
    return live == null ? dialogue.prompt : Phrase(live.text ?? '', live.transliteration ?? '', live.gloss ?? '');
  }

  @override
  void initState() {
    super.initState();
    // Initialize the shared speech service while the ref is still active.
    speech = ref.read(speechServiceProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _autoplay();
    });
  }

  void _endSession() {
    session?.abandon();
    session?.dispose();
    session = null;
    liveLine = null;
    history.clear();
    guestSuggestion = guestReply = null;
  }

  final progress = ValueNotifier<double>(0);
  StreamSubscription<double>? _meter, _timing;

  void _silence() {
    unawaited(_meter?.cancel());
    unawaited(_timing?.cancel());
    _meter = _timing = null;
    widget.world
      ..talking = false
      ..voiceEnergy = 0;
    talking = waitingForVoice = false;
    slowVoice = false;
  }

  void _stop() {
    playId++;
    _silence();
    player?.stop();
    preview?.stop();
    unawaited(speech.stop());
  }

  // A line cut short or never started because a sheet was in front.
  bool unheard = false;

  /// Speaks the current line after a sheet has closed, if it changed what
  /// is said ([changed]) or covered a line the learner has not heard yet.
  void resumePrompt({bool changed = true}) {
    if (!locked && !finished && (changed || unheard)) _autoplay();
  }

  bool openSettings() {
    if (locked) return false;
    final cut = talking || waitingForVoice;
    setState(_stop);
    unheard = unheard || cut;
    return true;
  }

  @override
  void didUpdateWidget(StreetConversation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.person != widget.person || oldWidget.practice != widget.practice) {
      // A journal activity can replace a conversation with the same resident.
      _stop();
      _endSession();
      _resetTools();
      dialogue = _newDialogue();
      typing = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _autoplay();
      });
    } else if (oldWidget.level != level) {
      _stop();
      if (oldWidget.level == 5) _endSession();
      dialogue.setLevel(level);
      _resetTools();
    }
  }

  @override
  void dispose() {
    _stop();
    _endSession();
    preview?.dispose();
    input.dispose();
    progress.dispose();
    super.dispose();
  }

  void _autoplay() {
    if (!autoVoice || recording) return;
    // Behind a sheet, keep the line for when the sheet closes. It used to be
    // dropped, and the reply stayed silent until « Réécouter ».
    unheard = ModalRoute.isCurrentOf(context) == false;
    if (!unheard) unawaited(_say(prompt, npc: true, automatic: true));
  }

  Future<void> _say(Phrase phrase, {bool npc = false, bool slow = false, bool automatic = false}) async {
    if (recording) return;
    _stop();
    final id = playId;
    if (!automatic) prepareReplies(player);
    final live = npc ? liveLine : null;
    if (live != null && live.audioUrl == null && live.voicePending) {
      // The reply's text came first and is on screen: its voice is still on its way.
      setState(() {
        waitingForVoice = true;
        message = null;
      });
      await live.voice;
      if (!mounted || id != playId) return;
      if (liveLine != live) {
        // Another line took its place meanwhile, without a voice of its own being asked for.
        setState(_silence);
        return;
      }
    }
    final voice = ref.read(lineVoiceNowProvider('ru-RU'));
    final clip = phrase.clip;
    final bundled = voice?.bundled;
    final key = voice != null && voice.references.containsKey(phrase.id) ? voice.references[phrase.id] : phrase.id;
    final asset = bundled?.voices.clipOf(key);
    var url =
        (npc ? liveLine?.audioUrl : null) ??
        (phrase.word != null
            ? bundledClipUrl(wordClip('russian', phrase.word!))
            : clip != null
            ? bundledClipUrl('assets/sounds/beginner/$clip.mp3')
            : asset != null
            ? bundled!.location.clip(asset).toString()
            : null);
    // A signed-in live reply is the model's own text. The city voice only
    // reads the game's fixed lines and refused such a request, so a reply
    // that came without sound ended in a red « Audio indisponible ».
    final liveReply = npc && liveLine != null && phrase.audio == null;
    final publicLine = !liveReply && phrase != guestReply && phrase != guestSuggestion && !(dialogue.segmented && !npc);
    final cityVoice = url == null && phrase.audio == null && phrase.id == null && publicLine ? ref.read(courseSpeechProvider) : null;
    final audio = url != null || phrase.audio != null || cityVoice != null ? player : voice?.server?.player;
    progress.value = 0;
    setState(() {
      waitingForVoice = npc;
      slowVoice = npc && slow;
      if (npc) message = null;
    });
    void follow(double fraction) {
      if (!mounted || id != playId || !npc) return;
      if (!talking) {
        setState(() {
          waitingForVoice = false;
          widget.world.talking = talking = true;
        });
      }
      progress.value = fraction.clamp(0, 1);
    }

    if (npc && audio != null) {
      _timing = audio.progress.listen(follow);
      _meter = audio.levels.listen((level) {
        if (id == playId && mounted) widget.world.voiceEnergy = level;
      });
    }
    try {
      if (player != null && (phrase.audio != null || cityVoice != null)) {
        url = await (phrase.audio?.call() ?? cityVoice!.moscow(phrase.ru));
        if (!mounted || id != playId) return;
      }
      if (player != null && url != null) {
        final rate = slow ? slowPlaybackRate : 1.0;
        if (await playClip(player!, url, rate: rate) || !mounted || id != playId) return;
        // A mobile audio route may still be switching from capture to output.
        // Only retry the existing clip before any sound, never re-bill a turn.
        if (automatic && !talking) {
          await Future<void>.delayed(const Duration(milliseconds: 180));
          if (!mounted || id != playId) return;
          final played = await playClip(player!, url, rate: rate);
          if (played || !mounted || id != playId) return;
        }
      }
      if (voice?.canSay(expressionId: phrase.id) == true) {
        await voice!.say(text: phrase.ru, expressionId: phrase.id, slow: slow);
      } else if (liveReply && automatic) {
        // This reply came as text only. Reading goes on without an error.
      } else if (mounted && id == playId) {
        _error('Audio indisponible. Réessayez ou continuez par écrit.');
      }
    } catch (_) {
      if (mounted && id == playId) _error('Lecture indisponible. Vous pouvez continuer par écrit.');
    } finally {
      if (mounted && id == playId) setState(_silence);
    }
  }

  void _resetTools() {
    choice = 0;
    hint = false;
    translated = false;
    heard = null;
    message = null;
    input.clear();
    preview?.dispose();
    preview = null;
  }

  void _again() {
    _stop();
    _endSession();
    setState(() {
      _resetTools();
      dialogue = _newDialogue();
      typing = false;
    });
    _autoplay();
  }

  void _localAnswer(String text, {bool spoken = false}) {
    if (text.trim().isEmpty) return;
    final wasOrder = widget.practice == null && widget.person == Neighbor.dima && dialogue.stage == 'start';
    final ok = dialogue.respond(text, level: level, choice: choice);
    if (ok && (!dialogue.segmented || finished)) widget.onTurn?.call(wasOrder ? (dialogue.tea ? 'tea' : 'coffee') : null, level <= 3 || hint || translated);
    setState(() {
      if (ok) {
        _resetTools();
      } else {
        hint = level != 1;
        translated = false;
        message = null;
      }
      if (spoken && (level > 1 || !ok)) heard = text;
    });
    if (ok && (!dialogue.segmented || finished)) FocusManager.instance.primaryFocus?.unfocus();
    if (!dialogue.segmented || finished || !ok) _autoplay();
  }

  void _error(String value) {
    if (!mounted) return;
    setState(() => message = value);
  }

  Future<void> _send({RecordedTake? take}) async {
    if (locked || finished || ModalRoute.isCurrentOf(context) == false || take == null && input.text.trim().isEmpty) {
      take?.dispose();
      return;
    }
    _stop();
    _arm();
    final guest = ref.read(moscowGuestProvider);
    final checker = guest == null ? ref.read(speechCheckerProvider) : null;
    final live = widget.practice == null && widget.person.lesson.isNotEmpty && guest == null && level == 5 && ref.read(liveCallCourseProvider) != null;
    setState(() {
      busy = true;
      message = null;
      heard = null;
    });
    try {
      if (live) {
        await _live(take);
      } else if (guest != null && (level == 5 || take != null && checker == null)) {
        final words = take == null ? input.text.trim() : await guest.transcribe(take);
        if (!mounted) return;
        if (words.isEmpty) {
          _error('Aucune parole détectée. Réessayez.');
        } else if (level == 5 && widget.practice == null) {
          await _guestTurn(guest, words, take != null);
        } else {
          // Typed words were not heard by anyone. Do not caption them so.
          _localAnswer(words, spoken: take != null);
        }
      } else if (take == null) {
        _localAnswer(input.text.trim());
      } else if (checker != null) {
        final target = model.phrase;
        final verdict = await checker.check(take, SpeechTarget(moscow: true, expressionId: target.id ?? 'moscow', excerpt: target.ru, reading: target.latin));
        if (!mounted) return;
        if (verdict.kind == SpeechVerdictKind.noSpeech) {
          _error('Aucune parole détectée. Réessayez.');
        } else if (verdict.kind == SpeechVerdictKind.unsure || verdict.heard == null && !verdict.understood) {
          _error('Vérification incertaine. Réessayez ou écrivez votre réponse.');
        } else {
          _localAnswer(verdict.heard ?? target.ru, spoken: true);
        }
      } else {
        // No recognizer: let the learner compare and explicitly choose their
        // own meaning. Never advance automatically on a microphone signal.
        preview = take;
      }
    } on GuestLimit {
      if (!mounted) return;
      final reset = ref.read(moscowUsageProvider).value;
      if (reset != null && reset.isAfter(DateTime.now())) {
        _error(restMessage(reset, DateTime.now()));
        return;
      }
      _error('Limite temporaire. Réessayez plus tard ou écrivez aux niveaux 1 à 4.');
    } catch (error) {
      if (!mounted) return;
      if (error is SpeechCheckUnavailable && error.restsUntil != null) {
        ref.read(moscowUsageProvider).value = error.restsUntil;
        _error(restMessage(error.restsUntil!, DateTime.now()));
        return;
      }
      if (level == 5 && guest != null) {
        _error('Réponse indisponible. Réessayez ou choisissez le niveau 4.');
        return;
      }
      if (take != null && !live) preview = take;
      _error(live ? 'Connexion interrompue. Réessayez.' : 'Vérification indisponible. Comparez votre voix au modèle.');
    } finally {
      if (preview != take) take?.dispose();
      if (mounted) setState(() => busy = false);
    }
  }

  /// What the resident is told about this learner: the level they chose and the course lines they already say,
  /// those of this resident's own lesson first.
  LearnerBrief? get _brief => ref.read(appStateProvider).brief(focus: widget.person.lesson.isEmpty ? null : 'russian_${widget.person.lesson}');

  Future<void> _guestTurn(GuestPractice client, String words, bool spoken) async {
    if (history.isEmpty) history.add({'actor': 'npc', 'text': prompt.ru});
    final next = await client.chat(widget.person, words, history, brief: _brief);
    if (!mounted) return;
    widget.onTurn?.call(null, hint || translated);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _resetTools();
      history.addAll([
        {'actor': 'user', 'text': words},
        {'actor': 'npc', 'text': next.reply.ru},
      ]);
      if (history.length > 5) history.removeRange(0, history.length - 5);
      liveLine = CallLine.character(id: 'guest', text: next.reply.ru, transliteration: next.reply.latin, gloss: next.reply.fr);
      guestReply = next.reply;
      guestSuggestion = next.suggestion;
      if (spoken) heard = words;
    });
    _autoplay();
  }

  /// Start on the learner's first free response. The server reconstructs
  /// the question from a closed set of scene keys, never from client prose.
  Future<void> _live(RecordedTake? take) async {
    final course = ref.read(liveCallCourseProvider)!;
    if (session?.phase != CallPhase.active) {
      _endSession();
      final call = session = CallSession(
        api: ref.read(apiProvider)!,
        course: course,
        voice: course.voiceConversation && player != null,
        scope: {'kind': 'moscow', 'person': widget.person.name, 'cue': dialogue.tea && dialogue.stage == 'serve' ? 'tea' : dialogue.stage, 'tea': dialogue.tea},
        brief: _brief,
        // The game shows a reply whole (its Latin letters and its translation come with it), then says it.
        earlyLine: false,
      );
      await call.start();
      if (!mounted) {
        call.abandon();
        return;
      }
      if (call.phase != CallPhase.active) {
        if (call.restsUntil != null) ref.read(moscowUsageProvider).value = call.restsUntil;
        _error(
          call.failure == CallFailure.resting
              ? 'La limite de conversation a été atteinte. Essayez le niveau 4.'
              : 'Conversation indisponible. Réessayez ou passez au niveau 4.',
        );
        return;
      }
    }
    final call = session!;
    final reply = take == null ? await call.sendText(input.text.trim()) : await call.sendTake(take);
    if (!mounted) return;
    if (reply == null) {
      if (call.restsUntil case final reset?) {
        ref.read(moscowUsageProvider).value = reset;
        _error(restMessage(reset, DateTime.now()));
        return;
      }
      _error(call.notice == CallNotice.noSpeech ? 'Aucune parole détectée. Réessayez.' : 'Réponse indisponible. Réessayez.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _resetTools();
      liveLine = reply;
      if (take != null) heard = call.lines.where((l) => l.fromLearner).lastOrNull?.text;
    });
    _followVoice(reply);
    _autoplay();
  }

  /// A live line whose text came before its voice: the screen is drawn again when the voice is there, so the button
  /// that says the line again appears even when lines are not read out by themselves.
  void _followVoice(CallLine line) {
    if (!line.voicePending) return;
    unawaited(
      line.voice.then((_) {
        if (mounted && liveLine == line) setState(() {});
      }),
    );
  }

  Future<void> _help(bool translation) async {
    if (locked) return;
    final call = session;
    if (liveLine == null || call == null || translation && prompt.fr.isNotEmpty) {
      setState(() {
        if (translation) {
          translated = !translated;
        } else {
          hint = !hint;
        }
      });
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (translation) {
        final ok = await call.translateLast();
        if (!mounted) return;
        if (ok) {
          translated = true;
        } else {
          _error('Traduction indisponible.');
        }
      } else {
        final suggestion = await call.sendCommand('hint');
        if (!mounted) return;
        if (suggestion != null) {
          liveLine = suggestion;
          translated = true;
          _followVoice(suggestion);
          _autoplay();
        } else {
          _error('Indice indisponible.');
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _compare() async {
    _stop();
    try {
      await preview?.play();
    } catch (_) {
      _error('Lecture indisponible. Réessayez.');
    }
  }

  void _confirm() {
    _stop();
    setState(() {
      dialogue.choose(model);
      if (!dialogue.segmented || finished) widget.onTurn?.call(null, true);
      _resetTools();
    });
    if (!dialogue.segmented || finished) _autoplay();
  }

  Future<void> _askForVoice(_VoiceUse use) async {
    _stop();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        icon: const Icon(LucideIcons.mic),
        title: const Text('Parler à Moscou'),
        content: Text('${use.disclosure}\n\nVotre accord sera mémorisé sur cet appareil. Vous pouvez aussi répondre par écrit.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Écrire')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('J’accepte')),
        ],
      ),
    );
    if (!mounted || accepted == null) return;
    if (!accepted) {
      setState(() => typing = true);
      return;
    }
    // Require a fresh press after the dialog. Accepting never opens the
    // browser microphone or sends a recording by itself.
    final prefs = ref.read(learnerStoreProvider).prefs;
    try {
      if (!await prefs.setBool(use.key, true)) throw StateError('Voice consent');
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) _error('Impossible de mémoriser votre accord. Vous pouvez écrire votre réponse.');
    }
  }

  Widget _action(TakeRecorder Function()? create, _VoiceUse use) {
    // The exchange is over. Lead back to the walk: starting again was the
    // only button, and it read as the way on.
    if (finished) {
      return widget.onLeave == null
          ? PrimaryAction(LucideIcons.rotateCcw, 'Recommencer', press: _again)
          : PrimaryAction(LucideIcons.footprints, 'Continuer la balade', press: widget.onLeave);
    }
    if (busy) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator()),
      );
    }
    if (preview != null) return PrimaryAction(LucideIcons.check, 'Valider moi-même', press: _confirm);
    if (typing || create == null) {
      return TextField(
        key: const ValueKey('moscow-reply'),
        controller: input,
        autofocus: typing,
        maxLength: 400,
        style: const TextStyle(color: ink),
        textInputAction: TextInputAction.send,
        onSubmitted: (_) => _send(),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: Colors.white,
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide.none),
          hintText: level == 1 ? 'Un mot en russe ou en latin…' : 'Répondre en russe…',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(19)),
          suffixIcon: IconButton.filled(tooltip: 'Envoyer', onPressed: () => _send(), icon: const Icon(LucideIcons.arrowUp)),
        ),
      );
    }
    if (ref.read(learnerStoreProvider).prefs.getBool(use.key) != true) {
      return PrimaryAction(LucideIcons.mic, 'Activer le micro', press: () => _askForVoice(use));
    }
    return StreetMicrophone(
      key: ValueKey(use),
      create: create,
      local: use == _VoiceUse.local,
      error: _error,
      // No microphone, or no permission: the message asked to choose
      // « Écrire », which is not always on screen. Open the field instead.
      unavailable: () => setState(() => typing = true),
      recording: (value) {
        if (value) _stop();
        setState(() {
          recording = value;
          message = null;
        });
      },
      onRelease: _arm,
      submit: (take) => _send(take: take),
    );
  }

  Widget _model(Phrase line, {bool showFrench = true}) {
    final voice = ref.watch(lineVoiceNowProvider('ru-RU'));
    final written = cityLine(widget.prefs.script, line.ru, line.latin);
    final available =
        ((line.word != null ||
                line.clip != null ||
                line.audio != null ||
                (!dialogue.segmented && line != guestSuggestion && line.id == null && ref.watch(courseSpeechProvider) != null)) &&
            player != null) ||
        voice?.canSay(expressionId: line.id) == true;
    return Row(
      children: [
        if (available) ...[
          IconButton.filledTonal(
            onPressed: locked ? null : () => _say(line),
            tooltip: 'Écouter le modèle',
            style: IconButton.styleFrom(backgroundColor: const Color(0xffedeaff), foregroundColor: purple),
            icon: const Icon(LucideIcons.volume2, size: 21),
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                written.lead,
                style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700, height: 1.25),
              ),
              // The bubble above already carries both writings of a line the
              // learner only has to repeat.
              if (written.under case final under? when level != 1 || line.ru != prompt.ru || preview != null)
                Text(under, style: const TextStyle(fontSize: 14, color: Color(0xff615d74))),
              if (showFrench && line.fr.isNotEmpty)
                Text(
                  line.fr,
                  style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: Color(0xff504295)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _guide(bool online) {
    final exchange = dialogue.exchange;
    final answer = model.phrase;
    final compare = preview != null;
    final choices = level == 2 || level > 2 && (compare || hint);
    final full = level <= 2 || hint || compare;
    final title = compare
        ? 'Comparez votre voix au modèle'
        : switch (level) {
            1 =>
              dialogue.retry
                  ? 'Encore une fois · ${dialogue.stepLabel}'
                  : dialogue.shortTalk && answer.ru != prompt.ru
                  ? '${exchange.goal} · ${dialogue.stepLabel}'
                  : dialogue.shortTalk || dialogue.segmented
                  ? 'Répétez un mot · ${dialogue.stepLabel}'
                  : 'À vous de répéter',
            2 =>
              dialogue.segmented
                  ? 'Répétez · ${dialogue.stepLabel}'
                  : hint
                  ? exchange.goal
                  : 'Choisissez votre réponse',
            3 || 4 => exchange.goal,
            _ => online ? 'Une idée de réponse' : 'Dialogue local limité',
          };
    // The first and last words of the answer, in the letters the learner reads.
    final lead = cityLine(widget.prefs.script, answer.ru, answer.latin).lead;
    final words = lead.replaceAll(RegExp('[!?.,…]'), '').split(' ').where((s) => s.length > 2).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(color: Color(0xff5847be), fontWeight: FontWeight.w700, fontSize: 14),
          ),
          if (level == 3 && !full)
            Text(
              words.length < 2 ? lead : '${words.first}  ·  ${words.last}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: ink),
            ),
          if (hint && guestSuggestion != null) ...[
            const SizedBox(height: 5),
            guestSuggestion!.ru.isEmpty ? const Text('Posez une autre question en russe.') : _model(guestSuggestion!),
          ],
          if (full && liveLine == null) ...[
            const SizedBox(height: 5),
            if (!choices || compare) _model(answer),
            if (choices && exchange.replies.length > 1)
              for (final (i, r) in exchange.replies.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Material(
                    color: choice == i ? const Color(0xffeeeaff) : const Color(0xfff6f5f9),
                    borderRadius: BorderRadius.circular(13),
                    child: Semantics(
                      selected: choice == i,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: locked
                            ? null
                            : () {
                                setState(() {
                                  choice = i;
                                  input.clear();
                                });
                                unawaited(_say(r.phrase));
                              },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          child: Row(
                            children: [
                              Icon(choice == i ? LucideIcons.circleCheck : LucideIcons.circle, color: purple, size: 19),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cityLine(widget.prefs.script, r.phrase.ru, r.phrase.latin).lead,
                                      style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                    if (level == 2 || choice == i && (hint || translated)) Text(r.phrase.fr, style: const TextStyle(color: ink, fontSize: 14)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            if (choices && exchange.replies.length == 1 && !compare) _model(answer),
          ],
          if (compare)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(onPressed: _compare, label: const Text('Ma voix'), icon: const Icon(LucideIcons.play, size: 17)),
                TextButton(
                  onPressed: () {
                    _stop();
                    setState(() {
                      preview?.dispose();
                      preview = null;
                      message = null;
                    });
                  },
                  child: const Text('Réessayer'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  bool get _showTranslation => level != 1 || finished || prompt.ru != model.phrase.ru || model.phrase.fr.isEmpty;

  Widget _tools(bool mic, double width) {
    Widget tool(IconData icon, String text, VoidCallback press) => TextButton.icon(
      style: TextButton.styleFrom(
        elevation: 2,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xff42349a),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        minimumSize: const Size(0, 42),
        padding: EdgeInsets.symmetric(horizontal: width < 340 ? 8 : 13),
      ),
      onPressed: locked ? null : press,
      icon: Icon(icon, size: 17),
      label: Text(text),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      children: [
        if (_showTranslation) tool(LucideIcons.languages, translated ? 'Masquer' : 'Traduire', () => _help(true)),
        if (finished && widget.onLeave != null) tool(LucideIcons.rotateCcw, 'Recommencer', _again),
        if (!finished && level > 1) tool(LucideIcons.lightbulb, hint ? 'Fermer' : 'Indice', () => _help(false)),
        if (!finished && mic && preview == null)
          tool(typing ? LucideIcons.mic : LucideIcons.keyboard, typing ? 'Parler' : 'Écrire', () {
            if (typing) FocusManager.instance.primaryFocus?.unfocus();
            setState(() => typing = !typing);
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Hosted Moscow uses the same dedicated service even if the rest of
    // LangQuest is connected to a tester account.
    final guest = ref.watch(moscowGuestProvider);
    final checker = guest == null ? ref.watch(speechCheckerProvider) : null;
    final server = guest == null && widget.person.lesson.isNotEmpty ? ref.watch(liveCallCourseProvider) : null;
    final online = widget.practice == null && level == 5 && (server != null || guest != null);
    final create = ref.watch(takeRecorderFactoryProvider);
    final mic = online && server != null && !server.voiceConversation ? null : create;
    final local = !online && checker == null && guest == null;
    final keeps = guest == null && (online ? ref.watch(accountProvider).lastReport?.keepsRecordings ?? false : checker?.keepsRecordings ?? false);
    final keyboard = widget.keyboard;
    final pad = MediaQuery.paddingOf(context);
    final guide = !finished && (level <= 2 || !busy && !recording && (hint || preview != null || (!online && !keyboard)));
    final voiceUse = guest != null
        ? _VoiceUse.cloudflare
        : local
        ? _VoiceUse.local
        : keeps
        ? _VoiceUse.retained
        : _VoiceUse.online;
    // Resolve the course voice even when the learner does not need a guide.
    ref.watch(lineVoiceNowProvider('ru-RU'));
    // A live reply that came as text only has nothing to play again (one whose voice is on its way will have).
    final silent = liveLine != null && liveLine!.audioUrl == null && !liveLine!.voicePending && prompt.audio == null;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final wide = w > h * 1.12;
        final bottom = math.max(pad.bottom, keyboard ? 7.0 : 16.0);
        final width = math.min(430.0, wide ? math.max(310.0, w * .46) : w - 28);
        // With the keyboard up the street is hidden anyway: give the room to
        // the word being typed. It was squeezed to a strip above the field.
        final maxHeight = math.max(80.0, h * (keyboard ? .66 : wide ? .49 : .41) - bottom);
        final icons = h > 325 && !keyboard && (_showTranslation || mic != null && preview == null) && (level == 1 || !locked);
        // Without that row, keep the way to the keyboard or the microphone:
        // on a short screen a refused microphone left no way to answer.
        final swap = !icons && !keyboard && !finished && !busy && !recording && mic != null && preview == null;
        final caption =
            message ??
            (recording || busy
                ? null
                : finished && level == 1
                ? 'Bravo ! Vous avez terminé cet échange.'
                : heard == null
                ? null
                : 'Entendu  « ${cityLabel(widget.prefs.script, heard!)} »');
        return Stack(
          fit: StackFit.expand,
          children: [
            if (h > 228)
              SpeechBubble(
                world: widget.world,
                person: widget.person,
                line: prompt,
                translated: translated,
                script: widget.prefs.script,
                speaking: talking,
                pending: waitingForVoice,
                slow: slowVoice,
                progress: progress,
                voiced: !silent,
                replay: locked ? null : () => _say(prompt, npc: true),
                slower: locked ? null : () => _say(prompt, npc: true, slow: true),
              ),
            Positioned(
              left: wide ? math.max(pad.left, 15) : (w - width) / 2,
              bottom: bottom,
              width: width,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: math.max(122, maxHeight)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (guide || caption != null)
                      Flexible(
                        child: Material(
                          color: const Color(0xfffefdfc),
                          elevation: 5,
                          borderRadius: BorderRadius.circular(21),
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            key: ValueKey((level, dialogue.stage, hint, caption)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (caption != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
                                    child: Text(
                                      caption,
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: message == null ? ink : const Color(0xff9c2336)),
                                    ),
                                  ),
                                if (guide) _guide(online),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (icons) ...[const SizedBox(height: 6), _tools(mic != null, width)],
                    const SizedBox(height: 7),
                    if (swap)
                      Row(
                        children: [
                          Expanded(child: _action(mic, voiceUse)),
                          const SizedBox(width: 7),
                          IconButton.filled(
                            tooltip: typing ? 'Parler' : 'Écrire',
                            style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: ink, minimumSize: const Size.square(48)),
                            icon: Icon(typing ? LucideIcons.mic : LucideIcons.keyboard, size: 21),
                            onPressed: () => setState(() => typing = !typing),
                          ),
                        ],
                      )
                    else
                      _action(mic, voiceUse),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
