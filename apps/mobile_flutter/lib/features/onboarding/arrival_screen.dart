import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/content/learner_name.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/services/learner_state.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import '../account/display_settings.dart';
import '../learn/learn_widgets.dart';
import '../mascot/melo_model.dart';
import '../mascot/melo_widget.dart';
import 'script_choice.dart';

/// The route that opens a course just started: [ArrivalScreen] when it has something to ask ([firstRun]: the learner's
/// first name; a course whose script is not Latin, without a choice yet: how it is written), else [next] directly.
String arrivalRoute({required AppState state, required bool firstRun, required String next}) {
  final track = state.activeCourse?.track;
  final askScript = track != null && hasScriptChoice(track) && !state.learner.choseScriptFor(track.id);
  if (state.learner.adventure) next = state.learner.journey == null ? '/journey' : '/';
  if (!firstRun && !askScript) return next;
  return Uri(path: '/arrival', queryParameters: {'next': next, if (firstRun) 'name': '1'}).toString();
}

/// The first line of [trackId]'s first mission in which the learner says their name and leaves it blank ("Me llamo
/// …"), from the course as written ([ContentBundle]: before any name is put in it).
Expression? nameLineOf(ContentBundle content, String trackId) {
  for (final chapter in content.chapters.where((c) => c.courseTrackId == trackId).take(1)) {
    for (final mission in chapter.missions) {
      for (final e in mission.expressions) {
        if (leavesNameBlank(e)) return e;
      }
    }
  }
  return null;
}

/// The first greeting the learner says in [trackId]'s first mission: Melo greets them with it.
Expression? greetingOf(ContentBundle content, String trackId) {
  final chapters = content.chapters.where((c) => c.courseTrackId == trackId);
  if (chapters.isEmpty || chapters.first.missions.isEmpty) return null;
  return chapters.first.missions.first.expressions.where((e) => e.intentKey == 'greet_hello').firstOrNull;
}

/// When a course starts: Melo greets the learner in the course's language, asks their first name on the first run
/// ([askName]), and, for a course whose script is not Latin and without a choice yet, how its lines are written. Each
/// answer can be changed later in Settings; Skip leaves them unanswered. Then [next] (the warm-up on the first run,
/// else Home).
class ArrivalScreen extends ConsumerStatefulWidget {
  const ArrivalScreen({super.key, required this.next, required this.askName});

  final String next;
  final bool askName;

  @override
  ConsumerState<ArrivalScreen> createState() => _ArrivalScreenState();
}

class _ArrivalScreenState extends ConsumerState<ArrivalScreen> {
  late final TextEditingController _name;

  /// Asked when the screen opens, so choosing hides nothing while it is shown.
  late final bool _askScript;

  /// Only the routes the app opens a course with.
  String get _next => ref.read(appStateProvider).learner.adventure
      ? widget.next == '/journey'
            ? '/journey'
            : '/'
      : widget.next == '/warmup'
      ? '/warmup'
      : '/';

