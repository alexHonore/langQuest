import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/layout/fit_page.dart';
import '../../core/content/content_bundle.dart' show Course;
import '../../core/services/app_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_choice.dart';
import '../adventure/story_widgets.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import 'abc_art.dart';
import 'abc_screen.dart';
import 'abc_words.dart';
import 'game_logic.dart';
import 'game_pool.dart';
import 'game_widgets.dart';
import 'moscow/neighborhood.dart';
import 'moscow/game_card.dart';

/// The phrases of the pool that can be said here (their bundled clip, or a voice for the course).
final audiblePoolProvider = Provider.autoDispose<List<GamePhrase>>((ref) => ref.watch(audibleRoundPoolProvider(null)));

/// The games that can be played now, in the order they are offered. A game that lacks what it needs (a voice for
/// By ear, sentences long enough for Sentence dash) is not listed (visible means usable).
final playableGamesProvider = Provider.autoDispose<List<GameKind>>((ref) {
  final pool = ref.watch(gamePoolProvider);
  if (pool.length < minGamePhrases) return const [];
  return [
    GameKind.memory,
    GameKind.quick,
    if (ref.watch(audiblePoolProvider).length >= minEarPhrases) GameKind.ear,
    if (pool.where((p) => canDash(p.item)).length >= minDashSentences) GameKind.dash,
  ];
});

/// The learner's record in [kind], in words; null before a first round.
String? _bestOf(AppLocalizations l10n, GameStats stats, Course course, int phrases, GameKind kind) {
  final best = switch (kind) {
    GameKind.memory => stats.recordOf(course.id, kind, variant: '${phrases < memoryPairs ? phrases : memoryPairs}').best,
    _ => stats.recordOf(course.id, kind).best,
  };
  if (best == null) return null;
  return switch (kind) {
    GameKind.memory => l10n.gameBestMoves(best),
    GameKind.quick => l10n.gameBestRight(best),
    GameKind.ear => l10n.gameBestRight(best),
    GameKind.dash => l10n.gameBestTime(gameClock(best)),
  };
}

String _pitchOf(AppLocalizations l10n, GameKind kind) => switch (kind) {
  GameKind.memory => l10n.gameMemoryPitch,
  GameKind.quick => l10n.gameQuickPitch,
  GameKind.ear => l10n.gameEarPitch,
  GameKind.dash => l10n.gameDashPitch,
};

/// The Play tab: the games, another way to meet the phrases already taught. Each card says what the game asks and
/// the learner's record in it. Before anything is taught, the tab says what the games are played with and leads to
/// the first lesson (every mission also has a round of its own, its Play stop).
///
/// Adventure learners get the simplified layout ([_StoryGames]): everything to play as a picture and a name.
class GamesHubScreen extends ConsumerWidget {
  const GamesHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    final moscow = canVisitMoscow(course);
    final abc = appState.learner.adventure && hasAbcs(course.track.id);
    final lab = appState.lab != null;
    final compact = MediaQuery.sizeOf(context).height < 750;
    final pool = ref.watch(gamePoolProvider);
    final games = ref.watch(playableGamesProvider);
    final stats = ref.watch(gameStatsProvider.notifier);
    ref.watch(gameStatsProvider);

    String? bestOf(GameKind kind) => _bestOf(l10n, stats, course, pool.length, kind);
    final nothing = games.isEmpty && !abc && !lab && !moscow;
    if (appState.learner.adventure && !nothing) return _StoryGames(course: course, moscow: moscow, abc: abc);

