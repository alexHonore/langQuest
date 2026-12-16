import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/services/app_state.dart';
import '../features/accent_lab/accent_lab_screen.dart';
import '../features/adventure/word_lesson.dart';
import '../features/adventure/lesson_practice.dart';
import '../features/audio/audio_screens.dart';
import '../features/call/call_record_screen.dart';
import '../features/call/call_screen.dart';
import '../features/admin/admin_models_screen.dart';
import '../features/call/speak_screen.dart';
import '../features/account/account_screen.dart';
import '../features/catalog/catalog_screen.dart';
import '../features/catalog/course_detail_screen.dart';
import '../features/games/game_screens.dart';
import '../features/games/moscow/moscow_screen.dart';
import '../features/games/moscow/neighborhood.dart';
import '../features/games/games_hub_screen.dart';
import '../features/games/abc_screen.dart';
import '../features/home/home_screen.dart';
import '../features/learn/cards_screen.dart';
import '../features/learn/mission_path_screen.dart';
import '../features/learn/practice_screen.dart';
import '../features/learn/practise_saying_screen.dart';
import '../features/learn/pronunciation_report_screen.dart';
import '../features/learn/scene_lesson_screen.dart';
import '../features/missions/mission_player_screen.dart';
import '../features/missions/missions_screen.dart';
import '../features/onboarding/arrival_screen.dart';
import '../features/onboarding/warmup_screen.dart';
import '../features/adventure/journey_screen.dart';
import '../features/adventure/episode_screen.dart';
import '../features/adventure/encounter_screen.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/progress/progress_screen.dart';
import '../features/review/review_screen.dart';
import '../l10n/l10n.dart';

/// Routes a learner without any course may visit (the first-run flow and the catalog it links to).
bool isOnboardingLocation(String location) =>
    location == '/welcome' || location.startsWith('/welcome/') || location == '/catalog' || location.startsWith('/course/');

/// Where to send [location]: first-run screens until the first enrollment, never back to them afterwards.
String? redirectFor(String location, {required bool hasEnrollment}) {
  if (!hasEnrollment && !isOnboardingLocation(location)) return '/welcome';
  if (hasEnrollment && (location == '/welcome' || location.startsWith('/welcome/'))) return '/';
  return null;
}

/// Re-runs the redirect when the learner gains or loses their last course (and only then).
class _EnrollmentListenable extends ChangeNotifier {
  _EnrollmentListenable(Ref ref) {
    ref.listen<bool>(appStateProvider.select((s) => s.hasEnrollment), (_, _) => notifyListeners());
  }
}

