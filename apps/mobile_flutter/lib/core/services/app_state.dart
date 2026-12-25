import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/learn/learn_logic.dart';
import '../backend/account.dart';
import '../backend/sync_service.dart';
import '../content/content_source.dart';
import '../content/content_bundle.dart';
import '../content/content_models.dart';
import '../content/learner_name.dart';
import '../content/speaker_forms.dart';
import '../learning/srs.dart';
import '../learning/journey.dart';
import '../learning/learner_brief.dart';
import '../theme/accents.dart';
import '../theme/colors.dart';
import 'learner_state.dart';
import 'learner_store.dart';

/// Clock used for schedules, streaks and XP days (overridden in tests).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Language of the device, used until the learner picks one (overridden in tests).
final deviceLanguageProvider = Provider<String>((ref) => PlatformDispatcher.instance.locale.languageCode);

/// Most reviews offered in one sitting, so new material is never crowded out (`maxReviewsPerSession`).
const maxReviewsPerSession = 12;

/// What finishing an Adventure episode earned: the XP of this visit, and how many of its phrases are new to review.
typedef EpisodeCredit = ({int xp, int newCards});

/// Whether a phrase practised in an episode can come back in review: lines improvised for a branching visit
/// (`visit/…`) and single picture words (`word/…`) have no recording and no place in the course to be shown from.
bool reviewablePhrase(String expressionId) => !expressionId.startsWith('visit/') && !expressionId.startsWith('word/');

/// Everything the screens read: the learner's saved state plus the content bundle it refers to.
class AppState {
  final ContentBundle content;
  final LearnerState learner;
  final String deviceLanguage;

  const AppState({required this.content, required this.learner, required this.deviceLanguage});

  /// Interface language: the learner's choice, else the device language when supported, else English.
  String get uiLanguage {
    final chosen = learner.uiLanguage;
    if (chosen != null && supportedInstructionLanguages.contains(chosen)) return chosen;
    return supportedInstructionLanguages.contains(deviceLanguage) ? deviceLanguage : 'en';
  }

  bool get isDark => learner.darkMode;
  LangQuestColors get colors => isDark ? LangQuestColors.dark : LangQuestColors.light;

  bool get hasEnrollment => learner.enrollments.isNotEmpty;

  /// The course being learned (null before the first enrollment).
  Course? get activeCourse {
    final e = learner.activeEnrollment;
    return e == null ? null : content.course(e.trackId, e.source);
  }

  /// What a conversation partner is told about this learner on the active course ([LearnerBrief]); null where the
  /// course has no journey (no level was chosen). [focus]: the scene the conversation is about.
  LearnerBrief? brief({String? focus}) {
    final course = activeCourse;
    final path = learner.journey;
    return course == null || path == null ? null : LearnerBrief.of(path, course, focus: focus);
  }

  String? get activeTrackId => activeCourse?.track.id;

  /// How the active course is written (its script, Latin letters, or both).
  ScriptDisplay get scriptDisplay => learner.scriptFor(activeTrackId);
  CourseAccent get accent => CourseAccent.forTrack(activeCourse?.track, isDark: isDark);

  /// Calls are immersive: always the dark palette, whatever the app's look.
  LangQuestColors get callColors => LangQuestColors.dark;
  CourseAccent get callAccent => accentFor(dark: true);

  /// The course accent for a light or dark surface (shared widgets follow the theme they sit in: dark inside a call).
  CourseAccent accentFor({required bool dark}) => CourseAccent.forTrack(activeCourse?.track, isDark: dark);

  CourseProgress get progress {
    final course = activeCourse;
    return course == null ? const CourseProgress() : learner.progressOf(course.id);
  }

  /// The comparison edition teaches the icons once per course. Reading
  /// hints and unfinished turns don't count as completing the first lesson.
  bool get useLessonIcons {
    if (!learner.adventure) return false;
    final journey = learner.journey;
    if (journey != null && (journey.visits.contains('first/${Journey.basicsKey}/done') || journey.episodesPractised > 0)) return true;
    return progress.stops.values.any((stops) => stops.contains(PathStop.learn) || stops.contains(PathStop.mission));
  }

  Set<PathStop> stopsDone(String missionKey) => progress.stopsDone(missionKey);

  LessonCheckpoint? checkpoint(String missionKey, PathStop stop) => progress.checkpoint(missionKey, stop);