    return Stack(
      children: [
        SafeArea(
          bottom: false,
          child: nothing
              ? const _NothingToPlay()
              : FitPage(
                  alignment: Alignment.topCenter,
                  minimumScale: .85,
                  padding: EdgeInsets.fromLTRB(16, compact ? 4 : 10, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(l10n.gamesTitle, style: displayStyle(size: 28, color: colors.textPrimary)),
                      ),
                      if (moscow) ...[SizedBox(height: compact ? 6 : 12), const MoscowGameCard()],
                      if (abc || lab) ...[SizedBox(height: compact ? 6 : 10), PracticeCards(course, showAbc: abc, accent: appState.lab)],
                      if ((abc || lab || moscow) && !(moscow && compact && games.isEmpty)) ...[
                        SizedBox(height: compact ? 8 : 14),
                        Semantics(
                          header: true,
                          child: Text(l10n.abcMore, style: displayStyle(size: 21, color: colors.textPrimary)),
                        ),
                      ],
                      const SizedBox(height: 6),
                      if (games.isEmpty && !compact)
                        Text(appState.learner.adventure ? l10n.gamesAfterEpisodes : l10n.abcUnlock, style: TextStyle(color: colors.textSecondary, height: 1.4))
                      else if (games.isNotEmpty && !abc)
                        Text(l10n.gamesBody(pool.length), style: TextStyle(fontSize: 14.5, height: 1.4, color: colors.textSecondary)),
                      SizedBox(height: compact ? 6 : 12),
                      if (abc && games.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final kind in games)
                              ActionChip(
                                avatar: Icon(gameLook(kind).icon, size: 17, color: gameLook(kind).color(appState)),
                                label: Text(gameName(l10n, kind)),
                                tooltip: bestOf(kind),
                                onPressed: () => context.push('/play/${kind.id}'),
                              ),
                          ],
                        )
                      else
                        for (final kind in games)
                          _GameCard(
                            kind: kind,
                            pitch: _pitchOf(l10n, kind),
                            best: bestOf(kind),
                            onTap: () => context.push('/play/${kind.id}'),
                          ),
                      if (games.isEmpty)
                        TextButton.icon(
                          onPressed: () => context.go('/missions'),
                          icon: const Icon(LucideIcons.map, size: 18),
                          label: Text(l10n.journeyExplore),
                        ),
                      const SizedBox(height: 4),
                      if (games.isNotEmpty && !abc)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(LucideIcons.flag, size: 14, color: colors.textMuted),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(l10n.gamesInMissions, style: TextStyle(fontSize: 13, height: 1.4, color: colors.textMuted)),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// The Play tab for an Adventure learner, in the simplified layout: the open-world game on top, the word sets and
/// the Accent Lab as a picture and a name, two by two, then the games played with the learner's own phrases as a
/// row of lanterns. A game that cannot be played yet is not drawn; while the phrase games wait for their first
/// phrases, Melo says how many are missing. Like every tab it is one phone-sized page ([FitPage]).
class _StoryGames extends ConsumerWidget {
  const _StoryGames({required this.course, required this.moscow, required this.abc});

  final Course course;
  final bool moscow, abc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final l10n = context.l10n;
    final pool = ref.watch(gamePoolProvider);
    final games = ref.watch(playableGamesProvider);
    final stats = ref.watch(gameStatsProvider.notifier);
    ref.watch(gameStatsProvider);

    final tiles = <Widget>[];
    final learned = {
      if (abc)
        for (final topic in AbcTopic.values) topic: stats.abcLearned(course.id, topic),
    };
    if (abc) {
      // The ABC tile carries on with the first set that is not finished.
      final next = AbcTopic.values.where((topic) => learned[topic]! < topic.count).firstOrNull ?? AbcTopic.numbers;
      final total = AbcTopic.values.fold(0, (n, topic) => n + topic.count);
      final done = learned.values.reduce((a, b) => a + b);
      tiles.add(
        _PlayTile(
          name: l10n.abcTitle,
          says: '${l10n.abcTitle}. ${l10n.abcLearned(done, total)}. ${abcTopicName(l10n, next)}',
          art: const AbcArt(null),
          route: '/play/abc/${next.name}',
          done: done,
          total: total,
        ),
      );
    }
    if (app.lab case final lab?) {
      final tried = app.learner.activeEnrollment?.labPractice;
      final sounds = lab.rounds(course.track.id).expand((round) => round);
      final done = sounds.where((sound) => tried?.contains(lab.keyFor(sound)) ?? false).length;
      tiles.add(
        _PlayTile(
          name: l10n.labTitle,
          says: '${l10n.labTitle}. ${l10n.labPitch}. $done / ${sounds.length}',
          art: const AccentArt(),
          route: '/play/accents',
          done: done,
          total: sounds.length,
        ),
      );
    }
    for (final topic in learned.keys) {
      tiles.add(
        _PlayTile(
          name: abcTopicName(l10n, topic),
          says: '${abcTopicName(l10n, topic)}. ${l10n.abcLearned(learned[topic]!, topic.count)}',
          art: AbcArt(topic),
          route: '/play/abc/${topic.name}',
          done: learned[topic]!,
          total: topic.count,
        ),
      );
    }
    final lanterns = [
      for (final kind in games)
        Expanded(
          child: _Lantern(
            name: gameName(l10n, kind),
            says: ['${gameName(l10n, kind)}.', _pitchOf(l10n, kind), ?_bestOf(l10n, stats, course, pool.length, kind)].join(' '),
            icon: gameLook(kind).icon,
            color: gameLook(kind).color(app),
            route: '/play/${kind.id}',
          ),
        ),
    ];
    // The phrase games open with the first phrases practised: until then, how many are still to come.
    final missing = minGamePhrases - pool.length;
    final hint = missing > 0 ? l10n.gamesUnlockSoon(missing, 2) : null;

    final compact = MediaQuery.sizeOf(context).height < 750;
    final colors = app.colors;
    return SafeArea(
      bottom: false,
      child: FitPage(
        alignment: Alignment.topCenter,
        // Enough for the smallest phones (320 by 568) to hold everything once every game is open.
        minimumScale: .83,
        padding: EdgeInsets.fromLTRB(16, compact ? 4 : 8, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The tab's name sits where it does on every tab.
            SizedBox(
              height: compact ? 40 : 48,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4),
                  child: Semantics(
                    header: true,
                    child: Text(l10n.tabPlay, style: displayStyle(size: 28, color: inkOf(context), letterSpacing: -.6)),
                  ),
                ),
              ),
            ),
            if (moscow) ...[const SizedBox(height: 6), const MoscowGameCard()],
            SizedBox(height: !moscow ? 6 : compact ? 10 : 14),
            for (var i = 0; i < tiles.length; i += 2) ...[
              if (i > 0) SizedBox(height: compact ? 6 : 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[i]),
                    const SizedBox(width: 12),
                    Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
                  ],
                ),
              ),
            ],
            if (lanterns.isNotEmpty) ...[
              SizedBox(height: tiles.isEmpty ? 0 : compact ? 8 : 12),
              // The games played with the learner's own phrases, side by side.
              Container(
                key: const ValueKey('play-lanterns'),
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 8 : 12),
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: lanterns),
              ),
            ],
            if (hint != null) ...[
              SizedBox(height: compact ? 8 : 12),
              if (app.learner.mascot)
                MeloBubble(
                  bubbleKey: const ValueKey('play-hint'),
                  title: hint,
                  state: MeloState.curious,
                  trackId: app.activeTrackId,
                  size: compact ? 50 : 60,
                  lift: 6,
                  titleLines: 3,
                  quiet: true,
                )
              else
                // Without Melo the hint stands on its own.
                Padding(
                  key: const ValueKey('play-hint'),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      Icon(LucideIcons.sparkles, size: 16, color: mutedOf(context)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(hint, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.3, color: colors.textSecondary)),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One thing to play: a picture and a name. How far along it is shows as a thin line under the name, and as a
/// green tick once all of it is done; the count itself is read out, not written.
class _PlayTile extends StatelessWidget {
  const _PlayTile({required this.name, required this.says, required this.art, required this.route, this.done = 0, this.total = 0});

  final String name, says, route;
  final Widget art;
  final int done, total;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    // Short phones get shorter tiles, so the page stays one screen.
    final compact = MediaQuery.sizeOf(context).height < 750;
    void open() => context.push(route);
    return Semantics(
      button: true,
      label: says,
      onTap: open,
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 100 : 128),
            child: Stack(
              children: [
                Center(
                  child: Padding(
                    padding: compact ? const EdgeInsets.fromLTRB(8, 8, 8, 13) : const EdgeInsets.fromLTRB(10, 16, 10, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(height: compact ? 44 : 58, child: art),
                        SizedBox(height: compact ? 6 : 10),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: displayStyle(size: compact ? 14.5 : 15.5, color: inkOf(context), bold: false),
                        ),
                      ],
                    ),
                  ),
                ),
                if (total > 0 && done >= total)
                  PositionedDirectional(
                    top: 10,
                    end: 10,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(color: storyGreen, shape: BoxShape.circle),
                      child: const Icon(LucideIcons.check, size: 12, color: Color(0xff0b3523)),
                    ),
                  )
                else if (done > 0)
                  Positioned(
                    left: 28,
                    right: 28,
                    bottom: compact ? 6 : 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: done / total, minHeight: 4, color: storyGreen, backgroundColor: colors.surfaceMuted),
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

/// A game played with the learner's own phrases: its lantern and its name. What it asks and the learner's record
/// are read out, not written.
class _Lantern extends StatelessWidget {
  const _Lantern({required this.name, required this.says, required this.icon, required this.color, required this.route});

  final String name, says, route;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 750;
    void open() => context.push(route);
    return Semantics(
      button: true,
      label: says,
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBadge(icon: icon, color: color, size: compact ? 48 : 54),
              SizedBox(height: compact ? 4 : 7),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.2, color: inkOf(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameCard extends ConsumerWidget {
  const _GameCard({required this.kind, required this.pitch, required this.best, required this.onTap});

  final GameKind kind;
  final String pitch;
  final String? best;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final look = gameLook(kind);
    final tint = look.color(appState);
    final name = gameName(l10n, kind);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        button: true,
        label: '$name. $pitch${best == null ? '' : '. $best'}',
        excludeSemantics: true,
        child: Material(
          color: colors.surface,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  // The game's lantern.
                  IconBadge(icon: look.icon, color: tint, size: 56),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: displayStyle(size: 18.5, color: colors.textPrimary)),
                        const SizedBox(height: 3),
                        Text(pitch, style: TextStyle(fontSize: 13.5, height: 1.35, color: colors.textSecondary)),
                        if (best != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(LucideIcons.trophy, size: 13, color: colors.amberText),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  best!,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.amberText),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(LucideIcons.play, size: 20, color: colors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Play tab before anything was taught (or after a reset): what the games are played with, and the way to the
/// first phrases.
class _NothingToPlay extends ConsumerWidget {
  const _NothingToPlay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    // The mission to learn from: the first whose Learn stop is still to do.
    final course = appState.activeCourse;
    final mission = course?.missions.where((m) => !appState.stopsDone(m.key).contains(PathStop.learn)).firstOrNull ?? course?.missions.firstOrNull;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The four games' lanterns, waiting to be lit.
            ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final kind in GameKind.values)
                    Container(
                      width: 46,
                      height: 46,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: gameLook(kind).color(appState).withValues(alpha: 0.14)),
                      child: Icon(gameLook(kind).icon, size: 21, color: gameLook(kind).color(appState)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                l10n.gamesEmptyTitle,
                textAlign: TextAlign.center,
                style: displayStyle(size: 24, color: colors.textPrimary),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.gamesNeedPhrases,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15.5, height: 1.45, color: colors.textSecondary),
            ),
            if (mission != null) ...[
              const SizedBox(height: 22),
              LearnPrimaryButton(label: l10n.gamesLearnFirst, icon: LucideIcons.bookOpen, onPressed: () => context.push('/path/${mission.key}')),
            ],
          ],
        ),
      ),
    );
  }
}
