import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('fr')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'LangQuest'**
  String get appTitle;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabMissions.
  ///
  /// In en, this message translates to:
  /// **'Missions'**
  String get tabMissions;

  /// No description provided for @tabLearn.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get tabLearn;

  /// No description provided for @tabListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get tabListen;

  /// No description provided for @homePathwayTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pathway'**
  String get homePathwayTitle;

  /// No description provided for @homeStepsProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} steps'**
  String homeStepsProgress(int done, int total);

  /// No description provided for @pathwayChapterMissions.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} missions completed'**
  String pathwayChapterMissions(int done, int total);

  /// No description provided for @tabProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get tabProgress;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @you.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get you;

  /// No description provided for @listen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get listen;

  /// No description provided for @listenSlowly.
  ///
  /// In en, this message translates to:
  /// **'Slowly'**
  String get listenSlowly;

  /// No description provided for @listenSlowlySemantics.
  ///
  /// In en, this message translates to:
  /// **'Listen slowly'**
  String get listenSlowlySemantics;

  /// No description provided for @syntheticVoice.
  ///
  /// In en, this message translates to:
  /// **'Synthetic voice'**
  String get syntheticVoice;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepOf(int step, int total);

  /// No description provided for @xpGain.
  ///
  /// In en, this message translates to:
  /// **'+{xp} XP'**
  String xpGain(int xp);

  /// No description provided for @languageName.
  ///
  /// In en, this message translates to:
  /// **'{code, select, en{English} fr{French} ru{Russian} other{{code}}}'**
  String languageName(String code);

  /// No description provided for @fromLanguage.
  ///
  /// In en, this message translates to:
  /// **'{code, select, en{from English} fr{from French} ru{from Russian} other{from {code}}}'**
  String fromLanguage(String code);

  /// No description provided for @notNativeReviewed.
  ///
  /// In en, this message translates to:
  /// **'Not yet reviewed by native speakers'**
  String get notNativeReviewed;

  /// No description provided for @draftChapterNotice.
  ///
  /// In en, this message translates to:
  /// **'AI-drafted chapter, not yet reviewed by native speakers. It may contain mistakes.'**
  String get draftChapterNotice;

  /// No description provided for @missionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 mission} other{{count} missions}}'**
  String missionsCount(int count);

  /// No description provided for @arrivalSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get arrivalSkip;

  /// No description provided for @arrivalContinue.
  ///
  /// In en, this message translates to:
  /// **'Let’s go'**
  String get arrivalContinue;

  /// No description provided for @arrivalHello.
  ///
  /// In en, this message translates to:
  /// **'I’m Melo, your guide on this trip. Shall we get acquainted?'**
  String get arrivalHello;

  /// No description provided for @arrivalOneQuestion.
  ///
  /// In en, this message translates to:
  /// **'One question before we start.'**
  String get arrivalOneQuestion;

  /// No description provided for @firstNameQuestion.
  ///
  /// In en, this message translates to:
  /// **'What’s your first name?'**
  String get firstNameQuestion;

  /// No description provided for @firstNameHint.
  ///
  /// In en, this message translates to:
  /// **'Your first name'**
  String get firstNameHint;

  /// No description provided for @firstNameNote.
  ///
  /// In en, this message translates to:
  /// **'Melo will greet you by name. It stays on this device.'**
  String get firstNameNote;

  /// No description provided for @firstNameIntro.
  ///
  /// In en, this message translates to:
  /// **'This is how you’ll introduce yourself:'**
  String get firstNameIntro;

  /// No description provided for @firstNameSetting.
  ///
  /// In en, this message translates to:
  /// **'Your first name'**
  String get firstNameSetting;

  /// No description provided for @meloHello.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}!'**
  String meloHello(String name);

  /// No description provided for @scriptChoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'How should it be written?'**
  String get scriptChoiceTitle;

  /// No description provided for @scriptChoiceNote.
  ///
  /// In en, this message translates to:
  /// **'Latin letters show how it sounds. You can change this any time in Settings.'**
  String get scriptChoiceNote;

  /// No description provided for @scriptOwn.
  ///
  /// In en, this message translates to:
  /// **'{script, select, Cyrl{Cyrillic letters} Arab{Arabic script} Hans{Chinese characters} Hant{Chinese characters} Jpan{Japanese script} Kore{Hangul} Grek{Greek letters} Hebr{Hebrew letters} Deva{Devanagari} other{The course’s own script}}'**
  String scriptOwn(String script);

  /// No description provided for @scriptOwnFirst.
  ///
  /// In en, this message translates to:
  /// **'Both, {script, select, Cyrl{Cyrillic letters} Arab{Arabic script} Hans{Chinese characters} Hant{Chinese characters} Jpan{Japanese script} Kore{Hangul} Grek{Greek letters} Hebr{Hebrew letters} Deva{Devanagari} other{the course’s own script}} first'**
  String scriptOwnFirst(String script);

  /// No description provided for @scriptLatinFirst.
  ///
  /// In en, this message translates to:
  /// **'Both, Latin letters first'**
  String get scriptLatinFirst;

  /// No description provided for @scriptLatin.
  ///
  /// In en, this message translates to:
  /// **'Latin letters'**
  String get scriptLatin;

  /// No description provided for @scriptSetting.
  ///
  /// In en, this message translates to:
  /// **'Writing: {course}'**
  String scriptSetting(String course);

  /// No description provided for @speakerFormTitle.
  ///
  /// In en, this message translates to:
  /// **'Which form do you use?'**
  String get speakerFormTitle;

  /// No description provided for @speakerFormHelp.
  ///
  /// In en, this message translates to:
  /// **'This sets the grammar for phrases you say about yourself.'**
  String get speakerFormHelp;

  /// No description provided for @speakerCourse.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get speakerCourse;

  /// No description provided for @speakerMale.
  ///
  /// In en, this message translates to:
  /// **'Masculine'**
  String get speakerMale;

  /// No description provided for @speakerFemale.
  ///
  /// In en, this message translates to:
  /// **'Feminine'**
  String get speakerFemale;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @switchCourse.
  ///
  /// In en, this message translates to:
  /// **'Switch course'**
  String get switchCourse;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Learn a language by using it'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Real situations and real dialects, taught before you are tested. Free: no subscriptions, credits or paywalls.'**
  String get welcomeBody;

  /// No description provided for @welcomeLanguageLabel.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get welcomeLanguageLabel;

  /// No description provided for @welcomeContinue.
  ///
  /// In en, this message translates to:
  /// **'Choose a course'**
  String get welcomeContinue;

  /// No description provided for @pickCourseTitle.
  ///
  /// In en, this message translates to:
  /// **'What do you want to learn?'**
  String get pickCourseTitle;

  /// No description provided for @pickCourseReady.
  ///
  /// In en, this message translates to:
  /// **'Ready to start'**
  String get pickCourseReady;

  /// No description provided for @pickCourseNone.
  ///
  /// In en, this message translates to:
  /// **'No course can be taught from this language yet.'**
  String get pickCourseNone;

  /// No description provided for @seeAllCourses.
  ///
  /// In en, this message translates to:
  /// **'See all 30 courses'**
  String get seeAllCourses;

  /// No description provided for @courseIncludesTitle.
  ///
  /// In en, this message translates to:
  /// **'What this course includes'**
  String get courseIncludesTitle;

  /// No description provided for @courseIncludesMissions.
  ///
  /// In en, this message translates to:
  /// **'Mission pathway ({count, plural, =1{1 mission} other{{count} missions}})'**
  String courseIncludesMissions(int count);

  /// No description provided for @courseIncludesLearn.
  ///
  /// In en, this message translates to:
  /// **'Before each mission: a scene, phrase cards and a practice session'**
  String get courseIncludesLearn;

  /// No description provided for @courseIncludesReview.
  ///
  /// In en, this message translates to:
  /// **'Spaced review of the phrases you use'**
  String get courseIncludesReview;

  /// No description provided for @courseIncludesVoice.
  ///
  /// In en, this message translates to:
  /// **'Lines read by your phone\'s synthetic voice, when it has one for this language'**
  String get courseIncludesVoice;

  /// No description provided for @courseMissingTitle.
  ///
  /// In en, this message translates to:
  /// **'What this course does not have yet'**
  String get courseMissingTitle;

  /// No description provided for @courseMissingNativeReview.
  ///
  /// In en, this message translates to:
  /// **'Native-speaker review: the content is an AI draft and may contain mistakes'**
  String get courseMissingNativeReview;

  /// No description provided for @courseMissingConversation.
  ///
  /// In en, this message translates to:
  /// **'Live conversation with AI characters'**
  String get courseMissingConversation;

  /// No description provided for @courseMissingAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio library'**
  String get courseMissingAudio;

  /// No description provided for @courseMissingPronunciation.
  ///
  /// In en, this message translates to:
  /// **'Spoken pronunciation feedback'**
  String get courseMissingPronunciation;

  /// No description provided for @courseMissingVoiceDialect.
  ///
  /// In en, this message translates to:
  /// **'A voice for this dialect: phone voices speak Modern Standard Arabic, which is not this variety'**
  String get courseMissingVoiceDialect;

  /// No description provided for @courseLearnFrom.
  ///
  /// In en, this message translates to:
  /// **'Learn from'**
  String get courseLearnFrom;

  /// No description provided for @coursePlanned.
  ///
  /// In en, this message translates to:
  /// **'Not available yet. Planned.'**
  String get coursePlanned;

  /// No description provided for @courseStart.
  ///
  /// In en, this message translates to:
  /// **'Start this course'**
  String get courseStart;

  /// No description provided for @courseContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue this course'**
  String get courseContinue;

  /// No description provided for @courseLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading the course…'**
  String get courseLoading;

  /// No description provided for @courseLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'This course could not be loaded. Check your connection and try again.'**
  String get courseLoadFailed;

  /// No description provided for @courseLoadRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get courseLoadRetry;

  /// No description provided for @courseExplanationsIn.
  ///
  /// In en, this message translates to:
  /// **'Explanations in {language}'**
  String courseExplanationsIn(String language);

  /// No description provided for @homeNextMission.
  ///
  /// In en, this message translates to:
  /// **'Next mission'**
  String get homeNextMission;

  /// No description provided for @homeViewMission.
  ///
  /// In en, this message translates to:
  /// **'View mission'**
  String get homeViewMission;

  /// No description provided for @resumeLesson.
  ///
  /// In en, this message translates to:
  /// **'Resume lesson'**
  String get resumeLesson;

  /// No description provided for @homeNextStop.
  ///
  /// In en, this message translates to:
  /// **'Next: {stop}'**
  String homeNextStop(String stop);

  /// No description provided for @homeChapterDone.
  ///
  /// In en, this message translates to:
  /// **'Chapter complete'**
  String get homeChapterDone;

  /// No description provided for @homeChapterDoneBody.
  ///
  /// In en, this message translates to:
  /// **'You have used every phrase of this chapter. Review keeps them alive.'**
  String get homeChapterDoneBody;

  /// No description provided for @homeReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get homeReviewTitle;

  /// No description provided for @reviewsDue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No reviews due} =1{1 review due} other{{count} reviews due}}'**
  String reviewsDue(int count);

  /// No description provided for @nextReviewAt.
  ///
  /// In en, this message translates to:
  /// **'Next review {when}'**
  String nextReviewAt(String when);

  /// No description provided for @streakDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day in a row} other{{count} days in a row}}'**
  String streakDays(int count);

  /// No description provided for @streakPaused.
  ///
  /// In en, this message translates to:
  /// **'Streak paused. Resume whenever you like.'**
  String get streakPaused;

  /// No description provided for @chapterLabel.
  ///
  /// In en, this message translates to:
  /// **'Chapter {index}'**
  String chapterLabel(int index);

  /// No description provided for @missionLabel.
  ///
  /// In en, this message translates to:
  /// **'Mission {index}'**
  String missionLabel(int index);

  /// No description provided for @missionLocked.
  ///
  /// In en, this message translates to:
  /// **'Finish “{title}” first'**
  String missionLocked(String title);

  /// No description provided for @lockedSemantics.
  ///
  /// In en, this message translates to:
  /// **'locked'**
  String get lockedSemantics;

  /// No description provided for @stopLearn.
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get stopLearn;

  /// No description provided for @stopPractise.
  ///
  /// In en, this message translates to:
  /// **'Practise'**
  String get stopPractise;

  /// No description provided for @stopMission.
  ///
  /// In en, this message translates to:
  /// **'Mission'**
  String get stopMission;

  /// No description provided for @stopTalk.
  ///
  /// In en, this message translates to:
  /// **'Talk'**
  String get stopTalk;

  /// No description provided for @stopsDoneSemantics.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} steps done'**
  String stopsDoneSemantics(int done, int total);

  /// No description provided for @pathLearnSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A scene with {name}, then {count, plural, =1{1 phrase} other{{count} phrases}}'**
  String pathLearnSubtitle(String name, int count);

  /// No description provided for @pathPractiseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Pairs, listening, sentences to build'**
  String get pathPractiseSubtitle;

  /// No description provided for @pathPractisePairsOnly.
  ///
  /// In en, this message translates to:
  /// **'Match the pairs'**
  String get pathPractisePairsOnly;

  /// No description provided for @pathMissionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 exchange} other{{count} exchanges}} with {name}'**
  String pathMissionSubtitle(int count, String name);

  /// No description provided for @pathComplete.
  ///
  /// In en, this message translates to:
  /// **'Mission path complete'**
  String get pathComplete;

  /// No description provided for @pathStartStop.
  ///
  /// In en, this message translates to:
  /// **'Start: {stop}'**
  String pathStartStop(String stop);

  /// No description provided for @pathLearnPhrases.
  ///
  /// In en, this message translates to:
  /// **'Learn {count, plural, =1{1 phrase} other{{count} phrases}}'**
  String pathLearnPhrases(int count);

  /// No description provided for @pathPractiseReplies.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reply to practise} other{{count} replies to practise}}'**
  String pathPractiseReplies(int count);

  /// No description provided for @pathContinueStop.
  ///
  /// In en, this message translates to:
  /// **'Continue: {stop}'**
  String pathContinueStop(String stop);

  /// No description provided for @pathDoneSemantics.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get pathDoneSemantics;

  /// No description provided for @pathNextSemantics.
  ///
  /// In en, this message translates to:
  /// **'next'**
  String get pathNextSemantics;

  /// No description provided for @sceneTitle.
  ///
  /// In en, this message translates to:
  /// **'Learn · {title}'**
  String sceneTitle(String title);

  /// No description provided for @sceneYourLine.
  ///
  /// In en, this message translates to:
  /// **'Your line — say it out loud'**
  String get sceneYourLine;

  /// No description provided for @sceneISaidIt.
  ///
  /// In en, this message translates to:
  /// **'I said it'**
  String get sceneISaidIt;

  /// No description provided for @sceneLearnPhrases.
  ///
  /// In en, this message translates to:
  /// **'Learn the phrases'**
  String get sceneLearnPhrases;

  /// No description provided for @speakingSemantics.
  ///
  /// In en, this message translates to:
  /// **'{name} is speaking'**
  String speakingSemantics(String name);

  /// No description provided for @cardsTitle.
  ///
  /// In en, this message translates to:
  /// **'New phrases · {title}'**
  String cardsTitle(String title);

  /// No description provided for @cardsNextPhrase.
  ///
  /// In en, this message translates to:
  /// **'Next phrase'**
  String get cardsNextPhrase;

  /// No description provided for @cardsPractise.
  ///
  /// In en, this message translates to:
  /// **'Practise'**
  String get cardsPractise;

  /// No description provided for @noteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get noteLabel;

  /// No description provided for @practiseTitle.
  ///
  /// In en, this message translates to:
  /// **'Practise · {title}'**
  String practiseTitle(String title);

  /// No description provided for @pairsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Match each phrase with its meaning'**
  String get pairsPrompt;

  /// No description provided for @pairsDone.
  ///
  /// In en, this message translates to:
  /// **'All matched!'**
  String get pairsDone;

  /// No description provided for @pairsNextRound.
  ///
  /// In en, this message translates to:
  /// **'Next round'**
  String get pairsNextRound;

  /// No description provided for @matchedSemantics.
  ///
  /// In en, this message translates to:
  /// **'{label}, matched'**
  String matchedSemantics(String label);

  /// No description provided for @tilesPrompt.
  ///
  /// In en, this message translates to:
  /// **'Build the sentence'**
  String get tilesPrompt;

  /// No description provided for @tilesCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get tilesCheck;

  /// No description provided for @tilesWrong.
  ///
  /// In en, this message translates to:
  /// **'Not quite — tap a word to take it back.'**
  String get tilesWrong;

  /// No description provided for @tilesRemoveSemantics.
  ///
  /// In en, this message translates to:
  /// **'{word}, remove'**
  String tilesRemoveSemantics(String word);

  /// No description provided for @startMission.
  ///
  /// In en, this message translates to:
  /// **'Start the mission'**
  String get startMission;

  /// No description provided for @missionCue.
  ///
  /// In en, this message translates to:
  /// **'{name} says'**
  String missionCue(String name);

  /// No description provided for @missionWhatDoYouAnswer.
  ///
  /// In en, this message translates to:
  /// **'What do you answer?'**
  String get missionWhatDoYouAnswer;

  /// No description provided for @missionHowDoYouSay.
  ///
  /// In en, this message translates to:
  /// **'How do you say “{meaning}”?'**
  String missionHowDoYouSay(String meaning);

  /// No description provided for @missionWrong.
  ///
  /// In en, this message translates to:
  /// **'Not quite — think of what you practised.'**
  String get missionWrong;

  /// No description provided for @missionSayIt.
  ///
  /// In en, this message translates to:
  /// **'Say it out loud'**
  String get missionSayIt;

  /// No description provided for @missionRecapTitle.
  ///
  /// In en, this message translates to:
  /// **'What you used'**
  String get missionRecapTitle;

  /// No description provided for @missionComplete.
  ///
  /// In en, this message translates to:
  /// **'Complete the mission'**
  String get missionComplete;

  /// No description provided for @missionCompleted.
  ///
  /// In en, this message translates to:
  /// **'Mission completed!'**
  String get missionCompleted;

  /// No description provided for @missionCompletedNamed.
  ///
  /// In en, this message translates to:
  /// **'Mission completed, {name}!'**
  String missionCompletedNamed(String name);

  /// No description provided for @missionXpOnce.
  ///
  /// In en, this message translates to:
  /// **'XP for a mission counts once; this replay is practice.'**
  String get missionXpOnce;

  /// No description provided for @missionJoinReview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase joins your review} other{{count} phrases join your review}}'**
  String missionJoinReview(int count);

  /// No description provided for @missionBackToPath.
  ///
  /// In en, this message translates to:
  /// **'Back to the mission path'**
  String get missionBackToPath;

  /// No description provided for @missionNext.
  ///
  /// In en, this message translates to:
  /// **'Next mission'**
  String get missionNext;

  /// No description provided for @missionNotFound.
  ///
  /// In en, this message translates to:
  /// **'This mission is not part of your current course.'**
  String get missionNotFound;

  /// No description provided for @backHome.
  ///
  /// In en, this message translates to:
  /// **'Back home'**
  String get backHome;

  /// No description provided for @reviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get reviewTitle;

  /// No description provided for @reviewHowDoYouSay.
  ///
  /// In en, this message translates to:
  /// **'How do you say…'**
  String get reviewHowDoYouSay;

  /// No description provided for @reviewSayThenShow.
  ///
  /// In en, this message translates to:
  /// **'Say it out loud, then show the answer.'**
  String get reviewSayThenShow;

  /// No description provided for @reviewShowAnswer.
  ///
  /// In en, this message translates to:
  /// **'Show answer'**
  String get reviewShowAnswer;

  /// No description provided for @reviewAgain.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get reviewAgain;

  /// No description provided for @reviewHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get reviewHard;

  /// No description provided for @reviewGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get reviewGood;

  /// No description provided for @reviewEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get reviewEasy;

  /// No description provided for @reviewLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 left} other{{count} left}}'**
  String reviewLeft(int count);

  /// No description provided for @reviewAllDone.
  ///
  /// In en, this message translates to:
  /// **'All caught up for today.'**
  String get reviewAllDone;

  /// No description provided for @reviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Phrases you use in missions come back here, just before you would forget them.'**
  String get reviewEmpty;

  /// No description provided for @progressTitle.
  ///
  /// In en, this message translates to:
  /// **'Your progress'**
  String get progressTitle;

  /// No description provided for @xpLabel.
  ///
  /// In en, this message translates to:
  /// **'XP'**
  String get xpLabel;

  /// No description provided for @xpNote.
  ///
  /// In en, this message translates to:
  /// **'XP tracks how much you practise, not how well you speak.'**
  String get xpNote;

  /// No description provided for @streakTitle.
  ///
  /// In en, this message translates to:
  /// **'Streak'**
  String get streakTitle;

  /// No description provided for @thisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get thisWeek;

  /// No description provided for @missionsDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Missions completed'**
  String get missionsDoneTitle;

  /// No description provided for @countOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String countOfTotal(int done, int total);

  /// No description provided for @phrasesTitle.
  ///
  /// In en, this message translates to:
  /// **'Phrases'**
  String get phrasesTitle;

  /// No description provided for @phrasesMet.
  ///
  /// In en, this message translates to:
  /// **'Met in lessons'**
  String get phrasesMet;

  /// No description provided for @phrasesInReview.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get phrasesInReview;

  /// No description provided for @strengthLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get strengthLearning;

  /// No description provided for @strengthYoung.
  ///
  /// In en, this message translates to:
  /// **'Getting there'**
  String get strengthYoung;

  /// No description provided for @strengthSolid.
  ///
  /// In en, this message translates to:
  /// **'Solid'**
  String get strengthSolid;

  /// No description provided for @strengthNote.
  ///
  /// In en, this message translates to:
  /// **'From your review schedule — not a score of your speech.'**
  String get strengthNote;

  /// No description provided for @progressEmpty.
  ///
  /// In en, this message translates to:
  /// **'Start a mission to see your progress here.'**
  String get progressEmpty;

  /// No description provided for @freeTitle.
  ///
  /// In en, this message translates to:
  /// **'Free for every learner'**
  String get freeTitle;

  /// No description provided for @freeBody.
  ///
  /// In en, this message translates to:
  /// **'LangQuest has no paywalls, subscriptions, credits or usage meters.'**
  String get freeBody;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @yourCourses.
  ///
  /// In en, this message translates to:
  /// **'Your courses'**
  String get yourCourses;

  /// No description provided for @addCourse.
  ///
  /// In en, this message translates to:
  /// **'Add a course'**
  String get addCourse;

  /// No description provided for @removeCourse.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeCourse;

  /// No description provided for @removeCourseTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {course}?'**
  String removeCourseTitle(String course);

  /// No description provided for @reportAllClear.
  ///
  /// In en, this message translates to:
  /// **'Everything sounded clear: nothing to rework.'**
  String get reportAllClear;

  /// No description provided for @reportCardTitle.
  ///
  /// In en, this message translates to:
  /// **'Your pronunciation'**
  String get reportCardTitle;

  /// Shown instead of a pronunciation report or a call once the account’s AI use this month reached the monthly cap. Never show an amount or a count.
  ///
  /// In en, this message translates to:
  /// **'LangQuest’s AI is resting on your account until {date}. Everything else works as usual.'**
  String aiResting(DateTime date);

  /// No description provided for @reportFailed.
  ///
  /// In en, this message translates to:
  /// **'The report couldn’t be made just now. Your recordings are kept until you close the app.'**
  String get reportFailed;

  /// No description provided for @reportFirstTry.
  ///
  /// In en, this message translates to:
  /// **'First try: {band}'**
  String reportFirstTry(String band);

  /// No description provided for @reportListening.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{LangQuest’s AI is listening to your recording…} other{LangQuest’s AI is listening to your {count} recordings…}}'**
  String reportListening(int count);

  /// No description provided for @reportListeningNote.
  ///
  /// In en, this message translates to:
  /// **'It listens once, to the whole mission. You can carry on: the report will wait for you on the mission.'**
  String get reportListeningNote;

  /// No description provided for @reportNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'Nothing heard'**
  String get reportNoSpeech;

  /// No description provided for @reportNone.
  ///
  /// In en, this message translates to:
  /// **'No report for this mission yet. Say its lines out loud, and an AI will listen to them at the end.'**
  String get reportNone;

  /// No description provided for @reportNote.
  ///
  /// In en, this message translates to:
  /// **'An AI listened to your recordings together, once, at the end. Its scores are estimates, not measurements, and they aren’t counted in your progress.'**
  String get reportNote;

  /// No description provided for @reportPhraseSemantics.
  ///
  /// In en, this message translates to:
  /// **'{phrase}: {band}'**
  String reportPhraseSemantics(String phrase, String band);

  /// No description provided for @reportPhrases.
  ///
  /// In en, this message translates to:
  /// **'Phrase by phrase'**
  String get reportPhrases;

  /// No description provided for @reportPractise.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Rework this phrase} other{Rework these {count} phrases}}'**
  String reportPractise(int count);

  /// No description provided for @reportRedoIntro.
  ///
  /// In en, this message translates to:
  /// **'The phrases your report picked out. Listen, then say each one again.'**
  String get reportRedoIntro;

  /// No description provided for @reportRedoSayingTitle.
  ///
  /// In en, this message translates to:
  /// **'Rework · {mission}'**
  String reportRedoSayingTitle(String mission);

  /// No description provided for @reportRedoTitle.
  ///
  /// In en, this message translates to:
  /// **'Your second try'**
  String get reportRedoTitle;

  /// No description provided for @reportRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get reportRetry;

  /// No description provided for @reportSee.
  ///
  /// In en, this message translates to:
  /// **'See my report'**
  String get reportSee;

  /// No description provided for @reportSeeResult.
  ///
  /// In en, this message translates to:
  /// **'See how it went'**
  String get reportSeeResult;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation report'**
  String get reportTitle;

  /// No description provided for @reportToWork.
  ///
  /// In en, this message translates to:
  /// **'To work on'**
  String get reportToWork;

  /// No description provided for @reportWentWell.
  ///
  /// In en, this message translates to:
  /// **'What went well'**
  String get reportWentWell;

  /// No description provided for @removeCourseBody.
  ///
  /// In en, this message translates to:
  /// **'Its progress and reviews on this device are deleted. Your other courses are not touched.'**
  String get removeCourseBody;

  /// No description provided for @yourData.
  ///
  /// In en, this message translates to:
  /// **'Your data'**
  String get yourData;

  /// No description provided for @yourDataBody.
  ///
  /// In en, this message translates to:
  /// **'Everything is saved on this device only. There is no account in this version.'**
  String get yourDataBody;

  /// No description provided for @resetAll.
  ///
  /// In en, this message translates to:
  /// **'Reset all progress'**
  String get resetAll;

  /// No description provided for @resetAllTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset all progress?'**
  String get resetAllTitle;

  /// No description provided for @resetAllBody.
  ///
  /// In en, this message translates to:
  /// **'All courses, reviews, XP and calls on this device are deleted, along with your city in Balade à Moscou.'**
  String get resetAllBody;

  /// No description provided for @resetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get resetConfirm;

  /// No description provided for @activeCourse.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get activeCourse;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// No description provided for @catalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Courses'**
  String get catalogTitle;

  /// No description provided for @catalogSubtitle.
  ///
  /// In en, this message translates to:
  /// **'30 courses. Real dialects. Free.'**
  String get catalogSubtitle;

  /// No description provided for @catalogSearch.
  ///
  /// In en, this message translates to:
  /// **'Search languages and dialects'**
  String get catalogSearch;

  /// No description provided for @catalogVersions.
  ///
  /// In en, this message translates to:
  /// **'{count} versions'**
  String catalogVersions(int count);

  /// No description provided for @catalogChooseVersion.
  ///
  /// In en, this message translates to:
  /// **'Choose a version'**
  String get catalogChooseVersion;

  /// No description provided for @catalogDarija.
  ///
  /// In en, this message translates to:
  /// **'Moroccan (Darija)'**
  String get catalogDarija;

  /// No description provided for @catalogLevantine.
  ///
  /// In en, this message translates to:
  /// **'Eastern (Levantine)'**
  String get catalogLevantine;

  /// No description provided for @catalogReady.
  ///
  /// In en, this message translates to:
  /// **'Ready · draft'**
  String get catalogReady;

  /// No description provided for @catalogPlanned.
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get catalogPlanned;

  /// No description provided for @catalogEnrolled.
  ///
  /// In en, this message translates to:
  /// **'Enrolled'**
  String get catalogEnrolled;

  /// No description provided for @catalogNoResults.
  ///
  /// In en, this message translates to:
  /// **'No course matches “{query}”'**
  String catalogNoResults(String query);

  /// No description provided for @browseAllCourses.
  ///
  /// In en, this message translates to:
  /// **'Browse all 30 courses'**
  String get browseAllCourses;

  /// No description provided for @sceneCafe.
  ///
  /// In en, this message translates to:
  /// **'Café'**
  String get sceneCafe;

  /// No description provided for @sceneStreet.
  ///
  /// In en, this message translates to:
  /// **'Street'**
  String get sceneStreet;

  /// No description provided for @sceneAirport.
  ///
  /// In en, this message translates to:
  /// **'Airport'**
  String get sceneAirport;

  /// No description provided for @sceneMarket.
  ///
  /// In en, this message translates to:
  /// **'Market'**
  String get sceneMarket;

  /// No description provided for @sceneHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get sceneHome;

  /// No description provided for @sceneOffice.
  ///
  /// In en, this message translates to:
  /// **'Office'**
  String get sceneOffice;

  /// No description provided for @sceneTransit.
  ///
  /// In en, this message translates to:
  /// **'On the move'**
  String get sceneTransit;

  /// No description provided for @sceneRestaurant.
  ///
  /// In en, this message translates to:
  /// **'Restaurant'**
  String get sceneRestaurant;

  /// No description provided for @sceneGathering.
  ///
  /// In en, this message translates to:
  /// **'Rooftop'**
  String get sceneGathering;

  /// No description provided for @sceneStation.
  ///
  /// In en, this message translates to:
  /// **'Station'**
  String get sceneStation;

  /// No description provided for @scenePark.
  ///
  /// In en, this message translates to:
  /// **'Park'**
  String get scenePark;

  /// No description provided for @sceneClinic.
  ///
  /// In en, this message translates to:
  /// **'Clinic'**
  String get sceneClinic;

  /// No description provided for @accountTitle.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountTitle;

  /// No description provided for @accountPitch.
  ///
  /// In en, this message translates to:
  /// **'Save your courses and completed missions to an account, and pick up where you left off on another device or browser.'**
  String get accountPitch;

  /// No description provided for @accountDeviceOnly.
  ///
  /// In en, this message translates to:
  /// **'Practice XP and your review schedule stay on this device: the server counts XP only for missions with a spoken attempt it has assessed, and recordings made here never leave this device.'**
  String get accountDeviceOnly;

  /// No description provided for @accountEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get accountEmail;

  /// No description provided for @accountPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get accountPassword;

  /// No description provided for @accountSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get accountSignIn;

  /// No description provided for @accountCreate.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get accountCreate;

  /// No description provided for @accountMissingFields.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and a password.'**
  String get accountMissingFields;

  /// No description provided for @accountConfirmEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email: the link in it confirms the account and signs you in here.'**
  String get accountConfirmEmail;

  /// No description provided for @accountSignedInAs.
  ///
  /// In en, this message translates to:
  /// **'Signed in as {email}'**
  String accountSignedInAs(String email);

  /// No description provided for @accountSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving to your account…'**
  String get accountSaving;

  /// No description provided for @accountSaved.
  ///
  /// In en, this message translates to:
  /// **'Your courses and completed missions are saved to your account.'**
  String get accountSaved;

  /// No description provided for @accountSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach your account. Your progress is safe on this device and will be saved later.'**
  String get accountSyncFailed;

  /// No description provided for @accountTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get accountTryAgain;

  /// No description provided for @accountNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved to your account: {courses}. Another instruction language of the same course is already active there.'**
  String accountNotSaved(String courses);

  /// No description provided for @accountSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get accountSignOut;

  /// No description provided for @yourDataBodyAccount.
  ///
  /// In en, this message translates to:
  /// **'Your courses and completed missions are also kept in your account. Everything else — practice XP, reviews, settings — is saved on this device only.'**
  String get yourDataBodyAccount;

  /// No description provided for @yourDataBodySignedOut.
  ///
  /// In en, this message translates to:
  /// **'Everything is saved on this device only, unless you sign in above to keep your courses and completed missions in an account.'**
  String get yourDataBodySignedOut;

  /// No description provided for @accountExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the file. Please try again.'**
  String get accountExportFailed;

  /// No description provided for @accountExport.
  ///
  /// In en, this message translates to:
  /// **'Export my data'**
  String get accountExport;

  /// No description provided for @accountExported.
  ///
  /// In en, this message translates to:
  /// **'Saved {file}'**
  String accountExported(String file);

  /// No description provided for @accountDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get accountDelete;

  /// No description provided for @accountDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete your account?'**
  String get accountDeleteTitle;

  /// No description provided for @accountDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes your account and the courses and progress saved in it. It cannot be undone. The progress on this device stays until you reset it.'**
  String get accountDeleteBody;

  /// No description provided for @accountDeleteType.
  ///
  /// In en, this message translates to:
  /// **'Type {word} to confirm.'**
  String accountDeleteType(String word);

  /// No description provided for @accountDeleteWord.
  ///
  /// In en, this message translates to:
  /// **'DELETE'**
  String get accountDeleteWord;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account was deleted.'**
  String get accountDeleted;

  /// No description provided for @accountDeleteScheduled.
  ///
  /// In en, this message translates to:
  /// **'Your account will be deleted within 30 days. Sign in again to cancel.'**
  String get accountDeleteScheduled;

  /// No description provided for @recordYourself.
  ///
  /// In en, this message translates to:
  /// **'Record yourself'**
  String get recordYourself;

  /// No description provided for @recordStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get recordStop;

  /// No description provided for @recordStopSemantics.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get recordStopSemantics;

  /// No description provided for @recordingNow.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get recordingNow;

  /// No description provided for @recordMyVoice.
  ///
  /// In en, this message translates to:
  /// **'My voice'**
  String get recordMyVoice;

  /// No description provided for @recordMyVoiceSemantics.
  ///
  /// In en, this message translates to:
  /// **'Play your recording'**
  String get recordMyVoiceSemantics;

  /// No description provided for @recordStopPlayingSemantics.
  ///
  /// In en, this message translates to:
  /// **'Stop playing your recording'**
  String get recordStopPlayingSemantics;

  /// No description provided for @recordAgain.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get recordAgain;

  /// No description provided for @recordAgainSemantics.
  ///
  /// In en, this message translates to:
  /// **'Record again'**
  String get recordAgainSemantics;

  /// No description provided for @recordTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get recordTryAgain;

  /// No description provided for @recordStaysOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Your recording stays on this device.'**
  String get recordStaysOnDevice;

  /// No description provided for @recordCompare.
  ///
  /// In en, this message translates to:
  /// **'Compare: {listen}, then {mine}.'**
  String recordCompare(String listen, String mine);

  /// No description provided for @recordSilent.
  ///
  /// In en, this message translates to:
  /// **'I didn’t hear anything. Check your microphone and try again.'**
  String get recordSilent;

  /// No description provided for @recordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Too short. Hold the mic and speak as soon as it turns red.'**
  String get recordTooShort;

  /// No description provided for @recordInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Recording interrupted. Nothing was sent.'**
  String get recordInterrupted;

  /// No description provided for @recordResend.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get recordResend;

  /// No description provided for @recordFinishing.
  ///
  /// In en, this message translates to:
  /// **'Finishing recording…'**
  String get recordFinishing;

  /// No description provided for @recordBlockedApp.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access for LangQuest, then try again.'**
  String get recordBlockedApp;

  /// No description provided for @recordBlocked.
  ///
  /// In en, this message translates to:
  /// **'The microphone is blocked. Allow it for this site, then try again.'**
  String get recordBlocked;

  /// No description provided for @recordNoMicrophone.
  ///
  /// In en, this message translates to:
  /// **'No microphone found.'**
  String get recordNoMicrophone;

  /// No description provided for @recordFailed.
  ///
  /// In en, this message translates to:
  /// **'Recording didn’t work.'**
  String get recordFailed;

  /// No description provided for @recordReplayFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t play your recording. Try listening again or record a new take.'**
  String get recordReplayFailed;

  /// No description provided for @display.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get display;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get themeDevice;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @textSizeBody.
  ///
  /// In en, this message translates to:
  /// **'On top of your device\'s text size.'**
  String get textSizeBody;

  /// No description provided for @reduceMotion.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get reduceMotion;

  /// No description provided for @reduceMotionBody.
  ///
  /// In en, this message translates to:
  /// **'Scenes, Melo and page changes stay still.'**
  String get reduceMotionBody;

  /// No description provided for @reduceMotionDevice.
  ///
  /// In en, this message translates to:
  /// **'On in your device\'s settings.'**
  String get reduceMotionDevice;

  /// No description provided for @showMascot.
  ///
  /// In en, this message translates to:
  /// **'Show Melo, the mascot'**
  String get showMascot;

  /// No description provided for @showMascotBody.
  ///
  /// In en, this message translates to:
  /// **'Melo cheers you on; hiding it hides nothing else.'**
  String get showMascotBody;

  /// No description provided for @textSmaller.
  ///
  /// In en, this message translates to:
  /// **'Smaller text'**
  String get textSmaller;

  /// No description provided for @textLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger text'**
  String get textLarger;

  /// No description provided for @textSizeValue.
  ///
  /// In en, this message translates to:
  /// **'Text size {percent}'**
  String textSizeValue(String percent);

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @enterEmailFirst.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address first.'**
  String get enterEmailFirst;

  /// No description provided for @passwordResetSent.
  ///
  /// In en, this message translates to:
  /// **'If an account uses this address, an email with a link to choose a new password is on its way.'**
  String get passwordResetSent;

  /// No description provided for @emailConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Email confirmed. You\'re signed in.'**
  String get emailConfirmed;

  /// No description provided for @emailLinkFailedApp.
  ///
  /// In en, this message translates to:
  /// **'This link may have expired or already been used. Request a new link and open it on the same device.'**
  String get emailLinkFailedApp;

  /// No description provided for @emailLinkFailed.
  ///
  /// In en, this message translates to:
  /// **'This email link can\'t be used: it may have expired, been used already, or been opened in another browser than the one that asked for it. Ask for a new one in Settings.'**
  String get emailLinkFailed;

  /// No description provided for @newPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a new password'**
  String get newPasswordTitle;

  /// No description provided for @newPasswordBody.
  ///
  /// In en, this message translates to:
  /// **'You opened a password reset link for {email}.'**
  String newPasswordBody(String email);

  /// No description provided for @newPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPasswordLabel;

  /// No description provided for @newPasswordSave.
  ///
  /// In en, this message translates to:
  /// **'Save password'**
  String get newPasswordSave;

  /// No description provided for @newPasswordFailed.
  ///
  /// In en, this message translates to:
  /// **'The password could not be saved. Try again.'**
  String get newPasswordFailed;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Your password was changed.'**
  String get passwordChanged;

  /// No description provided for @practiseSayingEntry.
  ///
  /// In en, this message translates to:
  /// **'Practise saying the phrases'**
  String get practiseSayingEntry;

  /// No description provided for @practiseSayingTitle.
  ///
  /// In en, this message translates to:
  /// **'Practise saying · {mission}'**
  String practiseSayingTitle(String mission);

  /// No description provided for @practiseSayingNote.
  ///
  /// In en, this message translates to:
  /// **'Listen, record yourself, then compare. There is no score: a number needs a speech assessor this course does not have.'**
  String get practiseSayingNote;

  /// No description provided for @practiseSayingDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get practiseSayingDone;

  /// No description provided for @previousPhrase.
  ///
  /// In en, this message translates to:
  /// **'Previous phrase'**
  String get previousPhrase;

  /// No description provided for @warmupTitle.
  ///
  /// In en, this message translates to:
  /// **'Try your first phrase'**
  String get warmupTitle;

  /// No description provided for @warmupBody.
  ///
  /// In en, this message translates to:
  /// **'Listen, then say it out loud. Nothing is scored here.'**
  String get warmupBody;

  /// No description provided for @warmupContinue.
  ///
  /// In en, this message translates to:
  /// **'Start learning'**
  String get warmupContinue;

  /// No description provided for @warmupBodyNoVoice.
  ///
  /// In en, this message translates to:
  /// **'Say it out loud. Nothing is scored here.'**
  String get warmupBodyNoVoice;

  /// No description provided for @recordChecked.
  ///
  /// In en, this message translates to:
  /// **'LangQuest checks what you said; the recording isn’t kept.'**
  String get recordChecked;

  /// No description provided for @recordCheckedKept.
  ///
  /// In en, this message translates to:
  /// **'LangQuest checks what you said; recordings are kept as your privacy settings allow.'**
  String get recordCheckedKept;

  /// No description provided for @recordChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking what you said…'**
  String get recordChecking;

  /// No description provided for @recordCheckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t check this take.'**
  String get recordCheckFailed;

  /// No description provided for @verdictUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Understood!'**
  String get verdictUnderstood;

  /// No description provided for @verdictNotQuite.
  ///
  /// In en, this message translates to:
  /// **'Not quite'**
  String get verdictNotQuite;

  /// No description provided for @verdictNotQuiteHint.
  ///
  /// In en, this message translates to:
  /// **'Listen to the model, then try again.'**
  String get verdictNotQuiteHint;

  /// No description provided for @verdictUnsure.
  ///
  /// In en, this message translates to:
  /// **'I couldn’t make that out'**
  String get verdictUnsure;

  /// No description provided for @verdictUnsureHint.
  ///
  /// In en, this message translates to:
  /// **'Try again, a little closer to the microphone.'**
  String get verdictUnsureHint;

  /// No description provided for @verdictHeard.
  ///
  /// In en, this message translates to:
  /// **'I heard: “{heard}”'**
  String verdictHeard(String heard);

  /// No description provided for @missionSpokenSummary.
  ///
  /// In en, this message translates to:
  /// **'Understood out loud: {understood} of {checked}'**
  String missionSpokenSummary(int understood, int checked);

  /// No description provided for @practiseSayingNoteChecked.
  ///
  /// In en, this message translates to:
  /// **'Listen, record yourself: LangQuest tells you whether what you said came across, and Pronunciation (AI) estimates how it sounded, word by word.'**
  String get practiseSayingNoteChecked;

  /// No description provided for @callIntroTitle.
  ///
  /// In en, this message translates to:
  /// **'Practise it in a real conversation'**
  String get callIntroTitle;

  /// No description provided for @callIntroBody.
  ///
  /// In en, this message translates to:
  /// **'Someone from this mission picks up and talks with you in the language you’re learning. Answer out loud, or type. When you hang up, LangQuest tells you how it went.'**
  String get callIntroBody;

  /// No description provided for @callIntroBodyText.
  ///
  /// In en, this message translates to:
  /// **'Someone from this mission chats with you in the language you’re learning. When you end the chat, LangQuest tells you how it went.'**
  String get callIntroBodyText;

  /// No description provided for @callIntroNote.
  ///
  /// In en, this message translates to:
  /// **'Uses LangQuest’s AI. Your recordings aren’t kept.'**
  String get callIntroNote;

  /// No description provided for @callIntroNoteKept.
  ///
  /// In en, this message translates to:
  /// **'Uses LangQuest’s AI. Recordings are kept as your privacy settings allow.'**
  String get callIntroNoteKept;

  /// No description provided for @callStart.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get callStart;

  /// No description provided for @callStartText.
  ///
  /// In en, this message translates to:
  /// **'Start the chat'**
  String get callStartText;

  /// No description provided for @callCalling.
  ///
  /// In en, this message translates to:
  /// **'Calling…'**
  String get callCalling;

  /// No description provided for @callFailedUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Live calls aren’t available for this course yet.'**
  String get callFailedUnavailable;

  /// No description provided for @callFailedNetwork.
  ///
  /// In en, this message translates to:
  /// **'The call didn’t go through. Check your connection and try again.'**
  String get callFailedNetwork;

  /// No description provided for @callFailedEnded.
  ///
  /// In en, this message translates to:
  /// **'This call has ended.'**
  String get callFailedEnded;

  /// No description provided for @callTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get callTryAgain;

  /// No description provided for @callSpeaking.
  ///
  /// In en, this message translates to:
  /// **'{name} is speaking'**
  String callSpeaking(String name);

  /// No description provided for @callThinking.
  ///
  /// In en, this message translates to:
  /// **'{name} is thinking…'**
  String callThinking(String name);

  /// No description provided for @callListening.
  ///
  /// In en, this message translates to:
  /// **'Listening to you…'**
  String get callListening;

  /// No description provided for @callYourTurnVoice.
  ///
  /// In en, this message translates to:
  /// **'Your turn: tap the microphone and answer'**
  String get callYourTurnVoice;

  /// No description provided for @callYourTurnText.
  ///
  /// In en, this message translates to:
  /// **'Your turn: type your answer'**
  String get callYourTurnText;

  /// No description provided for @callTalk.
  ///
  /// In en, this message translates to:
  /// **'Talk'**
  String get callTalk;

  /// No description provided for @callSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get callSend;

  /// No description provided for @callCancelTake.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get callCancelTake;

  /// No description provided for @callType.
  ///
  /// In en, this message translates to:
  /// **'Type instead'**
  String get callType;

  /// No description provided for @callTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Write your answer…'**
  String get callTypeHint;

  /// No description provided for @callHangUp.
  ///
  /// In en, this message translates to:
  /// **'Hang up'**
  String get callHangUp;

  /// No description provided for @callEndChat.
  ///
  /// In en, this message translates to:
  /// **'End the chat'**
  String get callEndChat;

  /// No description provided for @callHint.
  ///
  /// In en, this message translates to:
  /// **'Hint'**
  String get callHint;

  /// No description provided for @callRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get callRepeat;

  /// No description provided for @callSlower.
  ///
  /// In en, this message translates to:
  /// **'Slower'**
  String get callSlower;

  /// No description provided for @callTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get callTranslate;

  /// No description provided for @callGoals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get callGoals;

  /// No description provided for @callGoalDone.
  ///
  /// In en, this message translates to:
  /// **'{goal}: done'**
  String callGoalDone(String goal);

  /// No description provided for @callGoalProbably.
  ///
  /// In en, this message translates to:
  /// **'{goal}: probably done'**
  String callGoalProbably(String goal);

  /// No description provided for @callGoalNotYet.
  ///
  /// In en, this message translates to:
  /// **'{goal}: not yet'**
  String callGoalNotYet(String goal);

  /// No description provided for @callNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'I didn’t hear anything. Try again, a little closer to the microphone.'**
  String get callNoSpeech;

  /// No description provided for @callTurnFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn’t go through. Try again.'**
  String get callTurnFailed;

  /// No description provided for @callSaidGoodbye.
  ///
  /// In en, this message translates to:
  /// **'{name} said goodbye. Hang up to see how it went.'**
  String callSaidGoodbye(String name);

  /// No description provided for @callEnding.
  ///
  /// In en, this message translates to:
  /// **'Hanging up… LangQuest is looking at how it went.'**
  String get callEnding;

  /// No description provided for @callEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Call ended'**
  String get callEndedTitle;

  /// No description provided for @callChatEndedTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat ended'**
  String get callChatEndedTitle;

  /// No description provided for @callGoalsMet.
  ///
  /// In en, this message translates to:
  /// **'Goals met: {met} of {total}'**
  String callGoalsMet(int met, int total);

  /// No description provided for @callNextTime.
  ///
  /// In en, this message translates to:
  /// **'Next time, try'**
  String get callNextTime;

  /// No description provided for @callYouSaid.
  ///
  /// In en, this message translates to:
  /// **'You said: “{text}”'**
  String callYouSaid(String text);

  /// No description provided for @callNotEvaluated.
  ///
  /// In en, this message translates to:
  /// **'LangQuest couldn’t evaluate this call, so nothing was counted.'**
  String get callNotEvaluated;

  /// No description provided for @callAgain.
  ///
  /// In en, this message translates to:
  /// **'Call again'**
  String get callAgain;

  /// No description provided for @callYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get callYou;

  /// No description provided for @callReplayLine.
  ///
  /// In en, this message translates to:
  /// **'Play this line again'**
  String get callReplayLine;

  /// No description provided for @callHeardYou.
  ///
  /// In en, this message translates to:
  /// **'Hearing you…'**
  String get callHeardYou;

  /// No description provided for @pathTalkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A live call: use what you learned, out loud'**
  String get pathTalkSubtitle;

  /// No description provided for @pathTalkSubtitleText.
  ///
  /// In en, this message translates to:
  /// **'A live chat: use what you learned'**
  String get pathTalkSubtitleText;

  /// No description provided for @missionTryLiveCall.
  ///
  /// In en, this message translates to:
  /// **'Try it in a live call'**
  String get missionTryLiveCall;

  /// No description provided for @courseIncludesLiveCalls.
  ///
  /// In en, this message translates to:
  /// **'Live calls with {count, plural, =1{the course’s AI character} other{{count} AI characters}}, by voice or in writing (with a free account)'**
  String courseIncludesLiveCalls(int count);

  /// No description provided for @courseIncludesSpokenCheck.
  ///
  /// In en, this message translates to:
  /// **'Your spoken answers checked: LangQuest tells you whether you were understood, and an AI estimates your pronunciation word by word (with a free account)'**
  String get courseIncludesSpokenCheck;

  /// No description provided for @courseMissingPronunciationScore.
  ///
  /// In en, this message translates to:
  /// **'A measured pronunciation score: the AI’s feedback is an estimate, not an acoustic measurement'**
  String get courseMissingPronunciationScore;

  /// No description provided for @courseLimitedForDialect.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition and AI voices are still limited for this dialect (not yet reviewed by native speakers)'**
  String get courseLimitedForDialect;

  /// No description provided for @listenAiVoiceSemantics.
  ///
  /// In en, this message translates to:
  /// **'Listen (AI voice)'**
  String get listenAiVoiceSemantics;

  /// No description provided for @listenSlowlyAiVoiceSemantics.
  ///
  /// In en, this message translates to:
  /// **'Listen slowly (AI voice)'**
  String get listenSlowlyAiVoiceSemantics;

  /// No description provided for @tabAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get tabAudio;

  /// No description provided for @audioLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio lessons'**
  String get audioLibraryTitle;

  /// No description provided for @audioLibraryBody.
  ///
  /// In en, this message translates to:
  /// **'Listen, repeat and recall the phrases from each mission.'**
  String get audioLibraryBody;

  /// No description provided for @audioReadByAi.
  ///
  /// In en, this message translates to:
  /// **'Read by an AI voice'**
  String get audioReadByAi;

  /// No description provided for @audioReadByDevice.
  ///
  /// In en, this message translates to:
  /// **'Read by your device’s voice'**
  String get audioReadByDevice;

  /// No description provided for @audioLessonMeta.
  ///
  /// In en, this message translates to:
  /// **'{phrases, plural, =1{1 phrase} other{{phrases} phrases}} · about {minutes} min'**
  String audioLessonMeta(int phrases, int minutes);

  /// No description provided for @audioListened.
  ///
  /// In en, this message translates to:
  /// **'Listened'**
  String get audioListened;

  /// No description provided for @audioLessonLabel.
  ///
  /// In en, this message translates to:
  /// **'Audio lesson'**
  String get audioLessonLabel;

  /// No description provided for @audioIntro.
  ///
  /// In en, this message translates to:
  /// **'{mission}. Listen to the conversation.'**
  String audioIntro(String mission);

  /// No description provided for @audioPhrasesIntro.
  ///
  /// In en, this message translates to:
  /// **'Now phrase by phrase. Listen, then say it out loud.'**
  String get audioPhrasesIntro;

  /// No description provided for @audioOutro.
  ///
  /// In en, this message translates to:
  /// **'That’s the end of the lesson. Well done!'**
  String get audioOutro;

  /// No description provided for @audioSectionConversation.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get audioSectionConversation;

  /// No description provided for @audioSectionPhrases.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get audioSectionPhrases;

  /// No description provided for @audioYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn: say it'**
  String get audioYourTurn;

  /// No description provided for @audioPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get audioPlay;

  /// No description provided for @audioPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get audioPause;

  /// No description provided for @audioNextLine.
  ///
  /// In en, this message translates to:
  /// **'Next line'**
  String get audioNextLine;

  /// No description provided for @audioPreviousLine.
  ///
  /// In en, this message translates to:
  /// **'Previous line'**
  String get audioPreviousLine;

  /// No description provided for @audioSlowly.
  ///
  /// In en, this message translates to:
  /// **'Slowly'**
  String get audioSlowly;

  /// No description provided for @audioTurns.
  ///
  /// In en, this message translates to:
  /// **'Time to repeat'**
  String get audioTurns;

  /// No description provided for @audioFinished.
  ///
  /// In en, this message translates to:
  /// **'Lesson finished'**
  String get audioFinished;

  /// No description provided for @audioPlayAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get audioPlayAgain;

  /// No description provided for @audioYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get audioYou;

  /// No description provided for @courseIncludesAudioLessons.
  ///
  /// In en, this message translates to:
  /// **'Audio lessons read by {voice}'**
  String courseIncludesAudioLessons(String voice);

  /// No description provided for @courseVoiceAi.
  ///
  /// In en, this message translates to:
  /// **'an AI voice'**
  String get courseVoiceAi;

  /// No description provided for @courseIncludesAiClips.
  ///
  /// In en, this message translates to:
  /// **'AI-voiced phrase clips'**
  String get courseIncludesAiClips;

  /// No description provided for @courseVoiceWithAccount.
  ///
  /// In en, this message translates to:
  /// **'AI-voiced clips for supported missions with a free account'**
  String get courseVoiceWithAccount;

  /// No description provided for @courseMissingLineAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio for the course phrases'**
  String get courseMissingLineAudio;

  /// No description provided for @courseVoiceDevice.
  ///
  /// In en, this message translates to:
  /// **'your device’s voice'**
  String get courseVoiceDevice;

  /// No description provided for @courseMissingAudioRecorded.
  ///
  /// In en, this message translates to:
  /// **'Audio recorded by native speakers'**
  String get courseMissingAudioRecorded;

  /// No description provided for @courseIncludesAiVoiceDialect.
  ///
  /// In en, this message translates to:
  /// **'An AI voice for this dialect (with a free account)'**
  String get courseIncludesAiVoiceDialect;

  /// No description provided for @tabSpeak.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get tabSpeak;

  /// No description provided for @speakTitle.
  ///
  /// In en, this message translates to:
  /// **'Talk with the locals'**
  String get speakTitle;

  /// No description provided for @speakBody.
  ///
  /// In en, this message translates to:
  /// **'Free conversations with the course’s characters, by voice or in writing. Use what you’ve learned; ask for a hint whenever you need one.'**
  String get speakBody;

  /// No description provided for @speakNoCharacters.
  ///
  /// In en, this message translates to:
  /// **'No characters are published for this course yet.'**
  String get speakNoCharacters;

  /// No description provided for @speakCall.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String speakCall(String name);

  /// No description provided for @callFreeTitle.
  ///
  /// In en, this message translates to:
  /// **'Call {name}'**
  String callFreeTitle(String name);

  /// No description provided for @callFreeBody.
  ///
  /// In en, this message translates to:
  /// **'A free conversation, in the language you’re learning, about everyday things. Answer out loud, or type. When you hang up, LangQuest tells you how it went.'**
  String get callFreeBody;

  /// No description provided for @callFreeBodyText.
  ///
  /// In en, this message translates to:
  /// **'A free chat, in the language you’re learning, about everyday things. When you end it, LangQuest tells you how it went.'**
  String get callFreeBodyText;

  /// No description provided for @missionAnswerOutLoud.
  ///
  /// In en, this message translates to:
  /// **'Answer out loud'**
  String get missionAnswerOutLoud;

  /// No description provided for @missionAnswerOutLoudHint.
  ///
  /// In en, this message translates to:
  /// **'Say your reply: LangQuest checks it. Or choose it above.'**
  String get missionAnswerOutLoudHint;

  /// No description provided for @missionAnsweredOutLoud.
  ///
  /// In en, this message translates to:
  /// **'Answered out loud'**
  String get missionAnsweredOutLoud;

  /// No description provided for @reviewSayItChecked.
  ///
  /// In en, this message translates to:
  /// **'Say it out loud: LangQuest checks it, then shows the answer. Or show it yourself.'**
  String get reviewSayItChecked;

  /// No description provided for @reviewSuggested.
  ///
  /// In en, this message translates to:
  /// **'suggested'**
  String get reviewSuggested;

  /// No description provided for @progressSpeakingTitle.
  ///
  /// In en, this message translates to:
  /// **'Out loud'**
  String get progressSpeakingTitle;

  /// No description provided for @progressUnderstood.
  ///
  /// In en, this message translates to:
  /// **'Takes understood (checked by LangQuest)'**
  String get progressUnderstood;

  /// No description provided for @progressCalls.
  ///
  /// In en, this message translates to:
  /// **'Live calls'**
  String get progressCalls;

  /// No description provided for @progressCallsValue.
  ///
  /// In en, this message translates to:
  /// **'{calls} · {minutes} min'**
  String progressCallsValue(int calls, int minutes);

  /// No description provided for @progressLessons.
  ///
  /// In en, this message translates to:
  /// **'Audio lessons heard to the end'**
  String get progressLessons;

  /// No description provided for @progressCanDoTitle.
  ///
  /// In en, this message translates to:
  /// **'What you can do'**
  String get progressCanDoTitle;

  /// No description provided for @progressCanDoNote.
  ///
  /// In en, this message translates to:
  /// **'Measured by LangQuest from your spoken answers, missions and live calls.'**
  String get progressCanDoNote;

  /// No description provided for @progressCanDoEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing measured yet. Answer out loud in a mission or call a character: what you can do appears here.'**
  String get progressCanDoEmpty;

  /// No description provided for @progressCanDoFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load what you can do.'**
  String get progressCanDoFailed;

  /// No description provided for @masteryEmerging.
  ///
  /// In en, this message translates to:
  /// **'Emerging'**
  String get masteryEmerging;

  /// No description provided for @masteryPracticed.
  ///
  /// In en, this message translates to:
  /// **'Practised'**
  String get masteryPracticed;

  /// No description provided for @masteryIndependent.
  ///
  /// In en, this message translates to:
  /// **'Independent'**
  String get masteryIndependent;

  /// No description provided for @masteryDurable.
  ///
  /// In en, this message translates to:
  /// **'Durable'**
  String get masteryDurable;

  /// No description provided for @masteryHintEmerging.
  ///
  /// In en, this message translates to:
  /// **'You have tried it with help.'**
  String get masteryHintEmerging;

  /// No description provided for @masteryHintPracticed.
  ///
  /// In en, this message translates to:
  /// **'You can do it with occasional hints.'**
  String get masteryHintPracticed;

  /// No description provided for @masteryHintIndependent.
  ///
  /// In en, this message translates to:
  /// **'You did it on your own in conversation.'**
  String get masteryHintIndependent;

  /// No description provided for @masteryHintDurable.
  ///
  /// In en, this message translates to:
  /// **'You have done it on your own several times, over weeks.'**
  String get masteryHintDurable;

  /// No description provided for @progressEvidenceCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 observation} other{{count} observations}}'**
  String progressEvidenceCount(int count);

  /// No description provided for @progressSkillLabel.
  ///
  /// In en, this message translates to:
  /// **'{skill}: {level}, step {step} of 4, {evidence}'**
  String progressSkillLabel(String skill, String level, int step, String evidence);

  /// No description provided for @progressHowMeasured.
  ///
  /// In en, this message translates to:
  /// **'How this is measured'**
  String get progressHowMeasured;

  /// No description provided for @progressHowMeasuredNote.
  ///
  /// In en, this message translates to:
  /// **'Each level rests on what LangQuest observed, and on how often and how recently. Fewer observations means less certainty. CEFR bands (A1, A2…) describe the skill, not your level: this is not a certificate.'**
  String get progressHowMeasuredNote;

  /// No description provided for @callNothingSaid.
  ///
  /// In en, this message translates to:
  /// **'You hung up before answering, so there was nothing to evaluate. Call again when you’re ready.'**
  String get callNothingSaid;

  /// No description provided for @callPhrasesTitle.
  ///
  /// In en, this message translates to:
  /// **'Phrases you might need'**
  String get callPhrasesTitle;

  /// No description provided for @callPhrases.
  ///
  /// In en, this message translates to:
  /// **'Phrases'**
  String get callPhrases;

  /// No description provided for @speakRecentCalls.
  ///
  /// In en, this message translates to:
  /// **'Recent calls'**
  String get speakRecentCalls;

  /// No description provided for @speakRecordLabel.
  ///
  /// In en, this message translates to:
  /// **'Call with {name}, {date}, {duration}'**
  String speakRecordLabel(String name, String date, String duration);

  /// No description provided for @speakRecordCorrections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 correction} other{{count} corrections}}'**
  String speakRecordCorrections(int count);

  /// No description provided for @callRecordConversation.
  ///
  /// In en, this message translates to:
  /// **'The conversation'**
  String get callRecordConversation;

  /// No description provided for @callRecordYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get callRecordYou;

  /// No description provided for @callRecordKept.
  ///
  /// In en, this message translates to:
  /// **'Kept on this device only. “Reset all progress” deletes it.'**
  String get callRecordKept;

  /// No description provided for @callRecordDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete this call'**
  String get callRecordDelete;

  /// No description provided for @callRecordDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this call?'**
  String get callRecordDeleteTitle;

  /// No description provided for @callRecordDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its transcript and corrections are deleted from this device.'**
  String get callRecordDeleteBody;

  /// No description provided for @callRecordDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get callRecordDeleteConfirm;

  /// No description provided for @callRecordMissing.
  ///
  /// In en, this message translates to:
  /// **'This call is no longer on this device.'**
  String get callRecordMissing;

  /// No description provided for @pathTalkLocked.
  ///
  /// In en, this message translates to:
  /// **'A live call with {name}: with a free account'**
  String pathTalkLocked(String name);

  /// No description provided for @pathTalkLockedNoName.
  ///
  /// In en, this message translates to:
  /// **'A live call: with a free account'**
  String get pathTalkLockedNoName;

  /// No description provided for @missionLiveCallAccount.
  ///
  /// In en, this message translates to:
  /// **'Practise it in a live call (free account)'**
  String get missionLiveCallAccount;

  /// No description provided for @callExplain.
  ///
  /// In en, this message translates to:
  /// **'Explain'**
  String get callExplain;

  /// No description provided for @callExample.
  ///
  /// In en, this message translates to:
  /// **'Example'**
  String get callExample;

  /// No description provided for @callExplanation.
  ///
  /// In en, this message translates to:
  /// **'Explanation'**
  String get callExplanation;

  /// No description provided for @micHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'How to allow the microphone'**
  String get micHelpTitle;

  /// No description provided for @micHelpAppIos.
  ///
  /// In en, this message translates to:
  /// **'Open Settings › Privacy & Security › Microphone. Turn on LangQuest, then hold the microphone again.'**
  String get micHelpAppIos;

  /// No description provided for @micHelpIos.
  ///
  /// In en, this message translates to:
  /// **'On iPhone or iPad (Safari): tap “aA” at the left of the address bar, then Website Settings › Microphone › Allow. If Safari never asks: iPhone Settings › Safari › Microphone › Ask. Then tap Record again.'**
  String get micHelpIos;

  /// No description provided for @micHelpAppAndroid.
  ///
  /// In en, this message translates to:
  /// **'Open Settings › Apps › LangQuest › Permissions › Microphone. Choose Allow only while using the app, then try again.'**
  String get micHelpAppAndroid;

  /// No description provided for @micHelpAndroid.
  ///
  /// In en, this message translates to:
  /// **'On Android (Chrome): tap the icon at the left of the address (padlock or sliders), then Permissions › Microphone › Allow. Then tap Record again.'**
  String get micHelpAndroid;

  /// No description provided for @micHelpDesktop.
  ///
  /// In en, this message translates to:
  /// **'On a computer: click the icon at the left of the address (padlock or sliders), set Microphone to Allow, then try again.'**
  String get micHelpDesktop;

  /// No description provided for @callMicBlocked.
  ///
  /// In en, this message translates to:
  /// **'The microphone is blocked, so you can write your answers. Allow it to speak.'**
  String get callMicBlocked;

  /// No description provided for @pronunciationScore.
  ///
  /// In en, this message translates to:
  /// **'{score}/100'**
  String pronunciationScore(int score);

  /// No description provided for @pronunciationNativeLike.
  ///
  /// In en, this message translates to:
  /// **'Native-like'**
  String get pronunciationNativeLike;

  /// No description provided for @pronunciationClearAccent.
  ///
  /// In en, this message translates to:
  /// **'Clear, with an accent'**
  String get pronunciationClearAccent;

  /// No description provided for @pronunciationHard.
  ///
  /// In en, this message translates to:
  /// **'Hard to understand'**
  String get pronunciationHard;

  /// No description provided for @pronunciationOffTarget.
  ///
  /// In en, this message translates to:
  /// **'That wasn’t the phrase'**
  String get pronunciationOffTarget;

  /// No description provided for @pronunciationNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'I didn’t hear anything. Check your microphone and try again.'**
  String get pronunciationNoSpeech;

  /// No description provided for @pronunciationWordGood.
  ///
  /// In en, this message translates to:
  /// **'good'**
  String get pronunciationWordGood;

  /// No description provided for @pronunciationWordUnclear.
  ///
  /// In en, this message translates to:
  /// **'unclear'**
  String get pronunciationWordUnclear;

  /// No description provided for @pronunciationWordToWork.
  ///
  /// In en, this message translates to:
  /// **'to work on'**
  String get pronunciationWordToWork;

  /// No description provided for @pronunciationWordMissing.
  ///
  /// In en, this message translates to:
  /// **'missing'**
  String get pronunciationWordMissing;

  /// No description provided for @pronunciationWordLabel.
  ///
  /// In en, this message translates to:
  /// **'{word}: {status}'**
  String pronunciationWordLabel(String word, String status);

  /// No description provided for @pronunciationSounds.
  ///
  /// In en, this message translates to:
  /// **'Heard /{heard}/ · expected /{expected}/'**
  String pronunciationSounds(String heard, String expected);

  /// No description provided for @pronunciationNote.
  ///
  /// In en, this message translates to:
  /// **'An AI’s estimate from listening to your take, not a measurement. It isn’t counted in your progress.'**
  String get pronunciationNote;

  /// No description provided for @readAloud.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get readAloud;

  /// No description provided for @readAloudSetting.
  ///
  /// In en, this message translates to:
  /// **'Read exercises aloud'**
  String get readAloudSetting;

  /// No description provided for @readAloudSettingBody.
  ///
  /// In en, this message translates to:
  /// **'As each exercise appears: its context and question in your language, read by a natural AI voice, then the phrase in the course\'s voice.'**
  String get readAloudSettingBody;

  /// No description provided for @soundEffectsSetting.
  ///
  /// In en, this message translates to:
  /// **'Sound effects'**
  String get soundEffectsSetting;

  /// No description provided for @soundEffectsSettingBody.
  ///
  /// In en, this message translates to:
  /// **'Short sounds when you answer, match cards or finish a mission. Never while you record.'**
  String get soundEffectsSettingBody;

  /// No description provided for @placeSoundsSetting.
  ///
  /// In en, this message translates to:
  /// **'Sound of the place'**
  String get placeSoundsSetting;

  /// No description provided for @placeSoundsSettingBody.
  ///
  /// In en, this message translates to:
  /// **'The quiet sound of each place during a conversation: a café, a street, a station. Softer while someone speaks, and never while you record.'**
  String get placeSoundsSettingBody;

  /// No description provided for @placeSoundsMute.
  ///
  /// In en, this message translates to:
  /// **'Turn off the sound of the place'**
  String get placeSoundsMute;

  /// No description provided for @placeSoundsUnmute.
  ///
  /// In en, this message translates to:
  /// **'Turn on the sound of the place'**
  String get placeSoundsUnmute;

  /// No description provided for @realExamplesButton.
  ///
  /// In en, this message translates to:
  /// **'Real examples'**
  String get realExamplesButton;

  /// No description provided for @realExamplesButtonSemantics.
  ///
  /// In en, this message translates to:
  /// **'Real examples of this phrase, from Tatoeba'**
  String get realExamplesButtonSemantics;

  /// No description provided for @realExamplesTitle.
  ///
  /// In en, this message translates to:
  /// **'Real examples'**
  String get realExamplesTitle;

  /// No description provided for @realExamplesIntro.
  ///
  /// In en, this message translates to:
  /// **'Sentences written by Tatoeba contributors that use “{phrase}”.'**
  String realExamplesIntro(String phrase);

  /// No description provided for @realExamplesAttested.
  ///
  /// In en, this message translates to:
  /// **'“{phrase}” is itself a Tatoeba sentence: people really say it this way.'**
  String realExamplesAttested(String phrase);

  /// No description provided for @realExamplesRecording.
  ///
  /// In en, this message translates to:
  /// **'Native recording'**
  String get realExamplesRecording;

  /// No description provided for @realExamplesRecordingSemantics.
  ///
  /// In en, this message translates to:
  /// **'Play a native speaker’s recording'**
  String get realExamplesRecordingSemantics;

  /// No description provided for @realExamplesBy.
  ///
  /// In en, this message translates to:
  /// **'Tatoeba #{id} by {author}'**
  String realExamplesBy(String id, String author);

  /// No description provided for @realExamplesById.
  ///
  /// In en, this message translates to:
  /// **'Tatoeba #{id}'**
  String realExamplesById(String id);

  /// No description provided for @realExamplesRecordingBy.
  ///
  /// In en, this message translates to:
  /// **'Recording by {author} · {license}'**
  String realExamplesRecordingBy(String author, String license);

  /// No description provided for @realExamplesRegion.
  ///
  /// In en, this message translates to:
  /// **'Tatoeba doesn’t record which country a sentence comes from: an example may use another region’s wording.'**
  String get realExamplesRegion;

  /// No description provided for @realExamplesCredit.
  ///
  /// In en, this message translates to:
  /// **'From Tatoeba (tatoeba.org), sentences under {license}, export of {date}.'**
  String realExamplesCredit(String license, String date);

  /// No description provided for @courseIncludesRealExamples.
  ///
  /// In en, this message translates to:
  /// **'{attested} of {total} phrases found as written in Tatoeba, a collection of real sentences, with real examples to read'**
  String courseIncludesRealExamples(int attested, int total);

  /// No description provided for @recordSignInToCheck.
  ///
  /// In en, this message translates to:
  /// **'Have LangQuest check what you said and how it sounded: create a free account'**
  String get recordSignInToCheck;

  /// No description provided for @recordAndCompare.
  ///
  /// In en, this message translates to:
  /// **'Record and compare'**
  String get recordAndCompare;

  /// No description provided for @continueWithoutRecording.
  ///
  /// In en, this message translates to:
  /// **'Continue without recording'**
  String get continueWithoutRecording;

  /// No description provided for @useMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Use microphone'**
  String get useMicrophone;

  /// No description provided for @missionYourReply.
  ///
  /// In en, this message translates to:
  /// **'Your reply'**
  String get missionYourReply;

  /// No description provided for @speakToContinue.
  ///
  /// In en, this message translates to:
  /// **'Say it out loud to continue'**
  String get speakToContinue;

  /// No description provided for @speakTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Not quite yet: try again ({tries} of {max})'**
  String speakTryAgain(int tries, int max);

  /// No description provided for @speakCantNow.
  ///
  /// In en, this message translates to:
  /// **'Can’t speak now'**
  String get speakCantNow;

  /// No description provided for @speakCantNowDone.
  ///
  /// In en, this message translates to:
  /// **'Speaking steps are paused for 15 minutes.'**
  String get speakCantNowDone;

  /// No description provided for @speakSignUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Call the people of this course'**
  String get speakSignUpTitle;

  /// No description provided for @speakSignUpBody.
  ///
  /// In en, this message translates to:
  /// **'Live calls with the course’s AI characters, by voice or in writing, with corrections after each call. Free: it only needs an account, so your calls and progress are kept.'**
  String get speakSignUpBody;

  /// No description provided for @speakSignUpButton.
  ///
  /// In en, this message translates to:
  /// **'Create a free account to call'**
  String get speakSignUpButton;

  /// No description provided for @speakSignUpAlready.
  ///
  /// In en, this message translates to:
  /// **'Already have one? Sign in'**
  String get speakSignUpAlready;

  /// No description provided for @adminModelsEntry.
  ///
  /// In en, this message translates to:
  /// **'AI models (admin)'**
  String get adminModelsEntry;

  /// No description provided for @adminModelsEntryBody.
  ///
  /// In en, this message translates to:
  /// **'Which model does what, and change it'**
  String get adminModelsEntryBody;

  /// No description provided for @adminModelsTitle.
  ///
  /// In en, this message translates to:
  /// **'AI models'**
  String get adminModelsTitle;

  /// No description provided for @adminModelsIntro.
  ///
  /// In en, this message translates to:
  /// **'Each task the AI does, the model that does it (then its fallbacks, tried in order), and for which courses. A change is tested on the spot before it is saved, and takes effect within a minute.'**
  String get adminModelsIntro;

  /// No description provided for @adminModelsAllCourses.
  ///
  /// In en, this message translates to:
  /// **'All courses'**
  String get adminModelsAllCourses;

  /// No description provided for @adminModelsDefault.
  ///
  /// In en, this message translates to:
  /// **'built-in'**
  String get adminModelsDefault;

  /// No description provided for @adminModelsChanged.
  ///
  /// In en, this message translates to:
  /// **'changed by an admin'**
  String get adminModelsChanged;

  /// No description provided for @adminModelsFallbacks.
  ///
  /// In en, this message translates to:
  /// **'Then: {models}'**
  String adminModelsFallbacks(String models);

  /// No description provided for @adminModelsVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice: {voice}'**
  String adminModelsVoice(String voice);

  /// No description provided for @adminModelsChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get adminModelsChange;

  /// No description provided for @adminModelsReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Not changeable here'**
  String get adminModelsReadOnly;

  /// No description provided for @adminModelsScope.
  ///
  /// In en, this message translates to:
  /// **'For'**
  String get adminModelsScope;

  /// No description provided for @adminModelsPrimary.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get adminModelsPrimary;

  /// No description provided for @adminModelsFallbacksField.
  ///
  /// In en, this message translates to:
  /// **'Fallbacks (comma-separated, in order)'**
  String get adminModelsFallbacksField;

  /// No description provided for @adminModelsVoiceField.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get adminModelsVoiceField;

  /// No description provided for @adminModelsVoiceDefault.
  ///
  /// In en, this message translates to:
  /// **'The course’s default voice'**
  String get adminModelsVoiceDefault;

  /// No description provided for @adminModelsSave.
  ///
  /// In en, this message translates to:
  /// **'Test and save'**
  String get adminModelsSave;

  /// No description provided for @adminModelsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved: tests passed.'**
  String get adminModelsSaved;

  /// No description provided for @adminModelsFailed.
  ///
  /// In en, this message translates to:
  /// **'Not saved: {reason}'**
  String adminModelsFailed(String reason);

  /// No description provided for @adminModelsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load the models. Are you signed in as an admin?'**
  String get adminModelsLoadFailed;

  /// No description provided for @adminTask_character_dialogue.
  ///
  /// In en, this message translates to:
  /// **'Calls: what the character says'**
  String get adminTask_character_dialogue;

  /// No description provided for @adminTask_learner_evaluation.
  ///
  /// In en, this message translates to:
  /// **'Calls: the report after hanging up'**
  String get adminTask_learner_evaluation;

  /// No description provided for @adminTask_source_explanation.
  ///
  /// In en, this message translates to:
  /// **'Calls: Translate, Hint, Explain, Example'**
  String get adminTask_source_explanation;

  /// No description provided for @adminTask_scene_planning.
  ///
  /// In en, this message translates to:
  /// **'Calls: planning the scene'**
  String get adminTask_scene_planning;

  /// No description provided for @adminTask_meaning_assessment.
  ///
  /// In en, this message translates to:
  /// **'Spoken answers: was the meaning understood?'**
  String get adminTask_meaning_assessment;

  /// No description provided for @adminTask_pronunciation_feedback.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation score (AI listening)'**
  String get adminTask_pronunciation_feedback;

  /// No description provided for @adminTask_speech_recognition.
  ///
  /// In en, this message translates to:
  /// **'Speech to text (your takes, calls)'**
  String get adminTask_speech_recognition;

  /// No description provided for @adminTask_speech_synthesis.
  ///
  /// In en, this message translates to:
  /// **'Server AI voice (narrator, calls, lines without a bundled clip)'**
  String get adminTask_speech_synthesis;

  /// No description provided for @adminTask_language_quality_check.
  ///
  /// In en, this message translates to:
  /// **'Checks each AI line is in the right language'**
  String get adminTask_language_quality_check;

  /// No description provided for @adminTask_content_generation.
  ///
  /// In en, this message translates to:
  /// **'Content factory: drafting course content'**
  String get adminTask_content_generation;

  /// No description provided for @adminTask_transcription_alignment.
  ///
  /// In en, this message translates to:
  /// **'Audio library: transcripts'**
  String get adminTask_transcription_alignment;

  /// No description provided for @adminTask_pronunciation_assessment.
  ///
  /// In en, this message translates to:
  /// **'Acoustic pronunciation score (Azure, not set up)'**
  String get adminTask_pronunciation_assessment;

  /// No description provided for @adminTask_realtime_conversation.
  ///
  /// In en, this message translates to:
  /// **'Voice calls pipeline (speech to text, dialogue, voice)'**
  String get adminTask_realtime_conversation;

  /// No description provided for @practiceListenPrompt.
  ///
  /// In en, this message translates to:
  /// **'Listen. What does it mean?'**
  String get practiceListenPrompt;

  /// No description provided for @practiceReadPrompt.
  ///
  /// In en, this message translates to:
  /// **'What does it mean?'**
  String get practiceReadPrompt;

  /// No description provided for @practiceReversePrompt.
  ///
  /// In en, this message translates to:
  /// **'Which one says this?'**
  String get practiceReversePrompt;

  /// No description provided for @practiceGapPrompt.
  ///
  /// In en, this message translates to:
  /// **'Complete the sentence'**
  String get practiceGapPrompt;

  /// No description provided for @practiceRight.
  ///
  /// In en, this message translates to:
  /// **'That’s it!'**
  String get practiceRight;

  /// No description provided for @practiceNext.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get practiceNext;

  /// No description provided for @practiceGapSemantics.
  ///
  /// In en, this message translates to:
  /// **'missing word'**
  String get practiceGapSemantics;

  /// No description provided for @practiceWrongSemantics.
  ///
  /// In en, this message translates to:
  /// **'{option}, not this one'**
  String practiceWrongSemantics(String option);

  /// No description provided for @practiceRightSemantics.
  ///
  /// In en, this message translates to:
  /// **'{option}, right answer'**
  String practiceRightSemantics(String option);

  /// No description provided for @practiceHearPrompt.
  ///
  /// In en, this message translates to:
  /// **'Listen. Which one did you hear?'**
  String get practiceHearPrompt;

  /// No description provided for @practiceTrueFalsePrompt.
  ///
  /// In en, this message translates to:
  /// **'Is this what it means?'**
  String get practiceTrueFalsePrompt;

  /// No description provided for @practiceYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get practiceYes;

  /// No description provided for @practiceNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get practiceNo;

  /// No description provided for @practiceBuildByEarPrompt.
  ///
  /// In en, this message translates to:
  /// **'Listen, then build what you heard'**
  String get practiceBuildByEarPrompt;

  /// No description provided for @practiceTypePrompt.
  ///
  /// In en, this message translates to:
  /// **'Write this phrase'**
  String get practiceTypePrompt;

  /// No description provided for @practiceTypeHint.
  ///
  /// In en, this message translates to:
  /// **'Type here'**
  String get practiceTypeHint;

  /// No description provided for @practiceShowAnswer.
  ///
  /// In en, this message translates to:
  /// **'Show the answer'**
  String get practiceShowAnswer;

  /// No description provided for @practiceWrong.
  ///
  /// In en, this message translates to:
  /// **'Not quite'**
  String get practiceWrong;

  /// No description provided for @practiceComesBack.
  ///
  /// In en, this message translates to:
  /// **'It comes back at the end.'**
  String get practiceComesBack;

  /// No description provided for @practiceEarlier.
  ///
  /// In en, this message translates to:
  /// **'From an earlier mission'**
  String get practiceEarlier;

  /// No description provided for @practiceOnceMore.
  ///
  /// In en, this message translates to:
  /// **'Once more'**
  String get practiceOnceMore;

  /// No description provided for @practiceAccents.
  ///
  /// In en, this message translates to:
  /// **'Right. Mind the accents.'**
  String get practiceAccents;

  /// No description provided for @practiceTypo.
  ///
  /// In en, this message translates to:
  /// **'Right, with one small slip: check the spelling.'**
  String get practiceTypo;

  /// No description provided for @practiceDoneTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice done'**
  String get practiceDoneTitle;

  /// No description provided for @practiceDoneAllRight.
  ///
  /// In en, this message translates to:
  /// **'Everything right the first time.'**
  String get practiceDoneAllRight;

  /// No description provided for @practiceDoneScore.
  ///
  /// In en, this message translates to:
  /// **'{right} of {total} right the first time'**
  String practiceDoneScore(int right, int total);

  /// No description provided for @practiceRevisitTitle.
  ///
  /// In en, this message translates to:
  /// **'Worth another look'**
  String get practiceRevisitTitle;

  /// No description provided for @chapterProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} missions done'**
  String chapterProgress(int done, int total);

  /// No description provided for @missionDone.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get missionDone;

  /// No description provided for @phrasesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase} other{{count} phrases}}'**
  String phrasesCount(int count);

  /// No description provided for @missionOf.
  ///
  /// In en, this message translates to:
  /// **'Mission {index} of {total}'**
  String missionOf(int index, int total);

  /// No description provided for @pathMoreWays.
  ///
  /// In en, this message translates to:
  /// **'More ways to practise'**
  String get pathMoreWays;

  /// No description provided for @pathAudioLesson.
  ///
  /// In en, this message translates to:
  /// **'Audio lesson'**
  String get pathAudioLesson;

  /// No description provided for @pathPlayGames.
  ///
  /// In en, this message translates to:
  /// **'Play the mini-games'**
  String get pathPlayGames;

  /// No description provided for @literalLabel.
  ///
  /// In en, this message translates to:
  /// **'Word for word'**
  String get literalLabel;

  /// No description provided for @pronunciationLabel.
  ///
  /// In en, this message translates to:
  /// **'Pronunciation'**
  String get pronunciationLabel;

  /// No description provided for @audioMixesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mixes'**
  String get audioMixesTitle;

  /// No description provided for @audioMixLabel.
  ///
  /// In en, this message translates to:
  /// **'Mix'**
  String get audioMixLabel;

  /// No description provided for @audioMixRecallTitle.
  ///
  /// In en, this message translates to:
  /// **'Recall workout'**
  String get audioMixRecallTitle;

  /// No description provided for @audioMixRecallBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase you have learned, asked from memory} other{{count} phrases you have learned, asked from memory}}'**
  String audioMixRecallBody(int count);

  /// No description provided for @audioMixConversationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Every conversation'**
  String get audioMixConversationsTitle;

  /// No description provided for @audioMixConversationsBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 conversation, just to listen} other{{count} conversations back to back, just to listen}}'**
  String audioMixConversationsBody(int count);

  /// No description provided for @audioAboutMinutes.
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min'**
  String audioAboutMinutes(int minutes);

  /// No description provided for @audioTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'about {minutes} min left'**
  String audioTimeLeft(int minutes);

  /// No description provided for @audioSectionRecall.
  ///
  /// In en, this message translates to:
  /// **'Recall'**
  String get audioSectionRecall;

  /// No description provided for @audioSectionRolePlay.
  ///
  /// In en, this message translates to:
  /// **'Your part'**
  String get audioSectionRolePlay;

  /// No description provided for @audioRecallIntro.
  ///
  /// In en, this message translates to:
  /// **'Now from memory. You hear a meaning: say the phrase before the voice does.'**
  String get audioRecallIntro;

  /// No description provided for @audioRolePlayIntro.
  ///
  /// In en, this message translates to:
  /// **'Now take your part in the conversation. Say your lines out loud, then listen to check.'**
  String get audioRolePlayIntro;

  /// No description provided for @audioSayCue.
  ///
  /// In en, this message translates to:
  /// **'Say: {meaning}'**
  String audioSayCue(String meaning);

  /// No description provided for @audioMixConversationsIntro.
  ///
  /// In en, this message translates to:
  /// **'Every conversation of the course, one after the other. Just listen.'**
  String get audioMixConversationsIntro;

  /// No description provided for @audioMixRecallIntro.
  ///
  /// In en, this message translates to:
  /// **'From memory, the phrases you have learned. Say each one before the voice does.'**
  String get audioMixRecallIntro;

  /// No description provided for @audioYourTurnRecall.
  ///
  /// In en, this message translates to:
  /// **'Your turn: say it from memory'**
  String get audioYourTurnRecall;

  /// No description provided for @gamesTitle.
  ///
  /// In en, this message translates to:
  /// **'Mini-games'**
  String get gamesTitle;

  /// No description provided for @gamesBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Another way to meet the phrase you have learned.} other{Another way to meet the {count} phrases you have learned. Every mission adds more.}}'**
  String gamesBody(int count);

  /// No description provided for @homeGamesBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Play with 1 phrase you know} other{Play with the {count} phrases you know}}'**
  String homeGamesBody(int count);

  /// No description provided for @gamesNeedPhrases.
  ///
  /// In en, this message translates to:
  /// **'The games are played with the phrases you have learned. Learn your first ones and they open.'**
  String get gamesNeedPhrases;

  /// No description provided for @gameMemoryName.
  ///
  /// In en, this message translates to:
  /// **'Lantern pairs'**
  String get gameMemoryName;

  /// No description provided for @gameMemoryPitch.
  ///
  /// In en, this message translates to:
  /// **'Each phrase and its meaning hide under the lanterns. Find the pairs.'**
  String get gameMemoryPitch;

  /// No description provided for @gameMemoryHint.
  ///
  /// In en, this message translates to:
  /// **'Turn two lanterns: a phrase and its meaning stay lit.'**
  String get gameMemoryHint;

  /// No description provided for @gameMemoryHidden.
  ///
  /// In en, this message translates to:
  /// **'Lantern {index}, not turned'**
  String gameMemoryHidden(int index);

  /// No description provided for @gameMemoryResult.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{All the pairs in 1 move} other{All the pairs in {count} moves}}'**
  String gameMemoryResult(int count);

  /// No description provided for @gameMemoryDetail.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase found with its meaning.} other{{count} phrases found with their meaning.}}'**
  String gameMemoryDetail(int count);

  /// No description provided for @gameMovesSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 move} other{{count} moves}}'**
  String gameMovesSemantics(int count);

  /// No description provided for @gameQuickName.
  ///
  /// In en, this message translates to:
  /// **'Quick fire'**
  String get gameQuickName;

  /// No description provided for @gameQuickPitch.
  ///
  /// In en, this message translates to:
  /// **'A phrase, a meaning: yes or no? As many as you can before time runs out.'**
  String get gameQuickPitch;

  /// No description provided for @gameQuickRules.
  ///
  /// In en, this message translates to:
  /// **'You see a phrase and a meaning. Is it what the phrase means? Answer as many as you can in {seconds} seconds. A wrong answer shows the right meaning.'**
  String gameQuickRules(int seconds);

  /// No description provided for @gameQuickResult.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No right answer this time} =1{1 right answer} other{{count} right answers}}'**
  String gameQuickResult(int count);

  /// No description provided for @gameQuickDetail.
  ///
  /// In en, this message translates to:
  /// **'Out of {answered} answered. Longest run without a mistake: {streak}.'**
  String gameQuickDetail(int answered, int streak);

  /// No description provided for @gameQuickMeans.
  ///
  /// In en, this message translates to:
  /// **'It means: {meaning}'**
  String gameQuickMeans(String meaning);

  /// No description provided for @gameRightSemantics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 right answer} other{{count} right answers}}'**
  String gameRightSemantics(int count);

  /// No description provided for @gameSecondsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 second left} other{{count} seconds left}}'**
  String gameSecondsLeft(int count);

  /// No description provided for @gameStreak.
  ///
  /// In en, this message translates to:
  /// **'{count} in a row'**
  String gameStreak(int count);

  /// No description provided for @gameEarName.
  ///
  /// In en, this message translates to:
  /// **'By ear'**
  String get gameEarName;

  /// No description provided for @gameEarPitch.
  ///
  /// In en, this message translates to:
  /// **'A phrase is said. Find it among the written ones.'**
  String get gameEarPitch;

  /// No description provided for @gameEarResult.
  ///
  /// In en, this message translates to:
  /// **'{right} of {total} caught by ear'**
  String gameEarResult(int right, int total);

  /// No description provided for @gameDashName.
  ///
  /// In en, this message translates to:
  /// **'Sentence dash'**
  String get gameDashName;

  /// No description provided for @gameDashPitch.
  ///
  /// In en, this message translates to:
  /// **'Put the words of each sentence back in order, against the clock.'**
  String get gameDashPitch;

  /// No description provided for @gameDashRules.
  ///
  /// In en, this message translates to:
  /// **'You get a meaning and the words of its sentence, mixed with one that does not belong. Put them in order. The clock runs until the last sentence is right.'**
  String get gameDashRules;

  /// No description provided for @gameDashResult.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 sentence in {time}} other{{count} sentences in {time}}}'**
  String gameDashResult(int count, String time);

  /// No description provided for @gameTimeSemantics.
  ///
  /// In en, this message translates to:
  /// **'Time: {time}'**
  String gameTimeSemantics(String time);

  /// No description provided for @gameBestMoves.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Your record: 1 move} other{Your record: {count} moves}}'**
  String gameBestMoves(int count);

  /// No description provided for @gameBestRight.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Your record: 1 right answer} other{Your record: {count} right answers}}'**
  String gameBestRight(int count);

  /// No description provided for @gameBestTime.
  ///
  /// In en, this message translates to:
  /// **'Your record: {time}'**
  String gameBestTime(String time);

  /// No description provided for @gameStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get gameStart;

  /// No description provided for @gamePlayAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get gamePlayAgain;

  /// No description provided for @gameBackToGames.
  ///
  /// In en, this message translates to:
  /// **'Back to the games'**
  String get gameBackToGames;

  /// No description provided for @gameNewRecord.
  ///
  /// In en, this message translates to:
  /// **'New record'**
  String get gameNewRecord;

  /// No description provided for @courseIncludesGames.
  ///
  /// In en, this message translates to:
  /// **'Mini-games with the phrases you have learned'**
  String get courseIncludesGames;

  /// No description provided for @tabPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get tabPlay;

  /// No description provided for @stopPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get stopPlay;

  /// No description provided for @pathPlaySubtitle.
  ///
  /// In en, this message translates to:
  /// **'{game}, with this mission’s phrases'**
  String pathPlaySubtitle(String game);

  /// No description provided for @practicePlayNext.
  ///
  /// In en, this message translates to:
  /// **'Play: {game}'**
  String practicePlayNext(String game);

  /// No description provided for @gameMissionDetail.
  ///
  /// In en, this message translates to:
  /// **'Now use these phrases in the mission.'**
  String get gameMissionDetail;

  /// No description provided for @gamesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Play with what you learn'**
  String get gamesEmptyTitle;

  /// No description provided for @gamesLearnFirst.
  ///
  /// In en, this message translates to:
  /// **'Learn my first phrases'**
  String get gamesLearnFirst;

  /// No description provided for @gamesInMissions.
  ///
  /// In en, this message translates to:
  /// **'Each mission also has a round of its own, at its Play step.'**
  String get gamesInMissions;

  /// No description provided for @passcodeTitle.
  ///
  /// In en, this message translates to:
  /// **'LangQuest is in testing'**
  String get passcodeTitle;

  /// No description provided for @passcodeBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the passcode you were given to open the app. Each device gets its own test account, so live calls and checked speaking work straight away.'**
  String get passcodeBody;

  /// No description provided for @passcodeField.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get passcodeField;

  /// No description provided for @passcodeShow.
  ///
  /// In en, this message translates to:
  /// **'Show passcode'**
  String get passcodeShow;

  /// No description provided for @passcodeHide.
  ///
  /// In en, this message translates to:
  /// **'Hide passcode'**
  String get passcodeHide;

  /// No description provided for @passcodeOpen.
  ///
  /// In en, this message translates to:
  /// **'Open LangQuest'**
  String get passcodeOpen;

  /// No description provided for @passcodeWrong.
  ///
  /// In en, this message translates to:
  /// **'That isn\'t the passcode. {count, plural, =1{1 try left} other{{count} tries left}} before a pause of 8 hours.'**
  String passcodeWrong(int count);

  /// No description provided for @passcodeLocked.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong tries from this connection. You can try again after {time}.'**
  String passcodeLocked(String time);

  /// No description provided for @passcodeUnreachable.
  ///
  /// In en, this message translates to:
  /// **'LangQuest couldn\'t be reached. Check your connection and try again.'**
  String get passcodeUnreachable;

  /// No description provided for @passcodeClosed.
  ///
  /// In en, this message translates to:
  /// **'Testing is closed for now.'**
  String get passcodeClosed;

  /// No description provided for @passcodeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter the passcode first.'**
  String get passcodeEmpty;

  /// No description provided for @testerAccessTitle.
  ///
  /// In en, this message translates to:
  /// **'Test access on this device'**
  String get testerAccessTitle;

  /// No description provided for @testerAccessBody.
  ///
  /// In en, this message translates to:
  /// **'This device has its own test account, opened with the passcode. Your progress is saved to it.'**
  String get testerAccessBody;

  /// No description provided for @testerLock.
  ///
  /// In en, this message translates to:
  /// **'Lock the app on this device'**
  String get testerLock;

  /// No description provided for @testerLockBody.
  ///
  /// In en, this message translates to:
  /// **'The passcode will be needed again. A new test account starts then; what you learned stays on this device.'**
  String get testerLockBody;

  /// Before an episode: the heading over the character the learner is about to meet.
  ///
  /// In en, this message translates to:
  /// **'Who you’ll meet'**
  String get briefingMeet;

  /// Before an episode: the heading over the replies the learner will be able to say by its end.
  ///
  /// In en, this message translates to:
  /// **'What you’ll be able to say'**
  String get briefingYouWillSay;

  /// Before an episode: the button that starts its first line.
  ///
  /// In en, this message translates to:
  /// **'Enter the scene'**
  String get briefingEnter;

  /// Home: the heading over the story’s next missions, after the one to do now.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get homeComingUp;

  /// Home: who the learner meets in a coming mission.
  ///
  /// In en, this message translates to:
  /// **'with {name}'**
  String homeWithCharacter(String name);

  /// No description provided for @journeyLevel.
  ///
  /// In en, this message translates to:
  /// **'Where are you starting?'**
  String get journeyLevel;

  /// No description provided for @journeyHint.
  ///
  /// In en, this message translates to:
  /// **'Your starting scene and hints will adapt.'**
  String get journeyHint;

  /// No description provided for @journeyBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get journeyBeginner;

  /// No description provided for @journeyBasics.
  ///
  /// In en, this message translates to:
  /// **'I know a little'**
  String get journeyBasics;

  /// No description provided for @journeyChat.
  ///
  /// In en, this message translates to:
  /// **'I can have a conversation'**
  String get journeyChat;

  /// No description provided for @journeyExpert.
  ///
  /// In en, this message translates to:
  /// **'Expert'**
  String get journeyExpert;

  /// No description provided for @journeyLevel0.
  ///
  /// In en, this message translates to:
  /// **'Learn with pictures, then build phrases'**
  String get journeyLevel0;

  /// No description provided for @journeyLevel1.
  ///
  /// In en, this message translates to:
  /// **'Review key words and try an example'**
  String get journeyLevel1;

  /// No description provided for @journeyLevel2.
  ///
  /// In en, this message translates to:
  /// **'Hold a conversation with optional hints'**
  String get journeyLevel2;

  /// No description provided for @journeyLevel3.
  ///
  /// In en, this message translates to:
  /// **'Express the idea in your own words'**
  String get journeyLevel3;

  /// No description provided for @journeyGoal.
  ///
  /// In en, this message translates to:
  /// **'What matters most to you?'**
  String get journeyGoal;

  /// No description provided for @journeyEveryday.
  ///
  /// In en, this message translates to:
  /// **'Everyday life'**
  String get journeyEveryday;

  /// No description provided for @journeyPeople.
  ///
  /// In en, this message translates to:
  /// **'Meeting people'**
  String get journeyPeople;

  /// No description provided for @journeyTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get journeyTravel;

  /// No description provided for @journeyTime.
  ///
  /// In en, this message translates to:
  /// **'My daily pace'**
  String get journeyTime;

  /// No description provided for @journeyStart.
  ///
  /// In en, this message translates to:
  /// **'Enter the story'**
  String get journeyStart;

  /// No description provided for @journeyEdit.
  ///
  /// In en, this message translates to:
  /// **'Adjust my path'**
  String get journeyEdit;

  /// No description provided for @journeyExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore places'**
  String get journeyExplore;

  /// No description provided for @journeyFocus.
  ///
  /// In en, this message translates to:
  /// **'Try again out loud'**
  String get journeyFocus;

  /// No description provided for @journeyIndependent.
  ///
  /// In en, this message translates to:
  /// **'Understood without a model'**
  String get journeyIndependent;

  /// No description provided for @journeyTrial.
  ///
  /// In en, this message translates to:
  /// **'Try without a model'**
  String get journeyTrial;

  /// No description provided for @journeyScript.
  ///
  /// In en, this message translates to:
  /// **'View dialogue'**
  String get journeyScript;

  /// No description provided for @journeyMore.
  ///
  /// In en, this message translates to:
  /// **'Explain the phrase'**
  String get journeyMore;

  /// No description provided for @journeySummary.
  ///
  /// In en, this message translates to:
  /// **'Scene recap'**
  String get journeySummary;

  /// No description provided for @journeyChoices.
  ///
  /// In en, this message translates to:
  /// **'Show replies'**
  String get journeyChoices;

  /// No description provided for @journeyTranslate.
  ///
  /// In en, this message translates to:
  /// **'Show meaning'**
  String get journeyTranslate;

  /// No description provided for @journeyHold.
  ///
  /// In en, this message translates to:
  /// **'Hold to speak'**
  String get journeyHold;

  /// No description provided for @journeyRelease.
  ///
  /// In en, this message translates to:
  /// **'Release to send'**
  String get journeyRelease;

  /// No description provided for @journeyReleaseLocal.
  ///
  /// In en, this message translates to:
  /// **'Release to confirm'**
  String get journeyReleaseLocal;

  /// No description provided for @journeyOpen.
  ///
  /// In en, this message translates to:
  /// **'Opening microphone…'**
  String get journeyOpen;

  /// No description provided for @journeySend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get journeySend;

  /// No description provided for @journeyKeep.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get journeyKeep;

  /// No description provided for @journeyRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get journeyRestart;

  /// No description provided for @journeySent.
  ///
  /// In en, this message translates to:
  /// **'Reply recorded'**
  String get journeySent;

  /// No description provided for @journeyStop.
  ///
  /// In en, this message translates to:
  /// **'Stop and send'**
  String get journeyStop;

  /// No description provided for @journeyStopLocal.
  ///
  /// In en, this message translates to:
  /// **'Stop and confirm'**
  String get journeyStopLocal;

  /// No description provided for @journeyByEar.
  ///
  /// In en, this message translates to:
  /// **'Listen, then reply in your own words.'**
  String get journeyByEar;

  /// No description provided for @journeyMemory.
  ///
  /// In en, this message translates to:
  /// **'Reply from memory'**
  String get journeyMemory;

  /// No description provided for @journeyReveal.
  ///
  /// In en, this message translates to:
  /// **'See an example'**
  String get journeyReveal;

  /// No description provided for @journeyChallenge.
  ///
  /// In en, this message translates to:
  /// **'Your choice'**
  String get journeyChallenge;

  /// No description provided for @journeyAskAgain.
  ///
  /// In en, this message translates to:
  /// **'Ask to repeat'**
  String get journeyAskAgain;

  /// No description provided for @journeyNext.
  ///
  /// In en, this message translates to:
  /// **'Continue the story'**
  String get journeyNext;

  /// No description provided for @journeyDialogue.
  ///
  /// In en, this message translates to:
  /// **'Listen to the question. Choose, then say your answer out loud.'**
  String get journeyDialogue;

  /// No description provided for @journeyFirst.
  ///
  /// In en, this message translates to:
  /// **'To begin'**
  String get journeyFirst;

  /// No description provided for @journeyMode.
  ///
  /// In en, this message translates to:
  /// **'Practise quietly'**
  String get journeyMode;

  /// No description provided for @journeyRecordLocal.
  ///
  /// In en, this message translates to:
  /// **'Recording stays on this device'**
  String get journeyRecordLocal;

  /// No description provided for @journeyWelcome.
  ///
  /// In en, this message translates to:
  /// **'Step into a conversation'**
  String get journeyWelcome;

  /// No description provided for @journeyWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Meet someone, listen to their question and answer in your own words. As you progress, you’ll need the example a little less.'**
  String get journeyWelcomeBody;

  /// No description provided for @journeyOrder.
  ///
  /// In en, this message translates to:
  /// **'A second drink for a friend. This time, pick what they’d like.'**
  String get journeyOrder;

  /// No description provided for @journeyBuy.
  ///
  /// In en, this message translates to:
  /// **'You’re back at the market. Does the price work for you?'**
  String get journeyBuy;

  /// No description provided for @journeyInvite.
  ///
  /// In en, this message translates to:
  /// **'A last-minute invitation. You already have plans. Decline or suggest another day.'**
  String get journeyInvite;

  /// No description provided for @journeyCup.
  ///
  /// In en, this message translates to:
  /// **'Order ready'**
  String get journeyCup;

  /// No description provided for @journeyPurchased.
  ///
  /// In en, this message translates to:
  /// **'Purchase made'**
  String get journeyPurchased;

  /// No description provided for @journeyDeclined.
  ///
  /// In en, this message translates to:
  /// **'You politely declined.'**
  String get journeyDeclined;

  /// No description provided for @journeyRescheduled.
  ///
  /// In en, this message translates to:
  /// **'Sunday works!'**
  String get journeyRescheduled;

  /// No description provided for @journeyShift.
  ///
  /// In en, this message translates to:
  /// **'Change my reply'**
  String get journeyShift;

  /// No description provided for @journeyTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Ask them to slow down'**
  String get journeyTryAgain;

  /// No description provided for @journeyTakeAway.
  ///
  /// In en, this message translates to:
  /// **'Your turn to speak'**
  String get journeyTakeAway;

  /// No description provided for @journeyChange.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get journeyChange;

  /// No description provided for @journeyFree.
  ///
  /// In en, this message translates to:
  /// **'Answer in your own words'**
  String get journeyFree;

  /// No description provided for @journeyMemoryGoal.
  ///
  /// In en, this message translates to:
  /// **'Add a personal detail and ask a question back.'**
  String get journeyMemoryGoal;

  /// No description provided for @journeyNoviceGoal.
  ///
  /// In en, this message translates to:
  /// **'Try the phrase again with one detail changed.'**
  String get journeyNoviceGoal;

  /// No description provided for @journeyHardGoal.
  ///
  /// In en, this message translates to:
  /// **'Explain your choice, suggest an alternative and check that you understand each other.'**
  String get journeyHardGoal;

  /// No description provided for @journeySkip.
  ///
  /// In en, this message translates to:
  /// **'Move on'**
  String get journeySkip;

  /// No description provided for @journeyStages.
  ///
  /// In en, this message translates to:
  /// **'My path'**
  String get journeyStages;

  /// No description provided for @journeyOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional cards and games'**
  String get journeyOptional;

  /// No description provided for @journeySteps0.
  ///
  /// In en, this message translates to:
  /// **'Answer someone'**
  String get journeySteps0;

  /// No description provided for @journeySteps1.
  ///
  /// In en, this message translates to:
  /// **'Keep it going'**
  String get journeySteps1;

  /// No description provided for @journeySteps2.
  ///
  /// In en, this message translates to:
  /// **'Make plans'**
  String get journeySteps2;

  /// No description provided for @journeySteps3.
  ///
  /// In en, this message translates to:
  /// **'Handle a surprise'**
  String get journeySteps3;

  /// No description provided for @journeySteps4.
  ///
  /// In en, this message translates to:
  /// **'Have a conversation'**
  String get journeySteps4;

  /// No description provided for @journeyFreeMeet.
  ///
  /// In en, this message translates to:
  /// **'Say your name and ask for theirs.'**
  String get journeyFreeMeet;

  /// No description provided for @journeyFreeCafe.
  ///
  /// In en, this message translates to:
  /// **'Order something else and add a preference, such as size.'**
  String get journeyFreeCafe;

  /// No description provided for @journeyFreeMarket.
  ///
  /// In en, this message translates to:
  /// **'It costs more than you planned. Offer a different price or politely decline.'**
  String get journeyFreeMarket;

  /// No description provided for @journeyFreeTime.
  ///
  /// In en, this message translates to:
  /// **'The meeting no longer works. Suggest a different day and confirm the time.'**
  String get journeyFreeTime;

  /// No description provided for @journeyFreeDirections.
  ///
  /// In en, this message translates to:
  /// **'You missed the last direction. Ask for a repeat, then check where to turn.'**
  String get journeyFreeDirections;

  /// No description provided for @journeyFreeLuggage.
  ///
  /// In en, this message translates to:
  /// **'That’s the wrong bag. Describe yours and arrange delivery.'**
  String get journeyFreeLuggage;

  /// No description provided for @journeyFreeDebate.
  ///
  /// In en, this message translates to:
  /// **'Explain your view, then find some common ground.'**
  String get journeyFreeDebate;

  /// No description provided for @journeyFreeStory.
  ///
  /// In en, this message translates to:
  /// **'Tell the story in three parts and ask what your listener thinks.'**
  String get journeyFreeStory;

  /// No description provided for @journeyAsked.
  ///
  /// In en, this message translates to:
  /// **'Requests for a repeat'**
  String get journeyAsked;

  /// No description provided for @journeyPerformance.
  ///
  /// In en, this message translates to:
  /// **'Independent practice'**
  String get journeyPerformance;

  /// No description provided for @journeyExplained.
  ///
  /// In en, this message translates to:
  /// **'A useful example'**
  String get journeyExplained;

  /// No description provided for @journeyActual.
  ///
  /// In en, this message translates to:
  /// **'Take your time. This practice stays on your device and isn’t scored.'**
  String get journeyActual;

  /// No description provided for @journeyCompare.
  ///
  /// In en, this message translates to:
  /// **'Did your answer convey the same idea?'**
  String get journeyCompare;

  /// No description provided for @journeyGotIt.
  ///
  /// In en, this message translates to:
  /// **'Yes, I got it'**
  String get journeyGotIt;

  /// No description provided for @journeyPracticeAgain.
  ///
  /// In en, this message translates to:
  /// **'Needs practice'**
  String get journeyPracticeAgain;

  /// No description provided for @journeySelf.
  ///
  /// In en, this message translates to:
  /// **'Self-assessed replies'**
  String get journeySelf;

  /// No description provided for @storyPick.
  ///
  /// In en, this message translates to:
  /// **'What would you like to do first?'**
  String get storyPick;

  /// No description provided for @storyChoose.
  ///
  /// In en, this message translates to:
  /// **'You’ll practise all three scenes. Pick the first one.'**
  String get storyChoose;

  /// No description provided for @storyCafe.
  ///
  /// In en, this message translates to:
  /// **'Order at a café'**
  String get storyCafe;

  /// No description provided for @storyMeet.
  ///
  /// In en, this message translates to:
  /// **'Meet someone'**
  String get storyMeet;

  /// No description provided for @storyWay.
  ///
  /// In en, this message translates to:
  /// **'Find my way around'**
  String get storyWay;

  /// No description provided for @storyShort.
  ///
  /// In en, this message translates to:
  /// **'First conversation · About 2 minutes'**
  String get storyShort;

  /// No description provided for @storyMeetWho.
  ///
  /// In en, this message translates to:
  /// **'Meet {name}'**
  String storyMeetWho(Object name);

  /// No description provided for @storyTryWho.
  ///
  /// In en, this message translates to:
  /// **'Try it with {name}'**
  String storyTryWho(Object name);

  /// No description provided for @storyAt.
  ///
  /// In en, this message translates to:
  /// **'At the café with {name}'**
  String storyAt(Object name);

  /// No description provided for @storyAct.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String storyAct(Object number);

  /// No description provided for @storyOpen.
  ///
  /// In en, this message translates to:
  /// **'Hear a reply'**
  String get storyOpen;

  /// No description provided for @storyListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get storyListen;

  /// No description provided for @storyAgain.
  ///
  /// In en, this message translates to:
  /// **'Replay'**
  String get storyAgain;

  /// No description provided for @storyVoice.
  ///
  /// In en, this message translates to:
  /// **'AI voice'**
  String get storyVoice;

  /// No description provided for @storyPickDrink.
  ///
  /// In en, this message translates to:
  /// **'Try a different drink'**
  String get storyPickDrink;

  /// No description provided for @storyReply.
  ///
  /// In en, this message translates to:
  /// **'Choose a reply'**
  String get storyReply;

  /// No description provided for @storyStart.
  ///
  /// In en, this message translates to:
  /// **'Listen to an example, then try it.'**
  String get storyStart;

  /// No description provided for @storyNote.
  ///
  /// In en, this message translates to:
  /// **'Follow the example, then try it from memory.'**
  String get storyNote;

  /// No description provided for @storySwap.
  ///
  /// In en, this message translates to:
  /// **'Keep the polite expression and change the drink.'**
  String get storySwap;

  /// No description provided for @storyGuide.
  ///
  /// In en, this message translates to:
  /// **'Meaning'**
  String get storyGuide;

  /// No description provided for @storyTyped.
  ///
  /// In en, this message translates to:
  /// **'Typed'**
  String get storyTyped;

  /// No description provided for @storyLocal.
  ///
  /// In en, this message translates to:
  /// **'Spoken · self-assessed'**
  String get storyLocal;

  /// No description provided for @storyHelped.
  ///
  /// In en, this message translates to:
  /// **'With a hint'**
  String get storyHelped;

  /// No description provided for @storySolo.
  ///
  /// In en, this message translates to:
  /// **'On your own'**
  String get storySolo;

  /// No description provided for @storyRead.
  ///
  /// In en, this message translates to:
  /// **'With the example'**
  String get storyRead;

  /// No description provided for @storyWin.
  ///
  /// In en, this message translates to:
  /// **'You kept the conversation going!'**
  String get storyWin;

  /// No description provided for @storyOrderDone.
  ///
  /// In en, this message translates to:
  /// **'Your drink is ready!'**
  String get storyOrderDone;

  /// No description provided for @storyKey.
  ///
  /// In en, this message translates to:
  /// **'A phrase to keep'**
  String get storyKey;

  /// No description provided for @storyTryOther.
  ///
  /// In en, this message translates to:
  /// **'Another way to answer'**
  String get storyTryOther;

  /// No description provided for @storyRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again without hints'**
  String get storyRetry;

  /// No description provided for @storyBack.
  ///
  /// In en, this message translates to:
  /// **'Continue my story'**
  String get storyBack;

  /// No description provided for @storyPrep.
  ///
  /// In en, this message translates to:
  /// **'Quick warm-up · 30 sec'**
  String get storyPrep;

  /// No description provided for @storyPractice.
  ///
  /// In en, this message translates to:
  /// **'Listen to a question and try answering by ear.'**
  String get storyPractice;

  /// No description provided for @storyLesson.
  ///
  /// In en, this message translates to:
  /// **'Full conversation'**
  String get storyLesson;

  /// No description provided for @storyMismatch.
  ///
  /// In en, this message translates to:
  /// **'That differs from the example. Try again or check the replies.'**
  String get storyMismatch;

  /// No description provided for @storyModel.
  ///
  /// In en, this message translates to:
  /// **'See the reply'**
  String get storyModel;

  /// No description provided for @storyListenPlan.
  ///
  /// In en, this message translates to:
  /// **'Order a drink, then tell the server how you’d like it.'**
  String get storyListenPlan;

  /// No description provided for @storyMarketPlan.
  ///
  /// In en, this message translates to:
  /// **'Ask how much the fruit costs, then decide whether to buy it.'**
  String get storyMarketPlan;

  /// No description provided for @storyMarket.
  ///
  /// In en, this message translates to:
  /// **'At the market'**
  String get storyMarket;

  /// No description provided for @storySmallTalk.
  ///
  /// In en, this message translates to:
  /// **'Introduce yourself and get to know the other person.'**
  String get storySmallTalk;

  /// No description provided for @storyReplay.
  ///
  /// In en, this message translates to:
  /// **'Replay the scene'**
  String get storyReplay;

  /// No description provided for @storyLead.
  ///
  /// In en, this message translates to:
  /// **'Start the conversation.'**
  String get storyLead;

  /// No description provided for @storyHoldTip.
  ///
  /// In en, this message translates to:
  /// **'Your turn to reply'**
  String get storyHoldTip;

  /// No description provided for @storyMute.
  ///
  /// In en, this message translates to:
  /// **'Mute'**
  String get storyMute;

  /// No description provided for @storyUnmute.
  ///
  /// In en, this message translates to:
  /// **'Unmute'**
  String get storyUnmute;

  /// No description provided for @storyGoTo.
  ///
  /// In en, this message translates to:
  /// **'Take me to {city}'**
  String storyGoTo(Object city);

  /// No description provided for @storyCityMoscow.
  ///
  /// In en, this message translates to:
  /// **'Moscow'**
  String get storyCityMoscow;

  /// No description provided for @storyCityBeijing.
  ///
  /// In en, this message translates to:
  /// **'Beijing'**
  String get storyCityBeijing;

  /// No description provided for @storyModelType.
  ///
  /// In en, this message translates to:
  /// **'Type the model phrase in Latin letters or the original script.'**
  String get storyModelType;

  /// No description provided for @firstWord.
  ///
  /// In en, this message translates to:
  /// **'My drink'**
  String get firstWord;

  /// No description provided for @firstCafeGoal.
  ///
  /// In en, this message translates to:
  /// **'Start with the name of your drink. One word is enough.'**
  String get firstCafeGoal;

  /// No description provided for @firstPriceGoal.
  ///
  /// In en, this message translates to:
  /// **'Learn to ask the price. Then listen to the answer.'**
  String get firstPriceGoal;

  /// No description provided for @firstRepeat.
  ///
  /// In en, this message translates to:
  /// **'Listen and repeat'**
  String get firstRepeat;

  /// No description provided for @firstShort.
  ///
  /// In en, this message translates to:
  /// **'A short phrase'**
  String get firstShort;

  /// No description provided for @firstOneMore.
  ///
  /// In en, this message translates to:
  /// **'Add “please”'**
  String get firstOneMore;

  /// No description provided for @firstCup.
  ///
  /// In en, this message translates to:
  /// **'Say how many'**
  String get firstCup;

  /// No description provided for @firstMilk.
  ///
  /// In en, this message translates to:
  /// **'Add milk'**
  String get firstMilk;

  /// No description provided for @firstTry.
  ///
  /// In en, this message translates to:
  /// **'Build the phrase'**
  String get firstTry;

  /// No description provided for @firstPartner.
  ///
  /// In en, this message translates to:
  /// **'With {name}'**
  String firstPartner(Object name);

  /// No description provided for @firstUse.
  ///
  /// In en, this message translates to:
  /// **'Your turn'**
  String get firstUse;

  /// No description provided for @firstAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask the price'**
  String get firstAsk;

  /// No description provided for @firstThen.
  ///
  /// In en, this message translates to:
  /// **'Say the same phrase'**
  String get firstThen;

  /// No description provided for @firstNoMic.
  ///
  /// In en, this message translates to:
  /// **'I said it without a mic'**
  String get firstNoMic;

  /// No description provided for @firstAgain.
  ///
  /// In en, this message translates to:
  /// **'Practise again'**
  String get firstAgain;

  /// No description provided for @firstDialogue.
  ///
  /// In en, this message translates to:
  /// **'Try the full dialogue'**
  String get firstDialogue;

  /// No description provided for @firstCafeReview.
  ///
  /// In en, this message translates to:
  /// **'At the café · Step by step'**
  String get firstCafeReview;

  /// No description provided for @firstTea.
  ///
  /// In en, this message translates to:
  /// **'Try tea'**
  String get firstTea;

  /// No description provided for @firstCoffee.
  ///
  /// In en, this message translates to:
  /// **'Switch to cappuccino'**
  String get firstCoffee;

  /// No description provided for @firstNext.
  ///
  /// In en, this message translates to:
  /// **'You’ve chosen a drink!'**
  String get firstNext;

  /// No description provided for @firstPriceDone.
  ///
  /// In en, this message translates to:
  /// **'You asked the price!'**
  String get firstPriceDone;

  /// No description provided for @firstStart.
  ///
  /// In en, this message translates to:
  /// **'Start with one word'**
  String get firstStart;

  /// No description provided for @firstOpening.
  ///
  /// In en, this message translates to:
  /// **'One phrase at a time, with the example in front of you.'**
  String get firstOpening;

  /// No description provided for @firstTryReal.
  ///
  /// In en, this message translates to:
  /// **'Try it in conversation'**
  String get firstTryReal;

  /// No description provided for @firstChoose.
  ///
  /// In en, this message translates to:
  /// **'One word at a time · About 1 minute'**
  String get firstChoose;

  /// No description provided for @firstResume.
  ///
  /// In en, this message translates to:
  /// **'Continue step by step'**
  String get firstResume;

  /// No description provided for @firstMemory.
  ///
  /// In en, this message translates to:
  /// **'Try from memory'**
  String get firstMemory;

  /// No description provided for @firstGoal.
  ///
  /// In en, this message translates to:
  /// **'Where should we start?'**
  String get firstGoal;

  /// No description provided for @firstPlan.
  ///
  /// In en, this message translates to:
  /// **'After the basics, you’ll try all three scenes. Pick the first one.'**
  String get firstPlan;

  /// No description provided for @firstBasicsTitle.
  ///
  /// In en, this message translates to:
  /// **'The basics'**
  String get firstBasicsTitle;

  /// No description provided for @firstBasics.
  ///
  /// In en, this message translates to:
  /// **'Start with the basics'**
  String get firstBasics;

  /// No description provided for @firstBasicsWhat.
  ///
  /// In en, this message translates to:
  /// **'Hello and thank you'**
  String get firstBasicsWhat;

  /// No description provided for @firstBasicsGoal.
  ///
  /// In en, this message translates to:
  /// **'Listen, repeat and recognize the meaning of two expressions.'**
  String get firstBasicsGoal;

  /// No description provided for @firstHello.
  ///
  /// In en, this message translates to:
  /// **'Say hello as you arrive.'**
  String get firstHello;

  /// No description provided for @firstThanks.
  ///
  /// In en, this message translates to:
  /// **'Someone helps you. Say thanks.'**
  String get firstThanks;

  /// No description provided for @firstToThanks.
  ///
  /// In en, this message translates to:
  /// **'Learn to say thank you'**
  String get firstToThanks;

  /// No description provided for @firstListen.
  ///
  /// In en, this message translates to:
  /// **'Listen closely'**
  String get firstListen;

  /// No description provided for @firstMeaning.
  ///
  /// In en, this message translates to:
  /// **'What does this mean?'**
  String get firstMeaning;

  /// No description provided for @firstCheck.
  ///
  /// In en, this message translates to:
  /// **'Try listening'**
  String get firstCheck;

  /// No description provided for @firstHint.
  ///
  /// In en, this message translates to:
  /// **'You say it when you arrive.'**
  String get firstHint;

  /// No description provided for @firstCorrect.
  ///
  /// In en, this message translates to:
  /// **'That’s right!'**
  String get firstCorrect;

  /// No description provided for @firstPractised.
  ///
  /// In en, this message translates to:
  /// **'You’ve practised it!'**
  String get firstPractised;

  /// No description provided for @firstReview.
  ///
  /// In en, this message translates to:
  /// **'Review the basics'**
  String get firstReview;

  /// No description provided for @firstSayName.
  ///
  /// In en, this message translates to:
  /// **'Add your name'**
  String get firstSayName;

  /// No description provided for @firstExcuse.
  ///
  /// In en, this message translates to:
  /// **'Get their attention'**
  String get firstExcuse;

  /// No description provided for @firstWhere.
  ///
  /// In en, this message translates to:
  /// **'Ask where the station is'**
  String get firstWhere;

  /// No description provided for @holdTip.
  ///
  /// In en, this message translates to:
  /// **'To reply, press and hold the mic while you speak, then release.'**
  String get holdTip;

  /// No description provided for @quickWords.
  ///
  /// In en, this message translates to:
  /// **'Quick word review'**
  String get quickWords;

  /// No description provided for @newExpression.
  ///
  /// In en, this message translates to:
  /// **'A new expression'**
  String get newExpression;

  /// No description provided for @checkMeaning.
  ///
  /// In en, this message translates to:
  /// **'Check the meaning'**
  String get checkMeaning;

  /// No description provided for @reviewExpression.
  ///
  /// In en, this message translates to:
  /// **'Review this expression'**
  String get reviewExpression;

  /// No description provided for @responseStarter.
  ///
  /// In en, this message translates to:
  /// **'One way to start'**
  String get responseStarter;

  /// No description provided for @otherWording.
  ///
  /// In en, this message translates to:
  /// **'I didn’t recognise that wording. Compare the meaning or try again.'**
  String get otherWording;

  /// No description provided for @compareExample.
  ///
  /// In en, this message translates to:
  /// **'Compare with an example'**
  String get compareExample;

  /// No description provided for @sameIdea.
  ///
  /// In en, this message translates to:
  /// **'Same idea · Continue ungraded'**
  String get sameIdea;

  /// No description provided for @expertIdea.
  ///
  /// In en, this message translates to:
  /// **'In your own words, say “{meaning}”'**
  String expertIdea(String meaning);

  /// No description provided for @exampleResponse.
  ///
  /// In en, this message translates to:
  /// **'Example reply'**
  String get exampleResponse;

  /// No description provided for @acknowledge.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge that your friend is right about this point.'**
  String get acknowledge;

  /// No description provided for @disagree.
  ///
  /// In en, this message translates to:
  /// **'Say politely that you disagree.'**
  String get disagree;

  /// No description provided for @lostBag.
  ///
  /// In en, this message translates to:
  /// **'Explain that your suitcase hasn’t arrived.'**
  String get lostBag;

  /// No description provided for @sceneWords.
  ///
  /// In en, this message translates to:
  /// **'Words for this scene'**
  String get sceneWords;

  /// No description provided for @practicePrefix.
  ///
  /// In en, this message translates to:
  /// **'Say only the words shown'**
  String get practicePrefix;

  /// No description provided for @rehearseWord.
  ///
  /// In en, this message translates to:
  /// **'Say the word'**
  String get rehearseWord;

  /// No description provided for @rehearseLine.
  ///
  /// In en, this message translates to:
  /// **'Say the phrase'**
  String get rehearseLine;

  /// No description provided for @practiceMatch.
  ///
  /// In en, this message translates to:
  /// **'Match the pairs'**
  String get practiceMatch;

  /// No description provided for @practiceBuild.
  ///
  /// In en, this message translates to:
  /// **'Put the words in order'**
  String get practiceBuild;

  /// No description provided for @practiceFill.
  ///
  /// In en, this message translates to:
  /// **'What’s missing?'**
  String get practiceFill;

  /// No description provided for @practiceHear.
  ///
  /// In en, this message translates to:
  /// **'What you’ll hear'**
  String get practiceHear;

  /// No description provided for @practiceRemember.
  ///
  /// In en, this message translates to:
  /// **'Say it from memory'**
  String get practiceRemember;

  /// No description provided for @practiceReveal.
  ///
  /// In en, this message translates to:
  /// **'Show the model'**
  String get practiceReveal;

  /// No description provided for @practiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get practiceTitle;

  /// No description provided for @practiceTry.
  ///
  /// In en, this message translates to:
  /// **'Almost! Try again.'**
  String get practiceTry;

  /// No description provided for @practiceClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get practiceClear;

  /// No description provided for @practiceCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get practiceCheck;

  /// No description provided for @wordFirst.
  ///
  /// In en, this message translates to:
  /// **'First words'**
  String get wordFirst;

  /// No description provided for @wordSpot.
  ///
  /// In en, this message translates to:
  /// **'Which picture matches?'**
  String get wordSpot;

  /// No description provided for @wordRecall.
  ///
  /// In en, this message translates to:
  /// **'How do you say it?'**
  String get wordRecall;

  /// No description provided for @expressThis.
  ///
  /// In en, this message translates to:
  /// **'How would you say “{meaning}”?'**
  String expressThis(String meaning);

  /// No description provided for @debateDoubt.
  ///
  /// In en, this message translates to:
  /// **'You’re not convinced. How would you say so politely?'**
  String get debateDoubt;

  /// No description provided for @debatePrefer.
  ///
  /// In en, this message translates to:
  /// **'Say downtown is more fun.'**
  String get debatePrefer;

  /// No description provided for @debateReason.
  ///
  /// In en, this message translates to:
  /// **'Explain that you can walk everywhere without a car.'**
  String get debateReason;

  /// No description provided for @debatePoint.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge that your friend has a point.'**
  String get debatePoint;

  /// No description provided for @debateCommute.
  ///
  /// In en, this message translates to:
  /// **'Ask what your friend thinks about the commute.'**
  String get debateCommute;

  /// No description provided for @responseAim.
  ///
  /// In en, this message translates to:
  /// **'Your goal'**
  String get responseAim;

  /// No description provided for @abcTitle.
  ///
  /// In en, this message translates to:
  /// **'The ABCs'**
  String get abcTitle;

  /// No description provided for @abcAbout.
  ///
  /// In en, this message translates to:
  /// **'First words in pictures'**
  String get abcAbout;

  /// No description provided for @abcNumbers.
  ///
  /// In en, this message translates to:
  /// **'Numbers'**
  String get abcNumbers;

  /// No description provided for @abcDays.
  ///
  /// In en, this message translates to:
  /// **'Days of the week'**
  String get abcDays;

  /// No description provided for @abcColors.
  ///
  /// In en, this message translates to:
  /// **'Colors'**
  String get abcColors;

  /// No description provided for @abcArrows.
  ///
  /// In en, this message translates to:
  /// **'Directions'**
  String get abcArrows;

  /// No description provided for @abcLearn.
  ///
  /// In en, this message translates to:
  /// **'Meet the words'**
  String get abcLearn;

  /// No description provided for @abcRound.
  ///
  /// In en, this message translates to:
  /// **'Set {index} of {total}'**
  String abcRound(Object index, Object total);

  /// No description provided for @abcPrompt.
  ///
  /// In en, this message translates to:
  /// **'Find the matching word'**
  String get abcPrompt;

  /// No description provided for @abcMeaning.
  ///
  /// In en, this message translates to:
  /// **'What does this word mean?'**
  String get abcMeaning;

  /// No description provided for @abcAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get abcAgain;

  /// No description provided for @abcNext.
  ///
  /// In en, this message translates to:
  /// **'Next set'**
  String get abcNext;

  /// No description provided for @abcBack.
  ///
  /// In en, this message translates to:
  /// **'Choose a topic'**
  String get abcBack;

  /// No description provided for @abcPlay.
  ///
  /// In en, this message translates to:
  /// **'Start playing'**
  String get abcPlay;

  /// No description provided for @abcComplete.
  ///
  /// In en, this message translates to:
  /// **'Set complete!'**
  String get abcComplete;

  /// No description provided for @abcReplay.
  ///
  /// In en, this message translates to:
  /// **'Review the words'**
  String get abcReplay;

  /// No description provided for @abcReview.
  ///
  /// In en, this message translates to:
  /// **'Try once more'**
  String get abcReview;

  /// No description provided for @abcMore.
  ///
  /// In en, this message translates to:
  /// **'Conversation games'**
  String get abcMore;

  /// No description provided for @abcUnlock.
  ///
  /// In en, this message translates to:
  /// **'Complete a Learn stop on your path to unlock phrase games.'**
  String get abcUnlock;

  /// No description provided for @abcLearned.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} words'**
  String abcLearned(Object count, Object total);

  /// No description provided for @abcSpeak.
  ///
  /// In en, this message translates to:
  /// **'Listen to the word'**
  String get abcSpeak;

  /// No description provided for @abcPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous set'**
  String get abcPrevious;

  /// No description provided for @speechReview.
  ///
  /// In en, this message translates to:
  /// **'Mission review'**
  String get speechReview;

  /// No description provided for @ambienceOff.
  ///
  /// In en, this message translates to:
  /// **'Mute background sounds'**
  String get ambienceOff;

  /// No description provided for @ambienceOn.
  ///
  /// In en, this message translates to:
  /// **'Turn background sounds on'**
  String get ambienceOn;

  /// No description provided for @nextCafe.
  ///
  /// In en, this message translates to:
  /// **'Continue to the café'**
  String get nextCafe;

  /// No description provided for @nextMarket.
  ///
  /// In en, this message translates to:
  /// **'Continue to the market'**
  String get nextMarket;

  /// No description provided for @nextName.
  ///
  /// In en, this message translates to:
  /// **'Continue · Introductions'**
  String get nextName;

  /// No description provided for @nextWay.
  ///
  /// In en, this message translates to:
  /// **'Continue · Directions'**
  String get nextWay;

  /// No description provided for @nextScene.
  ///
  /// In en, this message translates to:
  /// **'Continue · {scene}'**
  String nextScene(String scene);

  /// No description provided for @attemptNumber.
  ///
  /// In en, this message translates to:
  /// **'Try {count} of {limit}'**
  String attemptNumber(int count, int limit);

  /// No description provided for @attemptLimit.
  ///
  /// In en, this message translates to:
  /// **'Moving on. You can try this again later.'**
  String get attemptLimit;

  /// No description provided for @practiceLater.
  ///
  /// In en, this message translates to:
  /// **'Practise later'**
  String get practiceLater;

  /// No description provided for @practicePrompt.
  ///
  /// In en, this message translates to:
  /// **'Listen slowly or try again whenever you like.'**
  String get practicePrompt;

  /// No description provided for @reviewReady.
  ///
  /// In en, this message translates to:
  /// **'Practice complete'**
  String get reviewReady;

  /// No description provided for @speechHistory.
  ///
  /// In en, this message translates to:
  /// **'My speaking reviews'**
  String get speechHistory;

  /// No description provided for @speechChecks.
  ///
  /// In en, this message translates to:
  /// **'Understood'**
  String get speechChecks;

  /// No description provided for @speechCorrected.
  ///
  /// In en, this message translates to:
  /// **'Understood on retry'**
  String get speechCorrected;

  /// No description provided for @speechNeedsWork.
  ///
  /// In en, this message translates to:
  /// **'Practise again'**
  String get speechNeedsWork;

  /// No description provided for @speechUnverified.
  ///
  /// In en, this message translates to:
  /// **'Unchecked'**
  String get speechUnverified;

  /// No description provided for @speechSkip.
  ///
  /// In en, this message translates to:
  /// **'Continue without a check'**
  String get speechSkip;

  /// No description provided for @speechMatchNote.
  ///
  /// In en, this message translates to:
  /// **'Short answers are checked against the words recognized. Only assessed phrases have a pronunciation score.'**
  String get speechMatchNote;

  /// No description provided for @speechCheckLater.
  ///
  /// In en, this message translates to:
  /// **'Checking pronunciation…'**
  String get speechCheckLater;

  /// No description provided for @speechNoAssess.
  ///
  /// In en, this message translates to:
  /// **'These recordings couldn’t be checked. Try again when speech checking is available.'**
  String get speechNoAssess;

  /// No description provided for @speechDetails.
  ///
  /// In en, this message translates to:
  /// **'Listen and practise'**
  String get speechDetails;

  /// No description provided for @speechWeakWord.
  ///
  /// In en, this message translates to:
  /// **'Word to practise'**
  String get speechWeakWord;

  /// No description provided for @speechOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Practice without a check'**
  String get speechOnDevice;

  /// No description provided for @speechListenAgain.
  ///
  /// In en, this message translates to:
  /// **'Replay the model slowly'**
  String get speechListenAgain;

  /// No description provided for @speechUngraded.
  ///
  /// In en, this message translates to:
  /// **'Word recognition only'**
  String get speechUngraded;

  /// No description provided for @speechEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier reviews'**
  String get speechEarlier;

  /// No description provided for @speechRest.
  ///
  /// In en, this message translates to:
  /// **'Analysis is paused. You can retry the report later.'**
  String get speechRest;

  /// No description provided for @taleMission.
  ///
  /// In en, this message translates to:
  /// **'Your mission'**
  String get taleMission;

  /// No description provided for @taleListen.
  ///
  /// In en, this message translates to:
  /// **'Replay narration'**
  String get taleListen;

  /// No description provided for @taleStop.
  ///
  /// In en, this message translates to:
  /// **'Stop narration'**
  String get taleStop;

  /// No description provided for @taleNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get taleNext;

  /// No description provided for @taleGoalCafe.
  ///
  /// In en, this message translates to:
  /// **'Order your drink in one short phrase.'**
  String get taleGoalCafe;

  /// No description provided for @taleGoalCafeFull.
  ///
  /// In en, this message translates to:
  /// **'Order a drink and say how you’d like it.'**
  String get taleGoalCafeFull;

  /// No description provided for @taleGoalMarket.
  ///
  /// In en, this message translates to:
  /// **'Ask the price and listen for the answer.'**
  String get taleGoalMarket;

  /// No description provided for @taleGoalMarketFull.
  ///
  /// In en, this message translates to:
  /// **'Ask the price. You decide whether to buy.'**
  String get taleGoalMarketFull;

  /// No description provided for @taleGoalName.
  ///
  /// In en, this message translates to:
  /// **'Introduce yourself by name.'**
  String get taleGoalName;

  /// No description provided for @taleGoalWay.
  ///
  /// In en, this message translates to:
  /// **'Get the passerby’s attention and ask where the station is.'**
  String get taleGoalWay;

  /// No description provided for @taleGoalFirst.
  ///
  /// In en, this message translates to:
  /// **'Greet the person who welcomes you, then thank them for helping.'**
  String get taleGoalFirst;

  /// No description provided for @taleGoalFirstCafe.
  ///
  /// In en, this message translates to:
  /// **'Say hello as you arrive and thank your server for the menu.'**
  String get taleGoalFirstCafe;

  /// No description provided for @taleGoalFirstWay.
  ///
  /// In en, this message translates to:
  /// **'Say hello, then thank them for helping you out.'**
  String get taleGoalFirstWay;

  /// No description provided for @taleInvite.
  ///
  /// In en, this message translates to:
  /// **'You already have plans. Decline or suggest another day.'**
  String get taleInvite;

  /// No description provided for @taleSeat.
  ///
  /// In en, this message translates to:
  /// **'A table opens up. Say hello.'**
  String get taleSeat;

  /// No description provided for @taleHelloWay.
  ///
  /// In en, this message translates to:
  /// **'Someone stops. Say hello.'**
  String get taleHelloWay;

  /// No description provided for @taleThanksMenu.
  ///
  /// In en, this message translates to:
  /// **'Here’s the menu. Say thank you.'**
  String get taleThanksMenu;

  /// No description provided for @taleThanksWay.
  ///
  /// In en, this message translates to:
  /// **'They point the way. Say thank you.'**
  String get taleThanksWay;

  /// No description provided for @taleMenu.
  ///
  /// In en, this message translates to:
  /// **'The menu unfolds… it’s bigger than the table!'**
  String get taleMenu;

  /// No description provided for @taleMap.
  ///
  /// In en, this message translates to:
  /// **'They point out the station. Oh, you were holding the map upside down!'**
  String get taleMap;

  /// No description provided for @taleSmile.
  ///
  /// In en, this message translates to:
  /// **'They slow down. Your hello just started a conversation.'**
  String get taleSmile;

  /// No description provided for @taleWave.
  ///
  /// In en, this message translates to:
  /// **'You get a smile back. You’re finding your feet.'**
  String get taleWave;

  /// No description provided for @taleMenuReady.
  ///
  /// In en, this message translates to:
  /// **'The menu is open. Time to choose.'**
  String get taleMenuReady;

  /// No description provided for @taleOrderWord.
  ///
  /// In en, this message translates to:
  /// **'One word on the menu catches your eye.'**
  String get taleOrderWord;

  /// No description provided for @taleOrderCoffee.
  ///
  /// In en, this message translates to:
  /// **'Fancy a cappuccino? Start with its name.'**
  String get taleOrderCoffee;

  /// No description provided for @taleOrderTea.
  ///
  /// In en, this message translates to:
  /// **'Tea instead? Start with its name.'**
  String get taleOrderTea;

  /// No description provided for @taleTeaChosen.
  ///
  /// In en, this message translates to:
  /// **'Tea it is. Now ask for it politely.'**
  String get taleTeaChosen;

  /// No description provided for @taleChosen.
  ///
  /// In en, this message translates to:
  /// **'You’ve made your choice. Now place the order.'**
  String get taleChosen;

  /// No description provided for @taleWaiter.
  ///
  /// In en, this message translates to:
  /// **'The order pad is open, pencil poised. Your turn!'**
  String get taleWaiter;

  /// No description provided for @taleQuestion.
  ///
  /// In en, this message translates to:
  /// **'They’re waiting for your order.'**
  String get taleQuestion;

  /// No description provided for @taleFoam.
  ///
  /// In en, this message translates to:
  /// **'One cappuccino and, with the first sip, a foam moustache!'**
  String get taleFoam;

  /// No description provided for @taleTea.
  ///
  /// In en, this message translates to:
  /// **'Your tea arrives. There’s even a biscuit on the saucer.'**
  String get taleTea;

  /// No description provided for @taleDrink.
  ///
  /// In en, this message translates to:
  /// **'The drink arrives at the right table. Yours!'**
  String get taleDrink;

  /// No description provided for @taleMarket.
  ///
  /// In en, this message translates to:
  /// **'A label with no price. A good reason to speak up.'**
  String get taleMarket;

  /// No description provided for @talePrice.
  ///
  /// In en, this message translates to:
  /// **'There’s the price. Now you can decide if it’s worth it.'**
  String get talePrice;

  /// No description provided for @taleBag.
  ///
  /// In en, this message translates to:
  /// **'The bag fills up. Now you have to carry it all the way home!'**
  String get taleBag;

  /// No description provided for @taleDecline.
  ///
  /// In en, this message translates to:
  /// **'A smile, and you leave with your hands free.'**
  String get taleDecline;

  /// No description provided for @taleMeet.
  ///
  /// In en, this message translates to:
  /// **'Now you can greet each other by name.'**
  String get taleMeet;

  /// No description provided for @taleWay.
  ///
  /// In en, this message translates to:
  /// **'The route is taking shape. Listen for the first turn.'**
  String get taleWay;

  /// No description provided for @taleRepeat.
  ///
  /// In en, this message translates to:
  /// **'They turn to you. This is your moment.'**
  String get taleRepeat;

  /// No description provided for @taleNeighbour.
  ///
  /// In en, this message translates to:
  /// **'The door opens a little wider. You’ve met your neighbour.'**
  String get taleNeighbour;

  /// No description provided for @taleTaxi.
  ///
  /// In en, this message translates to:
  /// **'The car stops. Next, you’ll need to say where you’re going.'**
  String get taleTaxi;

  /// No description provided for @taleIce.
  ///
  /// In en, this message translates to:
  /// **'One scoop it is. Hard to negotiate with melting ice cream!'**
  String get taleIce;

  /// No description provided for @taleRetry.
  ///
  /// In en, this message translates to:
  /// **'A puzzled look. Try again at your own pace.'**
  String get taleRetry;

  /// No description provided for @taleRetryWord.
  ///
  /// In en, this message translates to:
  /// **'They’re unsure which drink you want. Say its name again.'**
  String get taleRetryWord;

  /// No description provided for @taleDialogue.
  ///
  /// In en, this message translates to:
  /// **'Review the conversation'**
  String get taleDialogue;

  /// No description provided for @taleLater.
  ///
  /// In en, this message translates to:
  /// **'The calendar stays open. You’ve suggested another day.'**
  String get taleLater;

  /// No description provided for @taleBusy.
  ///
  /// In en, this message translates to:
  /// **'You’ve said no this time. You still have someone to call next weekend.'**
  String get taleBusy;

  /// No description provided for @taleRide.
  ///
  /// In en, this message translates to:
  /// **'Change in your pocket, you’ve arrived.'**
  String get taleRide;

  /// No description provided for @taleMeal.
  ///
  /// In en, this message translates to:
  /// **'Your plate is whisked away. And you’d saved room for dessert…'**
  String get taleMeal;

  /// No description provided for @taleClothes.
  ///
  /// In en, this message translates to:
  /// **'One last look in the mirror. You leave with an extra bag.'**
  String get taleClothes;

  /// No description provided for @taleTrain.
  ///
  /// In en, this message translates to:
  /// **'Ticket in hand, you listen for the platform announcement.'**
  String get taleTrain;

  /// No description provided for @taleHelp.
  ///
  /// In en, this message translates to:
  /// **'Someone stopped to help. Now you know where to go.'**
  String get taleHelp;

  /// No description provided for @taleFamily.
  ///
  /// In en, this message translates to:
  /// **'You’ve got the names. Next challenge, keeping the cousins straight!'**
  String get taleFamily;

  /// No description provided for @taleDay.
  ///
  /// In en, this message translates to:
  /// **'Now you know each other’s routines. You’ll have something to talk about tomorrow.'**
  String get taleDay;

  /// No description provided for @taleWork.
  ///
  /// In en, this message translates to:
  /// **'A familiar face at work. The next question will be easier to ask.'**
  String get taleWork;

  /// No description provided for @taleHobby.
  ///
  /// In en, this message translates to:
  /// **'A shared interest, and maybe a date for the calendar.'**
  String get taleHobby;

  /// No description provided for @taleAdvice.
  ///
  /// In en, this message translates to:
  /// **'You put the guidebook away. Some of the best tips never make it into print!'**
  String get taleAdvice;

  /// No description provided for @taleDebate.
  ///
  /// In en, this message translates to:
  /// **'The debate ends with a smile. A rematch over coffee?'**
  String get taleDebate;

  /// No description provided for @taleStory.
  ///
  /// In en, this message translates to:
  /// **'Your audience smiles. That story might make its way around the neighbourhood.'**
  String get taleStory;

  /// No description provided for @taleHome.
  ///
  /// In en, this message translates to:
  /// **'You can picture the sofa by the window. Now to get it through the door!'**
  String get taleHome;

  /// No description provided for @talePost.
  ///
  /// In en, this message translates to:
  /// **'The parcel is on its way. Now to keep the surprise until it gets there.'**
  String get talePost;

  /// No description provided for @taleReturn.
  ///
  /// In en, this message translates to:
  /// **'Problem solved. You hang on to the receipt, just in case.'**
  String get taleReturn;

  /// No description provided for @taleDoctor.
  ///
  /// In en, this message translates to:
  /// **'You leave the doctor’s office knowing what to do once you’re home.'**
  String get taleDoctor;

  /// No description provided for @taleClub.
  ///
  /// In en, this message translates to:
  /// **'The next meeting is in your calendar. Next time, they’ll recognise you!'**
  String get taleClub;

  /// No description provided for @taleLuggage.
  ///
  /// In en, this message translates to:
  /// **'Your suitcase got a longer holiday than you did. At least you know when it’s coming back.'**
  String get taleLuggage;

  /// No description provided for @taleFirstExchange.
  ///
  /// In en, this message translates to:
  /// **'The conversation has started. Play the full dialogue to find out what happens next.'**
  String get taleFirstExchange;

  /// No description provided for @taleGoalTaxi.
  ///
  /// In en, this message translates to:
  /// **'Hail the taxi. The destination can wait.'**
  String get taleGoalTaxi;

  /// No description provided for @taleGoalNeighbour.
  ///
  /// In en, this message translates to:
  /// **'Say you’ve just moved in.'**
  String get taleGoalNeighbour;

  /// No description provided for @taleGoalIce.
  ///
  /// In en, this message translates to:
  /// **'Order an ice cream. Just one for now!'**
  String get taleGoalIce;

  /// No description provided for @audioUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Playback failed. Check your connection and tap the speaker again.'**
  String get audioUnavailable;

  /// No description provided for @labMovement.
  ///
  /// In en, this message translates to:
  /// **'Replay the mouth movement'**
  String get labMovement;

  /// No description provided for @labCourseVoice.
  ///
  /// In en, this message translates to:
  /// **'Course audio'**
  String get labCourseVoice;

  /// No description provided for @labSend.
  ///
  /// In en, this message translates to:
  /// **'Send for a voice check'**
  String get labSend;

  /// No description provided for @labPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Send these recordings together to LangQuest for AI feedback on each phrase. The estimate covers pronunciation in the course language.'**
  String get labPrivacy;

  /// No description provided for @labLocal.
  ///
  /// In en, this message translates to:
  /// **'Compare on this device'**
  String get labLocal;

  /// No description provided for @labCompare.
  ///
  /// In en, this message translates to:
  /// **'Play the example and your voice. How close did you get to the highlighted sound?'**
  String get labCompare;

  /// No description provided for @labSelf.
  ///
  /// In en, this message translates to:
  /// **'My own review'**
  String get labSelf;

  /// No description provided for @labClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get labClear;

  /// No description provided for @labAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get labAgain;

  /// No description provided for @labReady.
  ///
  /// In en, this message translates to:
  /// **'Recordings ready'**
  String get labReady;

  /// No description provided for @labFailed.
  ///
  /// In en, this message translates to:
  /// **'The voice check is unavailable. Compare by ear or try again.'**
  String get labFailed;

  /// No description provided for @labAi.
  ///
  /// In en, this message translates to:
  /// **'AI estimate for this phrase'**
  String get labAi;

  /// No description provided for @labPracticeOnly.
  ///
  /// In en, this message translates to:
  /// **'No microphone. Practise aloud and use the sound buttons to move on.'**
  String get labPracticeOnly;

  /// No description provided for @labOverview.
  ///
  /// In en, this message translates to:
  /// **'Round review'**
  String get labOverview;

  /// No description provided for @labFinish.
  ///
  /// In en, this message translates to:
  /// **'Review my recordings'**
  String get labFinish;

  /// No description provided for @labRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat the round'**
  String get labRepeat;

  /// No description provided for @labTitle.
  ///
  /// In en, this message translates to:
  /// **'Accent Lab'**
  String get labTitle;

  /// No description provided for @labChoose.
  ///
  /// In en, this message translates to:
  /// **'Which accent would you like to try?'**
  String get labChoose;

  /// No description provided for @labOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional. You can change this in Accent Lab. Your lessons stay the same.'**
  String get labOptional;

  /// No description provided for @labPitch.
  ///
  /// In en, this message translates to:
  /// **'Practise how to shape sounds'**
  String get labPitch;

  /// No description provided for @labChange.
  ///
  /// In en, this message translates to:
  /// **'Change accent'**
  String get labChange;

  /// No description provided for @labDevice.
  ///
  /// In en, this message translates to:
  /// **'Device voice'**
  String get labDevice;

  /// No description provided for @labTry.
  ///
  /// In en, this message translates to:
  /// **'Try it'**
  String get labTry;

  /// No description provided for @labReplay.
  ///
  /// In en, this message translates to:
  /// **'Retry missed sounds'**
  String get labReplay;

  /// No description provided for @labIpa.
  ///
  /// In en, this message translates to:
  /// **'Target sound in the International Phonetic Alphabet'**
  String get labIpa;

  /// No description provided for @labNote.
  ///
  /// In en, this message translates to:
  /// **'These examples are just one way of speaking in each region. Synthetic voices may vary.'**
  String get labNote;

  /// No description provided for @episodesPlayed.
  ///
  /// In en, this message translates to:
  /// **'Episodes played'**
  String get episodesPlayed;

  /// No description provided for @gamesAfterEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Phrase games open once you have practised four phrases in your episodes.'**
  String get gamesAfterEpisodes;

  /// No description provided for @episodeEarnedXp.
  ///
  /// In en, this message translates to:
  /// **'+{xp} XP'**
  String episodeEarnedXp(int xp);

  /// No description provided for @episodeEarnedPhrases.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase added to your reviews} other{{count} phrases added to your reviews}}'**
  String episodeEarnedPhrases(int count);

  /// No description provided for @homeReviseTitle.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get homeReviseTitle;

  /// No description provided for @homeHello.
  ///
  /// In en, this message translates to:
  /// **'Hello!'**
  String get homeHello;

  /// No description provided for @homeStartNudge.
  ///
  /// In en, this message translates to:
  /// **'Shall we start?'**
  String get homeStartNudge;

  /// No description provided for @homeContinueNudge.
  ///
  /// In en, this message translates to:
  /// **'Shall we carry on?'**
  String get homeContinueNudge;

  /// No description provided for @homeStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get homeStart;

  /// No description provided for @homeContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get homeContinue;

  /// No description provided for @homeStartWhat.
  ///
  /// In en, this message translates to:
  /// **'Start: {title}'**
  String homeStartWhat(String title);

  /// No description provided for @homeContinueWhat.
  ///
  /// In en, this message translates to:
  /// **'Continue: {title}'**
  String homeContinueWhat(String title);

  /// No description provided for @homePhrases.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase} other{{count} phrases}}'**
  String homePhrases(int count);

  /// No description provided for @homeDue.
  ///
  /// In en, this message translates to:
  /// **'{count} to review'**
  String homeDue(int count);

  /// No description provided for @homePath.
  ///
  /// In en, this message translates to:
  /// **'Pathway'**
  String get homePath;

  /// No description provided for @homePathPlayed.
  ///
  /// In en, this message translates to:
  /// **'{done, plural, =1{1 episode played out of {total}} other{{done} episodes played out of {total}}}'**
  String homePathPlayed(int done, int total);

  /// No description provided for @pathReplayWhat.
  ///
  /// In en, this message translates to:
  /// **'Replay: {title}'**
  String pathReplayWhat(String title);

  /// No description provided for @pathDraftBadge.
  ///
  /// In en, this message translates to:
  /// **'AI · not reviewed'**
  String get pathDraftBadge;

  /// No description provided for @pathDraftMore.
  ///
  /// In en, this message translates to:
  /// **'{notice} Find out more'**
  String pathDraftMore(String notice);

  /// No description provided for @pathGotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get pathGotIt;

  /// No description provided for @homeWeak.
  ///
  /// In en, this message translates to:
  /// **'{count} to say again'**
  String homeWeak(int count);

  /// No description provided for @pathByEar.
  ///
  /// In en, this message translates to:
  /// **'By ear'**
  String get pathByEar;

  /// No description provided for @storySound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get storySound;

  /// No description provided for @storySoundAll.
  ///
  /// In en, this message translates to:
  /// **'Episode sound'**
  String get storySoundAll;

  /// No description provided for @storyStepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String storyStepOf(int step, int total);

  /// No description provided for @firstNoMicShort.
  ///
  /// In en, this message translates to:
  /// **'No mic'**
  String get firstNoMicShort;

  /// No description provided for @writeShort.
  ///
  /// In en, this message translates to:
  /// **'Write'**
  String get writeShort;

  /// No description provided for @skipShort.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipShort;

  /// No description provided for @choicesShort.
  ///
  /// In en, this message translates to:
  /// **'Answers'**
  String get choicesShort;

  /// No description provided for @episodeEarnedShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 phrase} other{+{count} phrases}}'**
  String episodeEarnedShort(int count);

  /// No description provided for @streakShort.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String streakShort(int count);

  /// No description provided for @nextUp.
  ///
  /// In en, this message translates to:
  /// **'Next · Episode {number}'**
  String nextUp(int number);

  /// No description provided for @episodeAgain.
  ///
  /// In en, this message translates to:
  /// **'Replay this episode'**
  String get episodeAgain;

  /// No description provided for @storyOptions.
  ///
  /// In en, this message translates to:
  /// **'Ways to replay'**
  String get storyOptions;

  /// No description provided for @nextOnly.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get nextOnly;

  /// No description provided for @reviewAgainShort.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get reviewAgainShort;

  /// No description provided for @reviewAnswerShort.
  ///
  /// In en, this message translates to:
  /// **'Answer'**
  String get reviewAnswerShort;

  /// No description provided for @reviewCardOf.
  ///
  /// In en, this message translates to:
  /// **'Phrase {step} of {total}'**
  String reviewCardOf(int step, int total);

  /// No description provided for @streakInARow.
  ///
  /// In en, this message translates to:
  /// **'in a row'**
  String get streakInARow;

  /// No description provided for @streakPausedShort.
  ///
  /// In en, this message translates to:
  /// **'Streak paused'**
  String get streakPausedShort;

  /// No description provided for @dayPractised.
  ///
  /// In en, this message translates to:
  /// **'{day}: practised'**
  String dayPractised(String day);

  /// No description provided for @episodesTitle.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get episodesTitle;

  /// No description provided for @chapterOfTotal.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number} of {total}'**
  String chapterOfTotal(int number, int total);

  /// No description provided for @xpCount.
  ///
  /// In en, this message translates to:
  /// **'{xp} XP'**
  String xpCount(int xp);

  /// No description provided for @progressMore.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get progressMore;

  /// No description provided for @progressPhrases.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 phrase already!} other{{count} phrases already!}}'**
  String progressPhrases(int count);

  /// No description provided for @progressStart.
  ///
  /// In en, this message translates to:
  /// **'Your story starts here.'**
  String get progressStart;

  /// No description provided for @progressGoodWeek.
  ///
  /// In en, this message translates to:
  /// **'A good week, {name}.'**
  String progressGoodWeek(String name);

  /// No description provided for @progressGoodWeekPlain.
  ///
  /// In en, this message translates to:
  /// **'A good week.'**
  String get progressGoodWeekPlain;

  /// No description provided for @progressBackAtIt.
  ///
  /// In en, this message translates to:
  /// **'Back at it?'**
  String get progressBackAtIt;

  /// No description provided for @progressGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal: {goal}'**
  String progressGoal(String goal);

  /// No description provided for @phrasesLearning.
  ///
  /// In en, this message translates to:
  /// **'{count} in progress'**
  String phrasesLearning(int count);

  /// No description provided for @phrasesSolid.
  ///
  /// In en, this message translates to:
  /// **'{count} solid'**
  String phrasesSolid(int count);

  /// No description provided for @gamesUnlockSoon.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more phrase: {games} new games!} other{{count} more phrases: {games} new games!}}'**
  String gamesUnlockSoon(int count, int games);

  /// No description provided for @audioLessonNumber.
  ///
  /// In en, this message translates to:
  /// **'Lesson {number}'**
  String audioLessonNumber(int number);

  /// No description provided for @audioLessonShort.
  ///
  /// In en, this message translates to:
  /// **'{phrases, plural, =1{1 phrase} other{{phrases} phrases}} · {minutes} min'**
  String audioLessonShort(int phrases, int minutes);

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String minutesShort(int minutes);

  /// No description provided for @audioMixRecallShort.
  ///
  /// In en, this message translates to:
  /// **'From memory'**
  String get audioMixRecallShort;

  /// No description provided for @audioMixAllShort.
  ///
  /// In en, this message translates to:
  /// **'Listen to all'**
  String get audioMixAllShort;

  /// No description provided for @audioListenTo.
  ///
  /// In en, this message translates to:
  /// **'Listen: {title}'**
  String audioListenTo(String title);

  /// No description provided for @audioVoiceNoteAi.
  ///
  /// In en, this message translates to:
  /// **'The lessons are read by an AI voice.'**
  String get audioVoiceNoteAi;

  /// No description provided for @audioVoiceNoteDevice.
  ///
  /// In en, this message translates to:
  /// **'The lessons are read by your device’s synthetic voice.'**
  String get audioVoiceNoteDevice;

  /// No description provided for @welcomeShort.
  ///
  /// In en, this message translates to:
  /// **'Real situations. Always free.'**
  String get welcomeShort;

  /// No description provided for @storyTalk.
  ///
  /// In en, this message translates to:
  /// **'Conversation'**
  String get storyTalk;

  /// No description provided for @talkWith.
  ///
  /// In en, this message translates to:
  /// **'Conversation with {name}'**
  String talkWith(String name);

  /// Marks a conversation already held that comes back to be said without its model replies. Short: it follows the episode number on one line.
  ///
  /// In en, this message translates to:
  /// **'From memory'**
  String get storyMemory;

  /// Melo's few words on Home when a conversation already held comes back to be said from memory. Six words at most.
  ///
  /// In en, this message translates to:
  /// **'Remember this one?'**
  String get homeMemoryNudge;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
