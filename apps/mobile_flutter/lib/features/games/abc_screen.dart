import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/clip_player.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/audio/course_speech.dart';
import '../../core/audio/word_clips.dart';
import '../../core/audio/sound_effects.dart';
import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/motion.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/services/speech_service.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_catalog.dart';
import '../adventure/story_widgets.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'abc_art.dart';
import 'abc_round.dart';
import 'abc_words.dart';
import 'game_pool.dart';

/// The name of an ABC set, as its picture is titled.
String abcTopicName(AppLocalizations l, AbcTopic t) => _title(l, t);

String _title(AppLocalizations l, AbcTopic t) => switch (t) {
  AbcTopic.numbers => l.abcNumbers,
  AbcTopic.colors => l.abcColors,
  AbcTopic.days => l.abcDays,
  AbcTopic.directions => l.abcArrows,
};

/// The ABC card continues the first unfinished set. Each picture below it
/// remains a direct shortcut, including after all sets have been completed.
class PracticeCards extends ConsumerWidget {
  const PracticeCards(this.course, {required this.showAbc, required this.accent, super.key});
  final Course course;
  final bool showAbc;
  final LabAccent? accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final stats = ref.watch(gameStatsProvider.notifier);
    ref.watch(gameStatsProvider);
    final small = MediaQuery.sizeOf(context).height < 750;
    final cards = <Widget>[];
    final progress = {
      if (showAbc)
        for (final topic in AbcTopic.values) topic: stats.abcLearned(course.id, topic),
    };
    if (showAbc) {
      final next = AbcTopic.values.where((topic) => progress[topic]! < topic.count).firstOrNull ?? AbcTopic.numbers;
      final total = AbcTopic.values.fold(0, (n, topic) => n + topic.count);
      final learned = progress.values.reduce((a, b) => a + b);
      cards.add(
        _PracticeCard(
          label: l.abcTitle,
          description: '${l.abcLearned(learned, total)}. ${_title(l, next)}',
          count: learned,
          total: total,
          tint: const Color(0xff9650d8),
          art: const AbcArt(null),
          route: '/play/abc/${next.name}',
        ),
      );
    }
    if (accent case final lab?) {
      final tried = ref.watch(appStateProvider.select((s) => s.learner.activeEnrollment?.labPractice));
      final sounds = lab.rounds(course.track.id).expand((round) => round);
      final count = sounds.where((sound) => tried?.contains(lab.keyFor(sound)) ?? false).length;
      cards.add(
        _PracticeCard(
          label: l.labTitle,
          description: '${l.labPitch}. $count / ${sounds.length}',
          count: count,
          total: sounds.length,
          tint: const Color(0xff1188ce),
          art: const AccentArt(),
          route: '/play/accents',
        ),
      );
    }
    final rows = <Widget>[];
    void addRow(Widget first, [Widget? second]) {
      if (rows.isNotEmpty) rows.add(SizedBox(height: small ? 6 : 10));
      rows.add(
        second == null
            ? first
            : IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: first),
                    const SizedBox(width: 12),
                    Expanded(child: second),
                  ],
                ),
              ),
      );
    }

    if (cards.isEmpty) return const SizedBox.shrink();
    addRow(cards.first, cards.length == 2 ? cards.last : null);
    if (showAbc) {
      Widget topicCard(AbcTopic topic) {
        final count = progress[topic]!;
        return _PracticeCard(
          label: _title(l, topic),
          description: l.abcLearned(count, topic.count),
          count: count,
          total: topic.count,
          tint: topic.tint,
          art: AbcArt(topic),
          route: '/play/abc/${topic.name}',
        );
      }

      addRow(topicCard(AbcTopic.numbers), topicCard(AbcTopic.days));
      addRow(topicCard(AbcTopic.colors), topicCard(AbcTopic.directions));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({
    required this.label,
    required this.description,
    required this.count,
    required this.total,
    required this.tint,
    required this.art,
    required this.route,
  });
  final String label, description, route;
  final int count, total;
  final Color tint;
  final Widget art;

  @override
  Widget build(BuildContext context) {
    final dark = nightOf(context);
    final small = MediaQuery.sizeOf(context).height < 750;
    final radius = BorderRadius.circular(21);
    void open() => context.push(route);
    return Semantics(
      button: true,
      excludeSemantics: true,
      onTap: open,
      label: '$label. $description',
      child: Material(
        color: Color.alphaBlend(tint.withValues(alpha: dark ? .17 : .09), dark ? paperOf(context) : Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: tint.withValues(alpha: .16)),
        ),
        child: InkWell(
          onTap: open,
          borderRadius: radius,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 10 : 12, vertical: small ? 6 : 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(
                  height: small ? 34 : 52,
                  child: art,
                ).withMotion(context, (a) => a.scale(begin: const Offset(.90, .90), end: const Offset(1, 1), curve: Curves.easeOutBack, duration: 340.ms)),
                Padding(
                  padding: EdgeInsets.only(top: small ? 3 : 6, bottom: small ? 3 : 7),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: displayStyle(size: small ? 15 : 17, color: inkOf(context)),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: count / total,
                        color: tint,
                        backgroundColor: tint.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(8),
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(width: 9),
                    if (count == total)
                      Icon(LucideIcons.circleCheck, size: 17, color: dark ? Colors.white : tint)
                    else
                      Text(
                        '$count / $total',
                        style: TextStyle(color: mutedOf(context), fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Available as soon as the course is open, even with no learned phrases.
class AbcScreen extends ConsumerWidget {
  const AbcScreen(this.slug, {super.key});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final course = ref.watch(appStateProvider).activeCourse;
    final topic = AbcTopic.values.where((t) => t.name == slug).firstOrNull;
    if (course == null || topic == null || !hasAbcs(course.track.id)) return const MissionUnavailable();
    return _AbcGame(key: ValueKey((course.id, topic)), course: course, topic: topic);
  }
}

class _AbcGame extends ConsumerStatefulWidget {
  const _AbcGame({super.key, required this.course, required this.topic});
  final Course course;
  final AbcTopic topic;

  @override
  ConsumerState<_AbcGame> createState() => _AbcGameState();
}

class _AbcGameState extends ConsumerState<_AbcGame> {
  AbcTopic get topic => widget.topic;
  Course get course => widget.course;
  late final List<Expression> _words;
  late final SpeechService _speech;
  late final ClipPlayer? _player;
  final _playing = ValueNotifier<int?>(null);
  void _stopAudio() {
    _player?.stop();
    _playing.value = null;
  }

  late int _group;
  AbcRound? _round;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _words = topic.words(course.track.id);
    _speech = ref.read(speechServiceProvider);
    _player = ref.read(clipPlayerFactoryProvider)?.call();
    _speech.addStopListener(_stopAudio);
    final stats = ref.read(gameStatsProvider.notifier);
    _group = List.generate(topic.groups.length, (i) => i).where((g) => stats.abcRecord(course.id, topic, g).plays == 0).firstOrNull ?? 0;
  }

  @override
  void dispose() {
    _speech.removeStopListener(_stopAudio);
    _speech.stop();
    _player?.dispose();
    _playing.dispose();
    super.dispose();
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/play');
    }
  }

  void _review(int group) {
    _speech.stop();
    setState(() {
      _group = group;
      _round = null;
    });
  }

  void _start() {
    _speech.stop();
    setState(() => _round = AbcRound(topic, _group, DateTime.now().microsecondsSinceEpoch + _attempt++));
  }

  void _choose(int index) {
    _speech.stop();
    final round = _round!;
    if (round.correct || round.done) return;
    setState(() => round.choose(index));
    ref.read(soundEffectsProvider).play(round.correct ? Sfx.correct : Sfx.wrong);
  }

  void _advance() {
    _speech.stop();
    final round = _round!;
    if (!round.correct) return;
    setState(round.advance);
    if (round.done) {
      ref.read(gameStatsProvider.notifier).finishAbc(course.id, topic, _group, round.score);
      ref.read(soundEffectsProvider).play(Sfx.complete);
    }
  }

  String _meaning(int index) => _words[index].meaningIn(course.source)!.meaning;
  Widget _word(int index, {double font = 20, TextAlign align = TextAlign.center}) =>
      TargetText(expression: _words[index], track: course.track, fontSize: font, textAlign: align);

  Widget _listen(int index) {
    if (_player == null) return const SizedBox.shrink();
    prepareWord(_player, course.source, course.track.id, _words[index].text);
    return ValueListenableBuilder<int?>(
      valueListenable: _playing,
      builder: (context, playing, _) => IconButton(
        tooltip: playing == index ? context.l10n.recordStop : context.l10n.abcSpeak,
        icon: Icon(playing == index ? LucideIcons.square : LucideIcons.volume2, size: 20, color: accentOf(context)),
        onPressed: () async {
          _speech.stop();
          if (playing == index) return;
          _playing.value = index;
          final token = _speech.generation;
          await sayWord(
            speech: _speech,
            player: _player,
            track: course.track.id,
            text: _words[index].text,
            source: course.source,
            library: ref.read(courseSpeechProvider),
          );
          if (mounted && token == _speech.generation) _playing.value = null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final round = _round;
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final small = height < 730 || topic.indices(_group).length > 3 && height < 800;
    final ink = inkOf(context);
    final muted = mutedOf(context);
    final gap = SizedBox(height: small ? 8 : 14);
    final setLabel = l.abcRound(_group + 1, topic.groups.length);
    final items = topic.indices(_group);
    final done = round?.done == true;
    final last = _group + 1 == topic.groups.length;

    Widget words() => Column(
      children: [
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: StoryCard(
              padding: small ? 6 : 11,
              child: Row(
                children: [
                  AbcPicture(topic, i, size: small ? 48 : 60),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _word(i, font: small ? 18 : 21, align: TextAlign.start),
                        Text(_meaning(i), style: TextStyle(color: muted, fontSize: 14)),
                      ],
                    ),
                  ),
                  _listen(i),
                ],
              ),
            ),
          ),
      ],
    );

    Future<void> peek() async {
      _speech.stop();
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: paperOf(context),
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(l.abcReplay, style: displayStyle(size: 20, color: ink)),
                    ),
                    IconButton(onPressed: () => Navigator.pop(sheet), tooltip: l.close, icon: const Icon(LucideIcons.x)),
                  ],
                ),
                gap,
                words(),
              ],
            ),
          ),
        ),
      );
      if (mounted) _speech.stop();
    }

    Widget preview() => Column(
      children: [
        if (done && (!small && items.length <= 3 || items.length == 2))
          SizedBox(
            height: small ? 74 : 117,
            child: MeloWidget(state: MeloState.celebrate, courseTrackId: course.track.id, size: small ? 74 : 117),
          )
        else if (!small && items.length <= 3)
          SizedBox(height: 76, child: AbcArt(topic)),
        Row(
          children: [
            IconButton(onPressed: _group == 0 ? null : () => _review(_group - 1), tooltip: l.abcPrevious, icon: const Icon(LucideIcons.chevronLeft)),
            Expanded(
              child: Text(
                setLabel,
                textAlign: TextAlign.center,
                style: TextStyle(color: accentOf(context), fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(onPressed: last ? null : () => _review(_group + 1), tooltip: l.abcNext, icon: const Icon(LucideIcons.chevronRight)),
          ],
        ),
        Text(
          done ? l.abcComplete : l.abcLearn,
          style: displayStyle(size: small ? 22 : 26, color: ink),
          textAlign: TextAlign.center,
        ),
        gap,
        words(),
      ],
    );

    void nextSet() => last ? _leave() : _review(_group + 1);
    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(onPressed: _leave, tooltip: l.close, icon: const Icon(LucideIcons.x, size: 21)),
                  Expanded(
                    child: Text(
                      _title(l, topic),
                      style: displayStyle(size: 19, color: ink),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              if (round != null && !done) ...[
                LinearProgressIndicator(
                  value: (round.index + (round.correct ? 1 : 0)) / round.length,
                  color: topic.tint,
                  backgroundColor: topic.tint.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 6,
                ),
                gap,
              ],
              Expanded(
                child: FitPage(
                  key: ValueKey((_group, round?.index, _attempt)),
                  minimumScale: .82,
                  child: (round == null || done ? preview() : _question(round, small)).withMotion(
                    context,
                    (a) => a.fadeIn(duration: 170.ms).slideY(begin: .03, end: 0, duration: 205.ms),
                  ),
                ),
              ),
              gap,
              if (round == null)
                LearnPrimaryButton(label: l.abcPlay, icon: LucideIcons.play, color: storyPurple, onPressed: _start)
              else if (done) ...[
                LearnPrimaryButton(
                  label: last ? l.abcBack : l.abcNext,
                  icon: last ? LucideIcons.layoutGrid : LucideIcons.arrowRight,
                  color: storyPurple,
                  onPressed: nextSet,
                ),
                TextButton.icon(onPressed: _start, icon: const Icon(LucideIcons.rotateCcw, size: 16), label: Text(l.gamePlayAgain)),
              ] else if (round.correct)
                LearnPrimaryButton(label: l.next, icon: LucideIcons.arrowRight, onPressed: _advance, color: const Color(0xff078669))
              else
                TextButton.icon(onPressed: peek, icon: const Icon(LucideIcons.bookOpen, size: 18), label: Text(l.abcReplay)),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(AbcRound round, bool small) {
    final l = context.l10n;
    final prompt = round.current;
    final ink = inkOf(context);
    final muted = mutedOf(context);
    final target = prompt.word;
    final success = round.correct;
    final feedback = success
        ? l.firstCorrect
        : round.picked != null
        ? l.abcAgain
        : prompt.retry
        ? l.abcReview
        : prompt.picture
        ? l.abcPrompt
        : l.abcMeaning;
    final good = nightOf(context) ? const Color(0xff60dfc6) : const Color(0xff087a61);
    final error = nightOf(context) ? const Color(0xffffa99b) : const Color(0xffae452f);

    // Keep the two alphabets together as one accessible answer. The native
    // script's own locale would otherwise make it a separate focus target.
    final script = ref.read(appStateProvider).learner.scriptFor(course.track.id);
    Widget option(int i) {
      final text = writtenAs(script, _words[i].text, _words[i].romanization);
      final label = prompt.picture ? [text.lead, ?text.under].join(', ') : _meaning(i);
      final picked = round.picked == i;
      final color = picked ? (success ? good : error) : accentOf(context);
      return Padding(
        padding: const EdgeInsets.only(top: 9),
        child: Material(
          color: picked ? Color.alphaBlend(color.withValues(alpha: .10), paperOf(context)) : Theme.of(context).colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(width: picked ? 2 : 1, color: picked ? color : muted.withValues(alpha: .24)),
          ),
          child: Semantics(
            button: true,
            enabled: !success,
            selected: picked,
            excludeSemantics: true,
            label: label,
            onTap: success ? null : () => _choose(i),
            child: InkWell(
              key: ValueKey('abc-choice-$i'),
              borderRadius: BorderRadius.circular(18),
              onTap: success ? null : () => _choose(i),
              child: Container(
                constraints: BoxConstraints(minHeight: small ? 56 : 70),
                padding: EdgeInsets.symmetric(horizontal: 13, vertical: small ? 5 : 9),
                child: Row(
                  children: [
                    if (!prompt.picture) ...[AbcPicture(topic, i, size: small ? 41 : 48), const SizedBox(width: 12)],
                    Expanded(
                      child: prompt.picture
                          ? _word(i, font: small ? 18 : 20, align: TextAlign.start)
                          : Text(
                              _meaning(i),
                              style: displayStyle(size: small ? 18 : 20, color: ink),
                            ),
                    ),
                    const SizedBox(width: 8),
                    if (picked)
                      Icon(
                        success ? LucideIcons.circleCheck : LucideIcons.rotateCcw,
                        color: color,
                        size: 24,
                      ).withMotion(context, (a) => a.scale(duration: 210.ms, curve: Curves.easeOutBack))
                    else
                      Icon(LucideIcons.circle, color: muted.withValues(alpha: .35), size: 22),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            feedback,
            textAlign: TextAlign.center,
            style: displayStyle(
              size: small ? 18 : 22,
              color: success
                  ? good
                  : round.picked != null
                  ? error
                  : ink,
            ),
          ),
        ),
        SizedBox(height: small ? 10 : 20),
        StoryCard(
          padding: small ? 10 : 20,
          child: SizedBox(
            width: double.infinity,
            child: Column(
              children: [
                if (prompt.picture) ...[
                  AbcPicture(topic, target, size: small ? 60 : 98),
                  Text(
                    _meaning(target),
                    style: displayStyle(size: small ? 19 : 23, color: ink),
                    textAlign: TextAlign.center,
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: _word(target, font: small ? 24 : 29)),
                      _listen(target),
                    ],
                  ),
              ],
            ),
          ),
        ),
        SizedBox(height: small ? 3 : 14),
        for (final i in round.choices) option(i),
      ],
    );
  }
}