  /// A mission opens once the one before it is completed (the first is always open).
  bool isUnlocked(Course course, String missionKey) {
    final i = course.indexOfMission(missionKey);
    if (i <= 0) return i == 0;
    if (learner.adventure) return true; // Free exploration never grants completion credit.
    return learner.progressOf(course.id).isMissionCompleted(course.missions[i - 1].key);
  }

  /// The first mission of the course not completed yet; null when the whole course is done.
  Mission? nextMission(Course course) {
    final p = learner.progressOf(course.id);
    final path = learner.journeys[course.id];
    final choices = learner.adventure && path != null ? path.itinerary(course) : course.missions;
    for (final m in choices) {
      if (!p.isMissionCompleted(m.key)) return m;
    }
    return null;
  }

  /// Due review cards of the active course, most fragile first, capped per session.
  List<ReviewCard> dueCards(DateTime now, {Scheduler scheduler = const Scheduler()}) {
    final due = [
      for (final c in progress.cards.values)
        if (c.isDue(now)) c,
    ]..sort((a, b) => scheduler.retrievabilityAt(a, now).compareTo(scheduler.retrievabilityAt(b, now)));
    return due.take(maxReviewsPerSession).toList();
  }

  int streak(DateTime now) => streakDays(learner.xpByDay, now);
}

class AppStateNotifier extends Notifier<AppState> implements RestoreTarget {
  static const _scheduler = Scheduler();

  @override
  AppState build() {
    // A course's chapters arriving (opened, taken or restored) changes the content only; the learner stays as is.
    ref.listen(
      contentBundleProvider,
      (_, content) => state = AppState(content: _contentFor(content, state.learner), learner: state.learner, deviceLanguage: state.deviceLanguage),
    );
    final saved = ref.read(learnerStoreProvider).load();
    final learner = _creditPractice(saved, ref.read(clockProvider)().toUtc());
    if (!identical(learner, saved)) ref.read(learnerStoreProvider).save(learner);
    return AppState(content: _contentFor(ref.read(contentBundleProvider), learner), learner: learner, deviceLanguage: ref.watch(deviceLanguageProvider));
  }

  /// Once per device: the phrases an Adventure learner practised before episodes fed spaced review get their review
  /// cards — said alone and understood starts as good, the rest as hard. No XP is given for the past.
  static LearnerState _creditPractice(LearnerState learner, DateTime now) {
    if (learner.practiceCredited || !learner.adventure) return learner;
    var updated = learner.copyWith(practiceCredited: true);
    for (final MapEntry(key: courseId, value: journey) in learner.journeys.entries) {
      final progress = learner.progressOf(courseId);
      final cards = <String, ReviewCard>{
        for (final (ids, rating) in [(journey.support, ReviewRating.hard), (journey.independent, ReviewRating.good)])
          for (final id in ids)
            if (reviewablePhrase(id) && !progress.cards.containsKey(id)) id: _scheduler.review(ReviewCard.fresh(id, now), rating, now).card,
      };
      if (cards.isNotEmpty) updated = updated.withCourse(courseId, progress.withCards(cards));
    }
    return updated;
  }

  DateTime get _now => ref.read(clockProvider)();

  /// The content as this learner says it: in their grammatical form, with their first name where a line leaves it.
  static ContentBundle _contentFor(ContentBundle content, LearnerState learner) => withLearnerName(forSpeaker(content, learner.speakerForm), learner.firstName);

  void _update(LearnerState learner) {
    final previous = state.learner;
    final content = previous.speakerForm == learner.speakerForm && previous.firstName == learner.firstName ? state.content : _contentFor(ref.read(contentBundleProvider), learner);
    state = AppState(content: content, learner: learner, deviceLanguage: state.deviceLanguage);
    ref.read(learnerStoreProvider).save(learner);
  }

  void setJourney(Journey journey) {
    final course = state.activeCourse;
    if (!state.learner.adventure || course == null) return;
    final level = state.learner.journeys[course.id]?.level;
    _update(state.learner.copyWith(journeys: {...state.learner.journeys, course.id: journey}));
    // The account keeps the level too (calls pitch the partner's language at it): a new choice is sent.
    if (level != journey.level) _accountChanged();
  }

  void setUiLanguage(String code) {
    if (!supportedInstructionLanguages.contains(code)) return;
    _update(state.learner.copyWith(uiLanguage: code));
  }

