import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart';
import '../../core/layout/fit_page.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../account/display_settings.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'beginner_lesson.dart';
import 'story_widgets.dart';

List<String> levelNames(AppLocalizations l) => [l.journeyBeginner, l.journeyBasics, l.journeyChat, l.journeyExpert];

/// Two short questions per enrollment, also accessible from Home.
class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key});
  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> {
  late Journey _path;
  bool _goal = false;

  @override
  void initState() {
    super.initState();
    _path = ref.read(appStateProvider).learner.journey ?? const Journey(level: StartingLevel.beginner, goal: Goal.everyday);
  }

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appStateProvider);
    final course = app.activeCourse;
    if (course == null) return const SizedBox.shrink();
    final c = app.colors;

    final l = context.l10n;
    final titles = levelNames(l);
    final details = [l.journeyLevel0, l.journeyLevel1, l.journeyLevel2, l.journeyLevel3];
    final starts = [for (final goal in Goal.values) _path.preferences(_path.level, goal, _path.minutes).itinerary(course).firstOrNull];
    final goals = [l.journeyEveryday, l.journeyPeople, l.journeyTravel];
    final height = MediaQuery.sizeOf(context).height - MediaQuery.paddingOf(context).vertical;
    final small = height < 720;
    final first = starts[_path.goal.index];
    final basics = _path.needsBasics && BeginnerLesson.foundations(course) != null;
    final city = sceneCity(l, course.track.id, first?.blueprintKey ?? '');
    void save({bool start = false}) {
      ref.read(appStateProvider.notifier).setJourney(_path);
      if (!start || first == null) {
        context.go('/');
      } else {
        context.go(
          basics
              ? '/episode/${first.key}?basics=1'
              : first.learnerExpressions.isEmpty
              ? '/learn/${first.key}/scene'
              : '/episode/${first.key}',
        );
      }
    }

    Widget choice(IconData icon, String title, String? body, bool selected, VoidCallback tap) => Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: EdgeInsets.only(bottom: small ? 6 : 10),
        child: Material(
          color: selected ? lilacOf(context) : c.surface,
          shadowColor: const Color(0x19272047),
          elevation: 2,
          shape: RoundedRectangleBorder(
            side: BorderSide(width: selected ? 2 : 1, color: selected ? storyPurple : c.border),
            borderRadius: BorderRadius.circular(18),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: tap,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: height < 610
                    ? 7
                    : small
                    ? 9
                    : 14,
              ),
              child: Row(
                children: [
                  StoryBadge(icon, primary: selected),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: displayStyle(size: 17, color: c.textPrimary)),
                        if (body != null) ...[const SizedBox(height: 3), Text(body, style: TextStyle(fontSize: 13, color: c.textSecondary))],
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? LucideIcons.circleCheck
                        : _goal
                        ? LucideIcons.chevronRight
                        : LucideIcons.circle,
                    size: 19,
                    color: selected || _goal ? storyPurple : c.border,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: paperOf(context),
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: l.back,
                  onPressed: () {
                    if (_goal) {
                      setState(() => _goal = false);
                    } else if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/catalog');
                    }
                  },
                  icon: const Icon(LucideIcons.chevronLeft),
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(LucideIcons.globe, size: 17),
                      const SizedBox(width: 9),
                      Flexible(
                        child: Text(
                          course.track.name(app.uiLanguage),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: inkOf(context), fontSize: 15, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(onPressed: () => save(), child: Text(l.arrivalSkip)),
              ],
            ),
            Expanded(
              child: FitPage(
                alignment: Alignment.topCenter,
                key: ValueKey(_goal),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_goal || height >= 635)
                      Center(
                        child: Container(
                          margin: EdgeInsets.symmetric(vertical: small ? 2 : 10),
                          decoration: BoxDecoration(color: lilacOf(context), shape: BoxShape.circle),
                          child: MeloWidget(state: _goal ? MeloState.welcome : MeloState.curious, courseTrackId: course.track.id, size: small ? 72 : 114),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      _goal ? (basics ? l.firstGoal : l.storyPick) : l.journeyLevel,
                      textAlign: TextAlign.center,
                      style: displayStyle(size: small ? 24 : 29, color: inkOf(context)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _goal ? (basics ? l.firstPlan : l.storyChoose) : l.journeyHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, height: 1.35, color: c.textSecondary),
                    ),
                    SizedBox(height: small ? 12 : 22),
                    if (!_goal)
                      for (final (i, level) in StartingLevel.values.indexed)
                        choice(
                          [LucideIcons.sprout, LucideIcons.bookOpen, LucideIcons.messagesSquare, LucideIcons.mic][i],
                          titles[i],
                          details[i],
                          _path.level == level,
                          () => setState(() => _path = _path.preferences(level, _path.goal, _path.minutes)),
                        )
                    else ...[
                      for (final (i, goal) in Goal.values.indexed)
                        choice(
                          starts[i] == null ? [LucideIcons.coffee, LucideIcons.users, LucideIcons.map][i] : storyIcon(starts[i]!),
                          starts[i] == null ? goals[i] : storyTitle(l, starts[i]!, course.source),
                          null,
                          _path.goal == goal,
                          () => setState(() => _path = _path.preferences(_path.level, goal, _path.minutes)),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(LucideIcons.sprout, size: 20, color: inkOf(context)),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              titles[_path.level.index],
                              style: TextStyle(color: inkOf(context), fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => setState(() => _goal = false),
                            icon: const Icon(LucideIcons.chevronDown, size: 16),
                            label: Text(l.journeyChange),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (_goal)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_path.isBeginner ? l.firstChoose : l.storyShort, style: TextStyle(fontSize: 13, color: mutedOf(context))),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: LearnPrimaryButton(
                color: storyPurple,
                label: _goal
                    ? (basics
                          ? (_path.started(Journey.basicsKey) ? l.firstResume : l.firstBasics)
                          : city == null
                          ? l.journeyStart
                          : l.storyGoTo(city))
                    : l.next,
                icon: LucideIcons.arrowRight,
                onPressed: () => _goal ? save(start: true) : setState(() => _goal = true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class JourneyCard extends ConsumerWidget {
  const JourneyCard({super.key, required this.course});
  final Course course;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final path = app.learner.journey!;
    final c = app.colors;
    final l = context.l10n;
    final weak = course.missions.where((m) => m.expressions.any((e) => path.support.contains(e.id))).firstOrNull;
    void milestones() {
      final labels = [l.journeySteps0, l.journeySteps1, l.journeySteps2, l.journeySteps3, l.journeySteps4];
      final free = path.visits.where((v) => v.contains('/free/')).length;
      final self = path.visits.where((v) => v.startsWith('self/')).length;
      final repeats = path.visits.where((v) => v.endsWith('/repeat')).length;
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86, maxWidth: 560),
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Text(l.journeyStages, style: displayStyle(size: 22, color: c.textPrimary)),
              const SizedBox(height: 8),
              Text('${l.journeyPerformance} · $free     ${l.journeyAsked} · $repeats', style: TextStyle(color: c.textSecondary)),
              if (self > 0) Text('${l.journeySelf} · $self', style: TextStyle(color: c.textSecondary)),
              const SizedBox(height: 10),
              Text(l.journeyTime, style: displayStyle(size: 16, color: c.textPrimary)),
              Wrap(
                spacing: 8,
                children: [
                  for (final minutes in [5, 10, 15])
                    ChoiceChip(
                      label: Text('$minutes min'),
                      selected: path.minutes == minutes,
                      onSelected: (_) {
                        ref.read(appStateProvider.notifier).setJourney(path.preferences(path.level, path.goal, minutes));
                        Navigator.pop(sheet);
                      },
                    ),
                ],
              ),
              const SpeakerFormPicker(),
              for (final (i, key) in Journey.milestones.indexed)
                for (final m in course.missions.where((m) => m.blueprintKey == key))
                  ListTile(
                    leading: CircleAvatar(backgroundColor: app.accent.primarySoft, foregroundColor: app.accent.primaryText, child: Text('${i + 1}')),
                    title: Text(labels[i]),
                    subtitle: Text(m.titleIn(course.source) ?? ''),
                    trailing: Icon(app.progress.isMissionCompleted(m.key) ? LucideIcons.circleCheck : LucideIcons.chevronRight),
                    onTap: () {
                      Navigator.pop(sheet);
                      context.push('/path/${m.key}');
                    },
                  ),
            ],
          ),
        ),
      );
    }

    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.compass, color: app.accent.primaryText),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${levelNames(l)[path.level.index]} · ${path.minutes} min', style: displayStyle(size: 17, color: c.textPrimary)),
              ),
              IconButton(tooltip: l.journeyEdit, onPressed: () => context.push('/journey'), icon: const Icon(LucideIcons.slidersHorizontal, size: 20)),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text('${l.journeyIndependent} · ${path.independent.length}', style: TextStyle(color: c.textSecondary, fontSize: 14)),
              ),
              TextButton(onPressed: milestones, child: Text(l.journeyStages)),
            ],
          ),
          if (weak != null)
            TextButton.icon(
              onPressed: () => context.push('/rehearse/${weak.key}'),
              icon: const Icon(LucideIcons.rotateCcw, size: 17),
              label: Text('${l.journeyFocus} · ${weak.titleIn(course.source) ?? ''}'),
            ),
        ],
      ),
    );
  }
}
