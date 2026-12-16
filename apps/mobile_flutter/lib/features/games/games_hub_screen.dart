import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_choice.dart';
import '../learn/learn_logic.dart';
import '../learn/learn_widgets.dart';
import 'abc_screen.dart';
import 'abc_words.dart';
import 'game_logic.dart';
import 'game_pool.dart';
import 'game_widgets.dart';
import 'moscow/neighborhood.dart';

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

/// The Play tab: the games, another way to meet the phrases already taught. Each card says what the game asks and
/// the learner's record in it. Before anything is taught, the tab says what the games are played with and leads to
/// the first lesson (every mission also has a round of its own, its Play stop).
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

    String? bestOf(GameKind kind) {
      final best = switch (kind) {
        GameKind.memory => stats.recordOf(course.id, kind, variant: '${pool.length < memoryPairs ? pool.length : memoryPairs}').best,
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

    return Stack(
      children: [
        SafeArea(
          bottom: false,
          child: games.isEmpty && !abc && !lab && !moscow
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
                      if (moscow) ...[
                        SizedBox(height: compact ? 5 : 10),
                        Material(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(22),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                              side: BorderSide(color: colors.border),
                            ),
                            contentPadding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: compact ? 0 : 6),
                            leading: IconBadge(icon: LucideIcons.mapPinned, color: appState.accent.primaryText, size: compact ? 36 : 48),
                            title: Text(
                              'Balade à Moscou',
                              style: displayStyle(size: compact ? 17 : 19, color: colors.textPrimary),
                            ),
                            subtitle: compact ? null : const Text('Explorez la ville en 3D et parlez russe avec les passants.'),
                            trailing: const Icon(LucideIcons.play, size: 20),
                            onTap: () => context.push('/play/moscow'),
                          ),
                        ),
                      ],
                      if (lab) ...[const SizedBox(height: 10), const LabEntry(fromPlay: true)],
                      if (abc) ...[const SizedBox(height: 10), AbcThemes(course)],
                      if ((abc || lab || moscow) && !(moscow && compact && games.isEmpty)) ...[
                        SizedBox(height: compact ? 8 : 14),
                        Semantics(
                          header: true,
                          child: Text(l10n.abcMore, style: displayStyle(size: 21, color: colors.textPrimary)),
                        ),
                      ],
                      const SizedBox(height: 6),
                      if (games.isEmpty && !compact)
                        Text(l10n.abcUnlock, style: TextStyle(color: colors.textSecondary, height: 1.4))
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
                            pitch: switch (kind) {
                              GameKind.memory => l10n.gameMemoryPitch,
                              GameKind.quick => l10n.gameQuickPitch,
                              GameKind.ear => l10n.gameEarPitch,
                              GameKind.dash => l10n.gameDashPitch,
                            },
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