  void setDarkMode(bool dark) => _update(state.learner.copyWith(darkMode: dark, followDeviceTheme: false));
  void toggleTheme() => setDarkMode(!state.isDark);

  /// Follow the device's light/dark setting from now on, starting with its current one ([deviceDark]).
  void followDeviceTheme(bool deviceDark) => _update(state.learner.copyWith(followDeviceTheme: true, darkMode: deviceDark));

  /// The device switched between light and dark: mirrored only while the learner follows the device.
  void deviceThemeChanged(bool deviceDark) {
    final learner = state.learner;
    if (learner.followDeviceTheme && learner.darkMode != deviceDark) _update(learner.copyWith(darkMode: deviceDark));
  }

  void setTextScale(double scale) => _update(state.learner.copyWith(textScale: nearestTextScale(scale)));
  void setReduceMotion(bool reduce) => _update(state.learner.copyWith(reduceMotion: reduce));
  void setMascot(bool shown) => _update(state.learner.copyWith(mascot: shown));

  /// Write the course [trackId] as [display] says.
  void setScriptDisplay(String trackId, ScriptDisplay display) => _update(state.learner.copyWith(scripts: {...state.learner.scripts, trackId: display}));

  /// The learner's first name ([cleanFirstName]); an empty one forgets it.
  void setFirstName(String name) => _update(state.learner.copyWith(firstName: cleanFirstName(name)));
  void setSpeakerForm(SpeakerForm form) => _update(state.learner.copyWith(speakerForm: form));
  void setReadAloud(bool on) => _update(state.learner.copyWith(readAloud: on));
  void setSoundEffects(bool on) => _update(state.learner.copyWith(soundEffects: on));
  void setPlaceSounds(bool on) => _update(state.learner.copyWith(placeSounds: on));

  /// Enroll in (track, source) — only when the bundle has content for that pair — and make it the active course. Its
  /// chapters are read now if they were not yet (the course screen reads them before offering to start); until then
  /// [AppState.activeCourse] is null, and a failed read is shown and tried again by `ActiveCourseGate`.
  bool enroll(String trackId, String source, {String? labAccent}) {
    if (!state.content.isAvailable(trackId, source)) return false;
    final learner = state.learner;
    final id = courseIdFor(trackId, source);
    final enrollments = learner.isEnrolled(trackId, source)
        ? learner.enrollments
        : [...learner.enrollments, Enrollment(trackId: trackId, source: source, enrolledAt: _now.toUtc(), labAccent: labAccent)];
    _update(learner.copyWith(enrollments: enrollments, activeCourseId: id));
    loadCourse(trackId).ignore();
    _accountChanged();
    return true;
  }

  /// Reads [trackId]'s chapters unless they are in memory ([ContentNotifier.loadCourse]).
  @override
  Future<void> loadCourse(String trackId) => ref.read(contentBundleProvider.notifier).loadCourse(trackId);

  // ── Account sync (RestoreTarget) ─────────────────────────────────────────────────────────────────────────────

  @override
  AppState get current => state;

  /// A course of the learner's account, added on this device; it becomes active only when none is.
  @override
  void restoreEnrollment(String trackId, String source) {
    final learner = state.learner;
    if (!state.content.isAvailable(trackId, source) || learner.isEnrolled(trackId, source)) return;
    _update(
      learner.copyWith(
        enrollments: [
          ...learner.enrollments,
          Enrollment(trackId: trackId, source: source, enrolledAt: _now.toUtc()),
        ],
        activeCourseId: learner.activeCourseId ?? courseIdFor(trackId, source),
      ),
    );
  }

  /// Missions completed with this account elsewhere: every stop marked done so the path unlocks — no XP and no
  /// review cards (those stay with the device that earned them).
  @override
  void restoreCompletedMissions(String courseId, Iterable<String> missionKeys) {
    var progress = state.learner.progressOf(courseId);
    for (final key in missionKeys) {
      for (final stop in const [PathStop.learn, PathStop.practise, PathStop.play, PathStop.mission]) {
        progress = progress.withStop(key, stop);
      }
    }
    _update(state.learner.withCourse(courseId, progress));
  }

  /// When the mission stop opened (sent with its completion, so the server sees a real attempt window).
  void missionOpened(String missionKey) {
    final course = state.activeCourse;
    if (!state.learner.adventure && course != null) ref.read(syncLedgerProvider).missionOpened(course.id, missionKey, _now);
  }

