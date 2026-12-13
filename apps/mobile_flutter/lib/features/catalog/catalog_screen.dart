import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/content/content_models.dart';
import '../../core/services/app_state.dart';
import '../../core/theme/accents.dart';
import '../../core/theme/glass.dart';
import '../../core/theme/script_fonts.dart';
import '../../l10n/l10n.dart';
import '../../navigation/nav.dart';
import '../learn/learn_logic.dart';

String _languageName(CourseTrackInfo track, String ui) => track.name(ui).split(' (').first;

// The native name on the parent row represents the language as a whole.
// The picker below it keeps the catalog's native name for each course.
String? _nativeLanguage(String code) => switch (code) {
  'ar' => 'العربية',
  'zh' => '中文',
  'es' => 'Español',
  'pt' => 'Português',
  _ => null,
};

String _versionName(CourseTrackInfo track, String ui, AppLocalizations l10n) {
  if (track.id == 'arabic-moroccan') return l10n.catalogDarija;
  if (track.id == 'arabic-eastern') return l10n.catalogLevantine;
  final name = track.name(ui);
  final start = name.indexOf(' (');
  if (start == -1 || !name.endsWith(')')) return name;
  final version = name.substring(start + 2, name.length - 1);
  return version.isEmpty ? name : version[0].toUpperCase() + version.substring(1);
}