/// The app's top navigator: dialogs that belong to no screen (an email link opening the app) are shown with it.
final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final appRouterProvider = Provider<GoRouter>((ref) {
  final rootKey = rootNavigatorKey;
  final shellKey = GlobalKey<NavigatorState>(debugLabel: 'shell');
  final refresh = _EnrollmentListenable(ref);
  ref.onDispose(refresh.dispose);

  GoRoute page(String path, Widget Function(GoRouterState state) build) =>
      GoRoute(path: path, parentNavigatorKey: rootKey, builder: (context, state) => build(state));

  GoRoute lesson(String path, Widget Function(GoRouterState state) build, {bool full = false}) => page(path, (s) {
    final screen = build(s);
    if (!ref.read(appStateProvider).learner.adventure) return screen;
    final id = s.pathParameters['id']!;
    final scene = full
        ? PracticeScene.script
        : path == '/choice/:id'
        ? PracticeScene.choice
        : PracticeScene.short;
    return WordLesson(key: ValueKey((id, path)), missionKey: id, full: full, scene: scene, child: screen);
  });

  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) => redirectFor(state.matchedLocation, hasEnrollment: ref.read(appStateProvider).hasEnrollment),
    routes: [
      ShellRoute(
        navigatorKey: shellKey,
        builder: (context, state, child) => AppScaffold(child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) => const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/missions',
            pageBuilder: (context, state) => const NoTransitionPage(child: MissionsScreen()),
          ),
          GoRoute(
            path: '/progress',
            pageBuilder: (context, state) => const NoTransitionPage(child: ProgressScreen()),
          ),
          GoRoute(
            path: '/audio',
            pageBuilder: (context, state) => const NoTransitionPage(child: AudioLibraryScreen()),
          ),
          GoRoute(
            path: '/play',
            pageBuilder: (context, state) => const NoTransitionPage(child: GamesHubScreen()),
          ),
          GoRoute(
            path: '/talk',
            pageBuilder: (context, state) => const NoTransitionPage(child: SpeakScreen()),
          ),
        ],
      ),
      page('/welcome', (_) => const WelcomeScreen()),
      page('/welcome/courses', (_) => const CatalogScreen(onboarding: true)),
      page('/catalog', (_) => const CatalogScreen()),
      page('/course/:trackId', (s) => CourseDetailScreen(trackId: s.pathParameters['trackId']!, initialSource: s.uri.queryParameters['from'])),
      // Learn path (approved L1 + L3 inside N2): a mission node, then its learn, practise, play and mission stops.
      page('/path/:id', (s) => MissionPathScreen(missionKey: s.pathParameters['id']!)),
      page('/admin/models', (s) => const AdminModelsScreen()),
      lesson('/learn/:id/scene', (s) => SceneLessonScreen(missionKey: s.pathParameters['id']!)),
      lesson('/learn/:id/cards', (s) => CardsScreen(missionKey: s.pathParameters['id']!)),
      lesson('/learn/:id/practice', (s) => PracticeScreen(missionKey: s.pathParameters['id']!)),
      // A mission's Play stop: a round of a mini-game with the mission's own phrases.
      lesson('/learn/:id/play', (s) => MissionPlayScreen(missionKey: s.pathParameters['id']!)),
      lesson('/mission/:id', (s) => MissionPlayerScreen(missionKey: s.pathParameters['id']!), full: true),
      lesson('/speak/:id', (s) => PractiseSayingScreen(missionKey: s.pathParameters['id']!, focus: focusOf(s.uri))),
      // A mission's pronunciation report (one AI listen at the end of the mission), or its focused redo's.
      page('/report/:id', (s) => PronunciationReportScreen(missionKey: s.pathParameters['id']!, redo: s.uri.queryParameters['redo'] == '1')),
      page('/call/:id', (s) => CallScreen(missionKey: s.pathParameters['id']!)),
      page('/talk/:character', (s) => CallScreen(characterId: s.pathParameters['character']!)),
      page('/calls/:id', (s) => CallRecordScreen(recordId: s.pathParameters['id']!)),
      // The chapter's mixes (every conversation back to back, a recall of what was learned) before a mission's lesson.
      page('/audio/mix/:kind', (s) => AudioLessonScreen.mix(kind: s.pathParameters['kind']!)),
      lesson('/audio/:id', (s) => AudioLessonScreen(missionKey: s.pathParameters['id']!)),
      // Optional lab and its day-one challenge. Neither goes through the lesson wrapper.
      page('/accent-lab', (_) => const AccentLabScreen()),
      page('/play/accents', (_) => const AccentLabScreen()),
      // Mini-games (the Play tab opens them): the phrases already taught, another way.
      GoRoute(
        path: '/play/moscow',
        parentNavigatorKey: rootKey,
        redirect: (_, _) => canVisitMoscow(ref.read(appStateProvider).activeCourse) ? null : '/play',
        builder: (_, _) => const MoscowScreen(),
      ),
      page('/play/memory', (_) => const MemoryGameScreen()),
      page('/play/quick', (_) => const QuickGameScreen()),
      page('/play/ear', (_) => const EarGameScreen()),
      page('/play/dash', (_) => const DashGameScreen()),
      if (ref.read(appStateProvider).learner.adventure) ...[
        page('/play/abc/:topic', (s) => AbcScreen(s.pathParameters['topic']!)),
        page('/journey', (_) => const JourneyScreen()),
        page(
          '/episode/:id',
          (s) => EpisodeScreen(
            key: ValueKey(s.uri),
            missionKey: s.pathParameters['id']!,
            byEar: s.uri.queryParameters['ear'] == '1',
            full: s.uri.queryParameters['full'] == '1',
            basics: s.uri.queryParameters['basics'] == '1',
            continued: s.uri.queryParameters['continued'] == '1',
            muted: s.uri.queryParameters['muted'] == '1',
          ),
        ),
        lesson('/choice/:id', (s) => EncounterScreen(missionKey: s.pathParameters['id']!)),
        lesson('/rehearse/:id', (s) => MissionPlayerScreen(missionKey: s.pathParameters['id']!, rehearsal: true), full: true),
      ],
      page('/warmup', (_) => const WarmupScreen()),
      page('/arrival', (s) => ArrivalScreen(next: s.uri.queryParameters['next'] ?? '/', askName: s.uri.queryParameters['name'] == '1')),
      page('/review', (_) => const ReviewScreen()),
      page('/account', (_) => const AccountScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// The router notifies synchronously even as the initial course gate
/// mounts. Only change the frame on transitions into/out of a wide game.
final wideGameProvider = Provider<ValueNotifier<bool>>((ref) {
  final delegate = ref.watch(appRouterProvider).routerDelegate;
  bool expanded() => delegate.currentConfiguration.lastOrNull?.matchedLocation == '/play/moscow';
  final value = ValueNotifier(expanded());
  void update() {
    if (value.value == expanded()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.mounted) value.value = expanded();
    });
  }

  delegate.addListener(update);
  ref.onDispose(() {
    delegate.removeListener(update);
    value.dispose();
  });
  return value;
});

