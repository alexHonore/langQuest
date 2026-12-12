import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart';
import '../../core/learning/journey.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../learn/learn_widgets.dart';
import '../account/display_settings.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import '../scenes/animated_scene.dart';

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
    final a = app.accent;
    final l = context.l10n;
    final titles = levelNames(l);
    final details = [l.journeyLevel0, l.journeyLevel1, l.journeyLevel2, l.journeyLevel3];
    final goals = [l.journeyEveryday, l.journeyPeople, l.journeyTravel];
    final small = MediaQuery.sizeOf(context).height < 720;
    final first = _path.itinerary(course).where((m) => !app.progress.isMissionCompleted(m.key)).firstOrNull ?? _path.itinerary(course).firstOrNull;
    void save({bool start = false, bool tryFirst = false}) {
      ref.read(appStateProvider.notifier).setJourney(_path);
      if (!start || first == null) {
        context.go('/');
      } else {
        context.go(tryFirst ? '/mission/${first.key}' : '/learn/${first.key}/scene');
      }
    }

    Widget choice(IconData icon, String title, String? body, bool selected, VoidCallback tap) => Semantics(
      button: true,
      selected: selected,
      child: Padding(
        padding: EdgeInsets.only(bottom: small ? 6 : 10),
        child: Material(
          color: selected ? a.primarySoft : c.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(width: selected ? 2 : 1, color: selected ? a.primary : c.border),
            borderRadius: BorderRadius.circular(18),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: tap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: small ? 9 : 14),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: selected ? a.primaryText : c.textSecondary),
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
                  Icon(selected ? LucideIcons.circleCheck : LucideIcons.circle, size: 19, color: selected ? a.primary : c.border),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: c.background,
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
                  child: Text(
                    course.track.name(app.uiLanguage),
                    textAlign: TextAlign.center,
                    style: displayStyle(size: 17, color: c.textPrimary),
                  ),
                ),
                TextButton(onPressed: () => save(), child: Text(l.arrivalSkip)),
              ],
            ),
            Expanded(
              child: ListView(
                key: ValueKey(_goal),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  if (!_goal)
                    Center(
                      child: MeloWidget(state: MeloState.curious, courseTrackId: course.track.id, size: small ? 68 : 112),
                    )
                  else if (first != null && MediaQuery.sizeOf(context).height >= 650)
                    AnimatedSceneWidget(sceneId: sceneIdForMission(first), height: small ? 86 : 132, showTimeToggle: false, showTitle: false),
                  const SizedBox(height: 12),
                  Text(
                    _goal ? l.journeyGoal : l.journeyLevel,
                    textAlign: TextAlign.center,
                    style: displayStyle(size: 26, color: c.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _goal ? '${l.journeyFirst} · ${first?.titleIn(course.source) ?? ''}' : l.journeyHint,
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
                        [LucideIcons.coffee, LucideIcons.users, LucideIcons.map][i],
                        goals[i],
                        null,
                        _path.goal == goal,
                        () => setState(() => _path = _path.preferences(_path.level, goal, _path.minutes)),
                      ),
                    const SizedBox(height: 8),
                    Text(l.journeyTime, style: displayStyle(size: 17, color: c.textPrimary)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 9,
                      children: [
                        for (final minutes in [5, 10, 15])
                          ChoiceChip(
                            label: Text('$minutes min'),
                            selected: _path.minutes == minutes,
                            onSelected: (_) => setState(() => _path = _path.preferences(_path.level, _path.goal, minutes)),
                          ),
                      ],
                    ),
                    TextButton.icon(
                      icon: const Icon(LucideIcons.userRound, size: 17),
                      label: Text(l.speakerFormTitle),
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        showDragHandle: true,
                        builder: (context) => const SafeArea(
                          child: Padding(padding: EdgeInsets.all(18), child: SpeakerFormPicker()),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_goal) TextButton.icon(onPressed: () => save(start: true, tryFirst: true), icon: const Icon(LucideIcons.mic, size: 17), label: Text(l.journeyTrial)),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: LearnPrimaryButton(
                label: _goal ? l.journeyStart : l.next,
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