  void _accountChanged() => ref.read(accountProvider.notifier).scheduleSync();

  void switchCourse(String courseId) {
    if (!state.learner.enrollments.any((e) => e.courseId == courseId)) return;
    _update(state.learner.copyWith(activeCourseId: courseId));
  }

  void updateAccentLab(String courseId, String accent, {String? practised}) {
    final learner = state.learner;
    if (learner.activeEnrollment?.courseId != courseId) return;
    _update(learner.copyWith(enrollments: [for (final e in learner.enrollments) e.courseId == courseId ? e.withLab(accent, practised: practised) : e]));
  }

  /// Remove one course and its progress (other courses and XP history stay).
  void unenroll(String courseId) {
    final learner = state.learner;
    final enrollments = [
      for (final e in learner.enrollments)
        if (e.courseId != courseId) e,
    ];
    final courses = {...learner.courses}..remove(courseId);
    final fallback = enrollments.where((e) => e.source == preferredInstructionLanguage).firstOrNull ?? enrollments.firstOrNull;
    final active = learner.activeCourseId == courseId ? fallback?.courseId : learner.activeCourseId;
    _update(learner.copyWith(enrollments: enrollments, courses: courses, journeys: {...learner.journeys}..remove(courseId), activeCourseId: active));
    _releaseCoursesLeft();
  }

  /// Lets go of the courses the learner no longer takes: out of memory, and out of the device's content cache. Only
  /// what they selected is kept.
  void _releaseCoursesLeft() {
    final taken = {for (final e in state.learner.enrollments) e.trackId};
    final content = ref.read(contentBundleProvider.notifier);
    final source = ref.read(contentSourceProvider);
    for (final track in state.content.tracks) {
      if (taken.contains(track.id) || track.sources.isEmpty || !state.content.isLoaded(track.id)) continue;
      content.unloadCourse(track.id);
      unawaited(source?.forgetCourse(track.id));
    }
  }

  /// Save the next step of an unfinished activity in the active course.
  void saveCheckpoint(String missionKey, LessonCheckpoint checkpoint) {
    final course = state.activeCourse;
    if (course == null || course.indexOfMission(missionKey) < 0) return;
    final progress = state.progress;
    if (progress.stopsDone(missionKey).contains(checkpoint.stop)) return;
    _update(state.learner.withCourse(course.id, progress.withCheckpoint(missionKey, checkpoint)));
  }

  void setMissionQuiet(String missionKey, bool quiet) {
    final course = state.activeCourse;
    if (course == null || course.indexOfMission(missionKey) < 0 || state.progress.quietMissions.contains(missionKey) == quiet) return;
    _update(state.learner.withCourse(course.id, state.progress.withQuietMission(missionKey, quiet)));
  }

  /// Mark a Learn, Practise or Play stop of [missionKey] done in the active course (+5 XP the first time).
  void completeStop(String missionKey, PathStop stop) {
    final course = state.activeCourse;
    if (course == null || course.indexOfMission(missionKey) < 0) return;
    final progress = state.learner.progressOf(course.id);
    if (progress.stopsDone(missionKey).contains(stop)) return;
    _update(state.learner.withCourse(course.id, progress.withStop(missionKey, stop)).withXp(XpAmounts.stepCompleted, _now));
  }

  /// The Mission stop is done: +50 XP the first time, and each phrase the learner used enters spaced review with
  /// the rating its exchange earned (first-try right = good, otherwise hard). Existing schedules are left as they are.
  void completeMission(String missionKey, Map<String, ReviewRating> ratingsByExpressionId) {
    final course = state.activeCourse;
    if (course == null || course.indexOfMission(missionKey) < 0) return;
    final now = _now.toUtc();
    final progress = state.learner.progressOf(course.id);
    final firstTime = !progress.isMissionCompleted(missionKey);
    final newCards = <String, ReviewCard>{
      for (final e in ratingsByExpressionId.entries)
        if (!progress.cards.containsKey(e.key)) e.key: _scheduler.review(ReviewCard.fresh(e.key, now), e.value, now).card,
    };
    var learner = state.learner.withCourse(course.id, progress.withStop(missionKey, PathStop.mission).withCards(newCards));
    if (firstTime) learner = learner.withXp(XpAmounts.missionCompleted, now);
    _update(learner);
    if (firstTime && !state.learner.adventure) {
      ref.read(syncLedgerProvider).missionCompleted(course.id, missionKey, now, firstTryEverywhere: ratingsByExpressionId.values.every((r) => r == ReviewRating.good));
      _accountChanged();
    }
  }