/// The tab shell (five tabs at most): Learn (Home and the pathway it opens), Speak when live calls back the course
/// (signed in, the server's snapshot; signed out, it says how to unlock them), Listen when the course's lessons can be
/// heard here, Play and Progress. A tab never opens onto a placeholder (CONVENTIONS §8): before anything is taught,
/// Play leads to the first lesson.
class AppScaffold extends ConsumerWidget {
  final Widget child;

  const AppScaffold({super.key, required this.child});

  int _selectedIndex(BuildContext context, List<String> tabs) {
    final location = GoRouterState.of(context).matchedLocation;
    for (var i = tabs.length - 1; i > 0; i--) {
      if (location.startsWith(tabs[i])) return i;
    }
    // Home and the pathway (/missions) are both Learn.
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final accent = appState.accent;
    final colors = appState.colors;
    final l10n = context.l10n;
    final audio = ref.watch(audioLessonsAvailableProvider);
    // Signed out on a course with calls, the tab says how to unlock them (a free account) rather than hiding them.
    final speak = ref.watch(liveCallCourseProvider) != null || ref.watch(callsNeedAccountProvider);
    final tabs = ['/', if (speak) '/talk', if (audio) '/audio', '/play', '/progress'];
    final selected = _selectedIndex(context, tabs);
    final items = [
      (LucideIcons.house, l10n.tabLearn),
      if (speak) (LucideIcons.mic, l10n.tabSpeak),
      if (audio) (LucideIcons.headphones, l10n.tabListen),
      (LucideIcons.gamepad2, l10n.tabPlay),
      (LucideIcons.chartNoAxesColumn, l10n.tabProgress),
    ];

    // A real bottom bar, not one floating over the page: content never hides behind it, at any text size.
    return Scaffold(
      backgroundColor: colors.background,
      body: child,
      bottomNavigationBar: appState.learner.adventure && appState.learner.journey == null && GoRouterState.of(context).matchedLocation == '/'
          ? null
          : DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.border)),
                boxShadow: [BoxShadow(color: colors.shadow, blurRadius: 16, offset: const Offset(0, -2))],
              ),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  height: 70,
                  child: Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _TabItem(
                            icon: items[i].$1,
                            label: items[i].$2,
                            selected: i == selected,
                            ink: i == selected ? accent.primaryText : colors.textMuted,
                            pill: accent.primarySoft,
                            onTap: () => context.go(tabs[i]),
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

class _TabItem extends StatelessWidget {
  const _TabItem({required this.icon, required this.label, required this.selected, required this.ink, required this.pill, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final Color ink;
  final Color pill;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: 56,
            height: 32,
            decoration: BoxDecoration(color: selected ? pill : Colors.transparent, borderRadius: BorderRadius.circular(16)),
            child: Icon(icon, size: 22, color: ink),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: ink),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