  @override
  void initState() {
    super.initState();
    final state = ref.read(appStateProvider);
    _name = TextEditingController(text: state.learner.firstName ?? '');
    final track = state.activeCourse?.track;
    _askScript = track != null && hasScriptChoice(track) && !state.learner.choseScriptFor(track.id);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _continue() {
    final notifier = ref.read(appStateProvider.notifier);
    final state = ref.read(appStateProvider);
    if (widget.askName) notifier.setFirstName(_name.text);
    final track = state.activeCourse?.track;
    // The choice on screen is the answer, even the one it opened with.
    if (_askScript && track != null) notifier.setScriptDisplay(track.id, state.learner.scriptFor(track.id));
    context.go(_next);
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = LangQuestColors.of(context);
    final l10n = context.l10n;
    final course = appState.activeCourse;
    if (course == null) return const SizedBox.shrink();
    final track = course.track;
    final compact = MediaQuery.sizeOf(context).height < 880 && widget.askName && _askScript;
    // The course as written, before the learner's name is put in it.
    final written = ref.watch(contentBundleProvider);
    final greeting = greetingOf(appState.content, track.id);
    final nameLine = widget.askName ? nameLineOf(written, track.id) : null;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(LucideIcons.chevronLeft, color: colors.textSecondary),
                    tooltip: l10n.back,
                    onPressed: () => context.canPop() ? context.pop() : context.go(_next),
                  ),
                  const Spacer(),
                  TextButton(onPressed: () => context.go(_next), child: Text(l10n.arrivalSkip)),
                ],
              ),
            ),
            Expanded(
              child: FitPage(
                alignment: Alignment.topCenter,
                minimumScale: 1,
                padding: EdgeInsets.fromLTRB(compact ? 14 : 20, 4, compact ? 14 : 20, compact ? 6 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        MeloWidget(state: MeloState.welcome, courseTrackId: track.id, size: compact ? 72 : 96),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MeloSays(greeting: greeting, track: track, text: widget.askName ? l10n.arrivalHello : l10n.arrivalOneQuestion),
                        ),
                      ],
                    ),
                    if (widget.askName) ...[
                      SizedBox(height: compact ? 8 : 16),
                      SurfaceCard(
                        padding: EdgeInsets.all(compact ? 10 : 16),
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _name,
                          builder: (context, value, _) {
                            final name = cleanFirstName(value.text);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.firstNameQuestion,
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colors.textPrimary),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _name,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [AutofillHints.givenName],
                                  textInputAction: TextInputAction.done,
                                  inputFormatters: [LengthLimitingTextInputFormatter(maxFirstNameLength)],
                                  decoration: InputDecoration(labelText: l10n.firstNameHint, border: const OutlineInputBorder()),
                                  onSubmitted: (_) => _continue(),
                                ),
                                if (name != null && nameLine != null) ...[
                                  const SizedBox(height: 14),
                                  Text(l10n.firstNameIntro, style: TextStyle(fontSize: 13.5, color: colors.textSecondary)),
                                  const SizedBox(height: 6),
                                  _NameLine(line: withNameIn(nameLine, name), track: track, source: course.source),
                                ],
                                const SizedBox(height: 10),
                                Text(l10n.firstNameNote, style: TextStyle(fontSize: 13, height: 1.4, color: colors.textMuted)),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                    // Adventure learners are asked here, with their name, which form they speak about themselves in
                    // (their first screen no longer asks).
                    if (widget.askName && appState.learner.adventure) ...[
                      SizedBox(height: compact ? 8 : 16),
                      SurfaceCard(
                        padding: EdgeInsets.all(compact ? 10 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.speakerFormTitle,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colors.textPrimary),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const SpeakerFormSegments(),
                            const SizedBox(height: 8),
                            Text(l10n.speakerFormHelp, style: TextStyle(fontSize: 13, height: 1.4, color: colors.textMuted)),
                          ],
                        ),
                      ),
                    ],
                    if (_askScript) ...[
                      SizedBox(height: compact ? 8 : 16),
                      SurfaceCard(
                        padding: EdgeInsets.all(compact ? 10 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.scriptChoiceTitle,
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: colors.textPrimary),
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (appState.learner.adventure)
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  showDragHandle: true,
                                  useSafeArea: true,
                                  builder: (context) => SafeArea(
                                    child: SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                      child: ScriptChoice(track: track, sample: scriptSampleOf(appState.content, track.id)),
                                    ),
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: appState.accent.primarySoft,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: appState.accent.primary, width: 2),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(LucideIcons.circleCheck, color: appState.accent.primaryText, size: 18),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              scriptChoiceLabel(l10n, appState.scriptDisplay, track.primaryScript),
                                              style: TextStyle(fontSize: 13, color: colors.textSecondary),
                                            ),
                                            if (scriptSampleOf(appState.content, track.id) case final sample?)
                                              TargetText(expression: sample, track: track, fontSize: 18),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        l10n.journeyChange,
                                        style: TextStyle(color: appState.accent.primaryText, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              ScriptChoice(track: track, sample: scriptSampleOf(appState.content, track.id)),
                            Text(l10n.scriptChoiceNote, style: TextStyle(fontSize: 13, height: 1.4, color: colors.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: LearnPrimaryButton(label: l10n.arrivalContinue, icon: LucideIcons.chevronRight, onPressed: _continue),
            ),
          ],
        ),
      ),
    );
  }
}

/// Melo's bubble: the course's greeting (written as the learner chose), then [text].
class _MeloSays extends StatelessWidget {
  const _MeloSays({required this.greeting, required this.track, required this.text});

  final Expression? greeting;
  final CourseTrackInfo track;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final greeting = this.greeting;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (greeting != null) ...[TargetText(expression: greeting, track: track, fontSize: 18), const SizedBox(height: 4)],
          Text(text, style: TextStyle(fontSize: 14.5, height: 1.4, color: colors.textSecondary)),
        ],
      ),
    );
  }
}

/// The learner's own introduction (the course's line with their name in it), and what it means.
class _NameLine extends StatelessWidget {
  const _NameLine({required this.line, required this.track, required this.source});

  final Expression line;
  final CourseTrackInfo track;
  final String source;

  @override
  Widget build(BuildContext context) {
    final colors = LangQuestColors.of(context);
    final meaning = line.meaningIn(source)?.meaning;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors.background, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TargetText(expression: line, track: track, fontSize: 20),
          if (meaning != null && meaning.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              meaning,
              style: TextStyle(fontSize: 13.5, color: colors.textSecondary, fontFamilyFallback: fontFallbackFor(track)),
            ),
          ],
        ],
      ),
    );
  }
}