/// The same course picker serves first run and subsequent enrollments.
class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key, this.onboarding = false});

  final bool onboarding;

  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  // Explanations start in the language the interface is in: an English reader is not handed a French course.
  late String _source = () {
    final ui = ref.read(appStateProvider).uiLanguage;
    return supportedInstructionLanguages.contains(ui) ? ui : preferredInstructionLanguage;
  }();
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final ui = appState.uiLanguage;
    final grouped = appState.learner.adventure;
    final terms = foldDiacritics(_query).trim().split(RegExp(r'\s+'));
    final groups = <String, List<CourseTrackInfo>>{};
    final matches = <String>{};
    const priority = ['russian', 'lingala', 'swahili', 'arabic-moroccan', 'chinese-simplified', 'spanish-latin-american', 'spanish-spain'];
    final all = appState.content.tracks;
    final tracks = grouped && _source == 'fr'
        ? [for (final id in priority) ...all.where((t) => t.id == id), ...all.where((t) => !priority.contains(t.id))]
        : all;
    for (final track in tracks) {
      final sources = appState.content.sourcesFor(track.id);
      if (!sources.contains(_source) && (widget.onboarding || sources.isNotEmpty)) continue;
      final names = foldDiacritics(
        [
          track.id,
          track.nativeName,
          track.varietyName,
          ...track.names.values,
          if (grouped) ...[?_nativeLanguage(track.languageCode), _versionName(track, ui, l10n)],
        ].join(' '),
      );
      final match = terms.every(names.contains);
      if (match) matches.add(track.id);
      if (!grouped && !match) continue;
      final key = track.languageCode.isEmpty ? track.id : track.languageCode;
      (groups[key] ??= []).add(track);
    }
    // Filter languages after grouping. A query like "darija" should bring
    // the matching variety to the top without bypassing the choice.
    groups.removeWhere((_, courses) => !courses.any((course) => matches.contains(course.id)));

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(LucideIcons.arrowLeft, color: colors.textPrimary),
                    tooltip: l10n.back,
                    onPressed: () => context.popOrHome(),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        widget.onboarding ? l10n.pickCourseTitle : l10n.catalogTitle,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colors.textPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: TextField(
                style: TextStyle(color: colors.textPrimary, fontSize: 15),
                decoration: InputDecoration(
                  prefixIcon: Icon(LucideIcons.search, size: 18, color: colors.textSecondary),
                  hintText: l10n.catalogSearch,
                  hintStyle: TextStyle(color: colors.textSecondary, fontSize: 14),
                  filled: true,
                  fillColor: colors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: colors.focusRing, width: 2),
                  ),
                ),
                onChanged: (query) => setState(() => _query = query),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(l10n.courseLearnFrom, style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                  for (final source in supportedInstructionLanguages)
                    ChoiceChip(label: Text(l10n.languageName(source)), selected: source == _source, onSelected: (_) => setState(() => _source = source)),
                ],
              ),
            ),
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _query.trim().isEmpty ? l10n.pickCourseNone : l10n.catalogNoResults(_query.trim()),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.textSecondary),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        for (final courses in groups.values)
                          if (grouped && courses.length > 1)
                            _TrackRow(
                              key: ValueKey('language-${courses.first.languageCode}'),
                              track: courses.first,
                              source: _source,
                              versions: [...courses.where((t) => matches.contains(t.id)), ...courses.where((t) => !matches.contains(t.id))],
                            )
                          else ...[
                            if (courses.length > 1)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                                child: Semantics(
                                  header: true,
                                  child: Text(
                                    _languageName(courses.first, ui),
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: colors.textSecondary),
                                  ),
                                ),
                              ),
                            for (final track in courses) _TrackRow(track: track, source: _source),
                          ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackRow extends ConsumerWidget {
  const _TrackRow({super.key, required this.track, required this.source, this.versions = const [], this.inPicker = false});

  final CourseTrackInfo track;
  final String source;
  final List<CourseTrackInfo> versions;
  final bool inPicker;

  Future<void> _open(BuildContext context) async {
    if (inPicker) {
      Navigator.of(context).pop(track);
      return;
    }
    FocusScope.of(context).unfocus();
    final course = versions.isEmpty
        ? track
        : await showModalBottomSheet<CourseTrackInfo>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            backgroundColor: Colors.transparent,
            builder: (_) => _VersionPicker(versions: versions, source: source),
          );
    if (course == null || !context.mounted) return;
    context.push(Uri(path: '/course/${course.id}', queryParameters: {'from': source}).toString());
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appState = ref.watch(appStateProvider);
    final colors = appState.colors;
    final l10n = context.l10n;
    final accent = CourseAccent.forTrack(track, isDark: appState.isDark);
    final group = versions.isNotEmpty;
    final enrolled = group ? versions.any((t) => appState.learner.isEnrolled(t.id, source)) : appState.learner.isEnrolled(track.id, source);
    final ready = appState.content.isAvailable(track.id, source);
    final status = group
        ? l10n.catalogVersions(versions.length)
        : enrolled
        ? l10n.catalogEnrolled
        : (ready ? l10n.missionsCount(track.missionsFrom(source)) : l10n.catalogPlanned);
    final ui = appState.uiLanguage;
    final name = group
        ? _languageName(track, ui)
        : inPicker
        ? _versionName(track, ui, l10n)
        : track.name(ui);
    final native = group ? _nativeLanguage(track.languageCode) : track.nativeName;
    final glyph = group && track.languageCode == 'zh' ? '中' : track.emblemGlyph;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: enrolled ? accent.primary : colors.border),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Material(
            color: enrolled ? accent.primarySoft : colors.surface,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _open(context),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    CourseGlyph(accent: accent, glyph: glyph, size: 44, fontFallback: fontFallbackFor(track)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: colors.textPrimary),
                          ),
                          if (native != null)
                            Text(
                              native,
                              textDirection: track.rtl ? TextDirection.rtl : TextDirection.ltr,
                              style: TextStyle(fontSize: 13, color: colors.textSecondary, fontFamilyFallback: fontFallbackFor(track)),
                            ),
                          Text(status, style: TextStyle(fontSize: 12.5, color: group || enrolled ? accent.primaryText : colors.textSecondary)),
                        ],
                      ),
                    ),
                    if (group && enrolled) Icon(LucideIcons.circleCheck, size: 18, color: accent.primaryText, semanticLabel: l10n.catalogEnrolled),
                    Icon(group ? LucideIcons.chevronDown : LucideIcons.chevronRight, size: 18, color: colors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionPicker extends ConsumerWidget {
  const _VersionPicker({required this.versions, required this.source});
  final List<CourseTrackInfo> versions;
  final String source;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appStateProvider);
    final colors = state.colors;
    final l10n = context.l10n;
    final title = _languageName(versions.first, state.uiLanguage);
    return Container(
      constraints: BoxConstraints(maxWidth: 540, maxHeight: MediaQuery.sizeOf(context).height * .9),
      decoration: BoxDecoration(
        color: colors.elevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(color: colors.borderStrong, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 0, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: colors.textPrimary),
                          ),
                        ),
                        Text(l10n.catalogChooseVersion, style: TextStyle(fontSize: 14, color: colors.textSecondary)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.close,
                    icon: Icon(LucideIcons.x, size: 21, color: colors.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            for (final track in versions) _TrackRow(key: ValueKey('version-${track.id}'), track: track, source: source, inPicker: true),
          ],
        ),
      ),
    );
  }
}
