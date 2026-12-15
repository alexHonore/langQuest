import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../navigation/nav.dart';
import '../../core/backend/account.dart';
import '../../core/backend/server_voice.dart';
import '../../core/audio/clip_player_provider.dart';
import '../../core/content/course_loading.dart';
import '../../core/content/content_models.dart';
import '../../core/layout/fit_page.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/accents.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../core/theme/typography.dart';
import '../../l10n/l10n.dart';
import '../accent_lab/accent_catalog.dart';
import '../accent_lab/accent_choice.dart';
import '../learn/learn_content.dart';
import '../learn/learn_widgets.dart';
import '../onboarding/arrival_screen.dart';

/// One course before enrolling (CONVENTIONS §8 disclosure): what it includes from the chosen instruction
/// language, and what it does not have yet — the draft status first. Learners only enroll where content exists.
/// Opening it reads the course's chapters (each course is a file of its own), so starting it is immediate.
/// What an account adds (live calls, spoken answers checked) is listed only when the server offers it for this course
/// (`GET /v1/courses`); offline, those stay under "not yet".
class CourseDetailScreen extends ConsumerStatefulWidget {
  final String trackId;
  final String? initialSource;
  const CourseDetailScreen({super.key, required this.trackId, this.initialSource});

  @override
  ConsumerState<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends ConsumerState<CourseDetailScreen> {
  String? _source;
  String? _labAccent;

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final track = appState.content.track(widget.trackId);
    if (track == null) return const MissionUnavailable();
    final ui = appState.uiLanguage;
    final accent = CourseAccent.forTrack(track, isDark: appState.isDark);
    final sources = appState.content.sourcesFor(track.id);
    final selected = _source ?? widget.initialSource;
    final source = sources.contains(selected) ? selected : sources.firstOrNull;
    // Null while the course's chapters are being read (shown by CourseLoading below) and for a planned course.
    final course = source == null ? null : appState.content.course(track.id, source);
    final enrolled = source != null && appState.learner.isEnrolled(track.id, source);
    final options = source == null || enrolled ? const <LabAccent>[] : accentsFor(track.id, source);
    final accentChoice = options.length > 1 ? selectedAccent(track.id, source!, _labAccent) : null;
    final offer = source == null ? null : ref.watch(serverOffersProvider(source)).asData?.value[track.id];
    final liveCalls = offer?.liveCalls ?? false;
    final spokenCheck = offer?.spokenCheck ?? false;
    // Phrases Tatoeba has as written (real examples, scripts/src/attach-tatoeba-examples.ts).
    final phraseIds = {for (final m in course?.missions ?? const <Mission>[]) ...m.expressions.map((e) => e.id)};
    final realExamples = appState.content.examples;
    final attested = phraseIds.where((id) => realExamples.of(id)?.attested != null).length;
    final dialect = track.voiceLocale == null;
    final bundled = ref.watch(bundledVoiceProvider);
    final aiVoiceWithAccount = ref.watch(clipPlayerFactoryProvider) != null && (offer?.aiVoice ?? false);
    final hasClips = bundled != null && phraseIds.any(bundled.has);
    final hasAudioLessons =
        hasClips &&
        course!.missions.any(
          (mission) =>
              planAudible(buildLearnPlan(mission: mission, track: track, source: course.source, character: appState.content.characterOf(mission)), bundled.has),
        );

    Widget bullet(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 14, height: 1.35, color: colors.textPrimary)),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: FitPage(
                alignment: Alignment.topCenter,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
                          tooltip: l10n.back,
                          onPressed: () => context.popOrHome(),
                        ),
                      ],
                    ),
                    // The course's emblem and both of its names: the same badge the catalog row carried.
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: appState.accent.primarySoft, borderRadius: BorderRadius.circular(24)),
                      child: Row(
                        children: [
                          CourseGlyph(accent: accent, glyph: track.emblemGlyph, size: 64, fontFallback: fontFallbackFor(track)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(track.name(ui), style: displayStyle(size: 23, color: colors.textPrimary)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  track.nativeName,
                                  textDirection: track.rtl ? TextDirection.rtl : TextDirection.ltr,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textSecondary,
                                    fontFamilyFallback: fontFallbackFor(track),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (ui == 'en' && track.teachingFocus.isNotEmpty) ...[
                      // The catalog's teaching focus exists in English only; never shown inside a French interface.
                      const SizedBox(height: 12),
                      Text(track.teachingFocus, style: TextStyle(fontSize: 14, height: 1.4, color: colors.textSecondary)),
                    ],
                    const SizedBox(height: 18),
                    if (source == null)
                      GlassContainer(
                        level: GlassLevel.level1,
                        radius: 18,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(LucideIcons.calendarDays, color: colors.textMuted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                l10n.coursePlanned,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: colors.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (sources.length > 1) ...[
                        Text(
                          l10n.courseLearnFrom,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: colors.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final s in sources)
                              ChoiceChip(
                                label: Text(s == 'en' ? 'English' : 'Français'),
                                selected: s == source,
                                onSelected: (_) => setState(() => _source = s),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ] else ...[
                        Text(
                          l10n.courseExplanationsIn(l10n.languageName(source)),
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: colors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (accentChoice != null) ...[
                        SurfaceCard(
                          child: AccentChoice(
                            onboarding: true,
                            options: options,
                            selected: accentChoice,
                            onChanged: (a) => setState(() => _labAccent = a.locale),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (course == null)
                        CourseLoading(trackId: track.id)
                      else ...[
                        ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 8),
                          title: Text(l10n.courseIncludesTitle),
                          subtitle: Text(l10n.courseIncludesMissions(course.missions.length)),
                          initiallyExpanded: MediaQuery.sizeOf(context).height >= 1100,
                          leading: const Icon(LucideIcons.info, size: 20),
                          maintainState: true,
                          children: [
                            GlassContainer(
                              level: GlassLevel.level1,
                              radius: 18,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  bullet(LucideIcons.check, colors.success, appState.learner.adventure ? l10n.journeyOptional : l10n.courseIncludesLearn),
                                  bullet(LucideIcons.check, colors.success, l10n.courseIncludesReview),
                                  bullet(LucideIcons.gamepad2, colors.success, l10n.courseIncludesGames),
                                  if (hasAudioLessons)
                                    bullet(LucideIcons.headphones, colors.success, l10n.courseIncludesAudioLessons(l10n.courseVoiceAi))
                                  else if (hasClips)
                                    bullet(LucideIcons.audioLines, colors.success, l10n.courseIncludesAiClips),
                                  if (!hasAudioLessons && aiVoiceWithAccount) bullet(LucideIcons.audioLines, colors.success, l10n.courseVoiceWithAccount),
                                  if (liveCalls) bullet(LucideIcons.phoneCall, colors.success, l10n.courseIncludesLiveCalls(offer!.characters)),
                                  if (spokenCheck) bullet(LucideIcons.mic, colors.success, l10n.courseIncludesSpokenCheck),
                                  if (attested > 0) bullet(LucideIcons.badgeCheck, colors.success, l10n.courseIncludesRealExamples(attested, phraseIds.length)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            GlassContainer(
                              level: GlassLevel.level1,
                              radius: 18,
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.courseMissingTitle,
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: colors.textPrimary),
                                  ),
                                  const SizedBox(height: 12),
                                  if (course.isDraft) bullet(LucideIcons.triangleAlert, colors.warning, l10n.courseMissingNativeReview),
                                  if (dialect && (liveCalls || spokenCheck || aiVoiceWithAccount))
                                    bullet(LucideIcons.triangleAlert, colors.warning, l10n.courseLimitedForDialect),
                                  if (!hasClips && !aiVoiceWithAccount) bullet(LucideIcons.minus, colors.textMuted, l10n.courseMissingLineAudio),
                                  if (!liveCalls) bullet(LucideIcons.minus, colors.textMuted, l10n.courseMissingConversation),
                                  bullet(
                                    LucideIcons.minus,
                                    colors.textMuted,
                                    spokenCheck ? l10n.courseMissingPronunciationScore : l10n.courseMissingPronunciation,
                                  ),
                                  bullet(LucideIcons.minus, colors.textMuted, l10n.courseMissingAudioRecorded),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            if (course != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: LearnPrimaryButton(
                  label: enrolled ? l10n.courseContinue : l10n.courseStart,
                  icon: LucideIcons.chevronRight,
                  onPressed: () {
                    final notifier = ref.read(appStateProvider.notifier);
                    // The very first course ends the first run with a warm-up phrase; later ones open Home. Melo asks
                    // first what is still to ask (the learner's name on the first run, how a new script is written).
                    final firstCourse = !ref.read(appStateProvider).hasEnrollment;
                    if (enrolled) {
                      notifier.switchCourse(course.id);
                    } else {
                      notifier.enroll(track.id, course.source, labAccent: accentChoice?.locale);
                    }
                    context.go(arrivalRoute(state: ref.read(appStateProvider), firstRun: firstCourse, next: firstCourse ? '/warmup' : '/'));
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