  /// An Adventure episode (or the basics, [Journey.basicsKey]) played to its end. Each phrase the learner answered
  /// enters spaced review with the rating its answer earned ([ratingsByExpressionId]; existing schedules are left as
  /// they are), and the visit earns XP: [XpAmounts.episodeCompleted] the first time (a step's worth for the basics),
  /// a step's worth once a day for a replay, and nothing when every reply was only read from the model ([silent]).
  /// The scene's whole conversation, held as the step after its short scene ([conversation]), is counted apart: it
  /// earns its own first time, on the very day the short scene did. So is that conversation said again from memory
  /// some scenes later ([again]): its first time back is a step of the route too.
  /// The mission itself is not completed: only its Mission stop does that ([completeMission]).
  EpisodeCredit completeEpisode(
    String episodeKey,
    Map<String, ReviewRating> ratingsByExpressionId, {
    bool silent = false,
    bool conversation = false,
    bool again = false,
  }) {
    final course = state.activeCourse;
    final basics = episodeKey == Journey.basicsKey;
    if (!state.learner.adventure || course == null || (!basics && course.indexOfMission(episodeKey) < 0)) return (xp: 0, newCards: 0);
    final now = _now;
    final progress = state.learner.progressOf(course.id);
    final newCards = <String, ReviewCard>{
      for (final e in ratingsByExpressionId.entries)
        if (reviewablePhrase(e.key) && !progress.cards.containsKey(e.key))
          e.key: _scheduler.review(ReviewCard.fresh(e.key, now.toUtc()), e.value, now.toUtc()).card,
    };
    final today = dayKey(now);
    final counted = basics
        ? episodeKey
        : again
        ? 'again/$episodeKey'
        : conversation
        ? 'talk/$episodeKey'
        : episodeKey;
    final last = progress.episodeXpDay[counted];
    final xp = silent || last == today
        ? 0
        : last == null && !basics
        ? XpAmounts.episodeCompleted
        : XpAmounts.stepCompleted;
    var updated = progress.withCards(newCards);
    if (xp > 0) updated = updated.withEpisodeXp(counted, today);
    if (xp > 0 || newCards.isNotEmpty) _update(state.learner.withCourse(course.id, updated).withXp(xp, now));
    return (xp: xp, newCards: newCards.length);
  }

  /// XP the server awarded for something done on this device (a live call's evaluation), so the learner's total
  /// shows what the call summary said.
  void addServerXp(int amount) {
    if (amount <= 0) return;
    _update(state.learner.withXp(amount, _now));
  }

  /// A mini-game round played to the end: practice, paid like a step (+5 XP; `GameStats` calls this once a day per
  /// game).
  void gameRoundPlayed() => _update(state.learner.withXp(XpAmounts.stepCompleted, _now));

  /// Rate one due card (+3 XP).
  void reviewCard(String expressionId, ReviewRating rating) {
    final course = state.activeCourse;
    if (course == null) return;
    final progress = state.learner.progressOf(course.id);
    final card = progress.cards[expressionId];
    if (card == null) return;
    final now = _now.toUtc();
    final next = _scheduler.review(card, rating, now).card;
    _update(state.learner.withCourse(course.id, progress.withCards({expressionId: next})).withXp(XpAmounts.reviewCompleted, now));
  }

  /// Settings › reset: forgets the courses and progress on this device; the interface and display choices stay.
  void resetAll() {
    final l = state.learner;
    _update(
      LearnerState(
        adventure: l.adventure,
        uiLanguage: l.uiLanguage,
        darkMode: l.darkMode,
        followDeviceTheme: l.followDeviceTheme,
        textScale: l.textScale,
        reduceMotion: l.reduceMotion,
        mascot: l.mascot,
        readAloud: l.readAloud,
        soundEffects: l.soundEffects,
        placeSounds: l.placeSounds,
        speakerForm: l.speakerForm,
        firstName: l.firstName,
        scripts: l.scripts,
        practiceCredited: l.practiceCredited,
      ),
    );
    _releaseCoursesLeft();
  }
}

final appStateProvider = NotifierProvider<AppStateNotifier, AppState>(AppStateNotifier.new);
