// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'LangQuest';

  @override
  String get tabHome => 'Accueil';

  @override
  String get tabMissions => 'Missions';

  @override
  String get tabLearn => 'Apprendre';

  @override
  String get tabListen => 'Écouter';

  @override
  String get homePathwayTitle => 'Votre parcours';

  @override
  String homeStepsProgress(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(done, locale: localeName, other: '$done étapes sur $total', one: '1 étape sur $total', zero: '0 étape sur $total');
    return '$_temp0';
  }

  @override
  String pathwayChapterMissions(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done missions terminées sur $total',
      one: '1 mission terminée sur $total',
      zero: '0 mission terminée sur $total',
    );
    return '$_temp0';
  }

  @override
  String get tabProgress => 'Progrès';

  @override
  String get back => 'Retour';

  @override
  String get close => 'Fermer';

  @override
  String get cancel => 'Annuler';

  @override
  String get next => 'Suivant';

  @override
  String get you => 'Vous';

  @override
  String get listen => 'Écouter';

  @override
  String get listenSlowly => 'Lentement';

  @override
  String get listenSlowlySemantics => 'Écouter lentement';

  @override
  String get syntheticVoice => 'Voix de synthèse';

  @override
  String stepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String xpGain(int xp) {
    return '+$xp XP';
  }

  @override
  String languageName(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {'en': 'anglais', 'fr': 'français', 'ru': 'russe', 'other': '$code'});
    return '$_temp0';
  }

  @override
  String fromLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'en': 'à partir de l’anglais',
      'fr': 'à partir du français',
      'ru': 'à partir du russe',
      'other': 'à partir de $code',
    });
    return '$_temp0';
  }

  @override
  String get notNativeReviewed => 'Pas encore relu par des locuteurs natifs';

  @override
  String get draftChapterNotice => 'Chapitre rédigé par IA, pas encore relu par des locuteurs natifs. Il peut contenir des erreurs.';

  @override
  String missionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count missions', one: '1 mission');
    return '$_temp0';
  }

  @override
  String get arrivalSkip => 'Passer';

  @override
  String get arrivalContinue => 'C’est parti';

  @override
  String get arrivalHello => 'Je suis Melo, votre guide pour ce voyage. On fait connaissance ?';

  @override
  String get arrivalOneQuestion => 'Une question avant de commencer.';

  @override
  String get firstNameQuestion => 'Comment vous appelez-vous ?';

  @override
  String get firstNameHint => 'Votre prénom';

  @override
  String get firstNameNote => 'Melo vous appellera par votre prénom. Il reste sur cet appareil.';

  @override
  String get firstNameIntro => 'Voici comment vous vous présenterez :';

  @override
  String get firstNameSetting => 'Votre prénom';

  @override
  String meloHello(String name) {
    return 'Bonjour $name !';
  }

  @override
  String get scriptChoiceTitle => 'Comment l’écrire ?';

  @override
  String get scriptChoiceNote => 'Les lettres latines montrent la prononciation. Vous pourrez changer d’avis à tout moment dans les réglages.';

  @override
  String scriptOwn(String script) {
    String _temp0 = intl.Intl.selectLogic(script, {
      'Cyrl': 'Lettres cyrilliques',
      'Arab': 'Alphabet arabe',
      'Hans': 'Caractères chinois',
      'Hant': 'Caractères chinois',
      'Jpan': 'Écriture japonaise',
      'Kore': 'Hangeul',
      'Grek': 'Lettres grecques',
      'Hebr': 'Lettres hébraïques',
      'Deva': 'Devanagari',
      'other': 'L’écriture du cours',
    });
    return '$_temp0';
  }

  @override
  String scriptOwnFirst(String script) {
    String _temp0 = intl.Intl.selectLogic(script, {
      'Cyrl': 'lettres cyrilliques',
      'Arab': 'alphabet arabe',
      'Hans': 'caractères chinois',
      'Hant': 'caractères chinois',
      'Jpan': 'écriture japonaise',
      'Kore': 'hangeul',
      'Grek': 'lettres grecques',
      'Hebr': 'lettres hébraïques',
      'Deva': 'devanagari',
      'other': 'l’écriture du cours',
    });
    return 'Les deux, $_temp0 en premier';
  }

  @override
  String get scriptLatinFirst => 'Les deux, lettres latines en premier';

  @override
  String get scriptLatin => 'Lettres latines';

  @override
  String scriptSetting(String course) {
    return 'Écriture : $course';
  }

  @override
  String get speakerFormTitle => 'Quelle forme utilisez-vous ?';

  @override
  String get speakerFormHelp => 'Ce choix règle les accords des phrases où vous parlez de vous.';

  @override
  String get speakerCourse => 'Par défaut';

  @override
  String get speakerMale => 'Masculin';

  @override
  String get speakerFemale => 'Féminin';

  @override
  String get settings => 'Réglages';

  @override
  String get switchCourse => 'Changer de cours';

  @override
  String get welcomeTitle => 'Apprenez une langue en la pratiquant';

  @override
  String get welcomeBody => 'De vraies situations et de vrais dialectes, enseignés avant d’être testés. Gratuit : sans abonnement, crédits ni paywall.';

  @override
  String get welcomeLanguageLabel => 'Langue de l’application';

  @override
  String get welcomeContinue => 'Choisir un cours';

  @override
  String get pickCourseTitle => 'Que voulez-vous apprendre ?';

  @override
  String get pickCourseReady => 'Prêts à commencer';

  @override
  String get pickCourseNone => 'Aucun cours ne peut encore être enseigné à partir de cette langue.';

  @override
  String get seeAllCourses => 'Voir les 30 cours';

  @override
  String get courseIncludesTitle => 'Ce que ce cours comprend';

  @override
  String courseIncludesMissions(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count missions', one: '1 mission');
    return 'Parcours de missions ($_temp0)';
  }

  @override
  String get courseIncludesLearn => 'Avant chaque mission : une scène, des cartes de phrases et une séance d’entraînement';

  @override
  String get courseIncludesReview => 'Révision espacée des phrases que vous utilisez';

  @override
  String get courseIncludesVoice => 'Répliques lues par la voix de synthèse du téléphone, quand il en a une pour cette langue';

  @override
  String get courseMissingTitle => 'Ce que ce cours n’a pas encore';

  @override
  String get courseMissingNativeReview => 'La relecture par des locuteurs natifs : le contenu est un brouillon rédigé par IA et peut contenir des erreurs';

  @override
  String get courseMissingConversation => 'La conversation en direct avec les personnages IA';

  @override
  String get courseMissingAudio => 'La bibliothèque audio';

  @override
  String get courseMissingPronunciation => 'Le retour oral sur la prononciation';

  @override
  String get courseMissingVoiceDialect => 'Une voix pour ce dialecte : les voix du téléphone parlent l’arabe standard moderne, qui n’est pas cette variété';

  @override
  String get courseLearnFrom => 'Apprendre à partir de';

  @override
  String get coursePlanned => 'Pas encore disponible. Prévu.';

  @override
  String get courseStart => 'Commencer ce cours';

  @override
  String get courseContinue => 'Continuer ce cours';

  @override
  String get courseLoading => 'Chargement du cours…';

  @override
  String get courseLoadFailed => 'Ce cours n’a pas pu être chargé. Vérifiez votre connexion et réessayez.';

  @override
  String get courseLoadRetry => 'Réessayer';

  @override
  String courseExplanationsIn(String language) {
    return 'Explications en $language';
  }

  @override
  String get homeNextMission => 'Prochaine mission';

  @override
  String get homeViewMission => 'Voir la mission';

  @override
  String get resumeLesson => 'Reprendre la leçon';

  @override
  String homeNextStop(String stop) {
    return 'Ensuite : $stop';
  }

  @override
  String get homeChapterDone => 'Chapitre terminé';

  @override
  String get homeChapterDoneBody => 'Vous avez utilisé toutes les phrases de ce chapitre. La révision les garde vivantes.';

  @override
  String get homeReviewTitle => 'Révision';

  @override
  String reviewsDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count révisions à faire',
      one: '1 révision à faire',
      zero: 'Aucune révision à faire',
    );
    return '$_temp0';
  }

  @override
  String nextReviewAt(String when) {
    return 'Prochaine révision $when';
  }

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count jours d’affilée', one: '1 jour d’affilée');
    return '$_temp0';
  }

  @override
  String get streakPaused => 'Série en pause. Reprenez quand vous voulez.';

  @override
  String chapterLabel(int index) {
    return 'Chapitre $index';
  }

  @override
  String missionLabel(int index) {
    return 'Mission $index';
  }

  @override
  String missionLocked(String title) {
    return 'Terminez d’abord « $title »';
  }

  @override
  String get lockedSemantics => 'verrouillée';

  @override
  String get stopLearn => 'Apprendre';

  @override
  String get stopPractise => 'S’entraîner';

  @override
  String get stopMission => 'Mission';

  @override
  String get stopTalk => 'Parler';

  @override
  String stopsDoneSemantics(int done, int total) {
    return '$done étapes faites sur $total';
  }

  @override
  String pathLearnSubtitle(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases', one: '1 phrase');
    return 'Une scène avec $name, puis $_temp0';
  }

  @override
  String get pathPractiseSubtitle => 'Paires, écoute, phrases à construire';

  @override
  String get pathPractisePairsOnly => 'Associer les paires';

  @override
  String pathMissionSubtitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count échanges', one: '1 échange');
    return '$_temp0 avec $name';
  }

  @override
  String get pathComplete => 'Parcours de mission terminé';

  @override
  String pathStartStop(String stop) {
    return 'Commencer : $stop';
  }

  @override
  String pathLearnPhrases(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases', one: '1 phrase');
    return 'Apprenez $_temp0';
  }

  @override
  String pathPractiseReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count réponses à pratiquer', one: '1 réponse à pratiquer');
    return '$_temp0';
  }

  @override
  String pathContinueStop(String stop) {
    return 'Continuer : $stop';
  }

  @override
  String get pathDoneSemantics => 'fait';

  @override
  String get pathNextSemantics => 'à faire';

  @override
  String sceneTitle(String title) {
    return 'Apprendre · $title';
  }

  @override
  String get sceneYourLine => 'Votre réplique — dites-la à voix haute';

  @override
  String get sceneISaidIt => 'Je l’ai dit';

  @override
  String get sceneLearnPhrases => 'Apprendre les phrases';

  @override
  String speakingSemantics(String name) {
    return '$name parle';
  }

  @override
  String cardsTitle(String title) {
    return 'Nouvelles phrases · $title';
  }

  @override
  String get cardsNextPhrase => 'Phrase suivante';

  @override
  String get cardsPractise => 'S’entraîner';

  @override
  String get noteLabel => 'Remarque';

  @override
  String practiseTitle(String title) {
    return 'S’entraîner · $title';
  }

  @override
  String get pairsPrompt => 'Associez chaque phrase à son sens';

  @override
  String get pairsDone => 'Tout est associé !';

  @override
  String get pairsNextRound => 'Manche suivante';

  @override
  String matchedSemantics(String label) {
    return '$label, associé';
  }

  @override
  String get tilesPrompt => 'Construisez la phrase';

  @override
  String get tilesCheck => 'Vérifier';

  @override
  String get tilesWrong => 'Pas tout à fait — touchez un mot pour le retirer.';

  @override
  String tilesRemoveSemantics(String word) {
    return '$word, retirer';
  }

  @override
  String get startMission => 'Commencer la mission';

  @override
  String missionCue(String name) {
    return '$name dit';
  }

  @override
  String get missionWhatDoYouAnswer => 'Que répondez-vous ?';

  @override
  String missionHowDoYouSay(String meaning) {
    return 'Comment dit-on « $meaning » ?';
  }

  @override
  String get missionWrong => 'Pas tout à fait — pensez à ce que vous avez pratiqué.';

  @override
  String get missionSayIt => 'Dites-le à voix haute';

  @override
  String get missionRecapTitle => 'Ce que vous avez utilisé';

  @override
  String get missionComplete => 'Terminer la mission';

  @override
  String get missionCompleted => 'Mission accomplie !';

  @override
  String missionCompletedNamed(String name) {
    return 'Mission accomplie, $name !';
  }

  @override
  String get missionXpOnce => 'Les XP d’une mission ne comptent qu’une fois ; cette reprise est de l’entraînement.';

  @override
  String missionJoinReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases rejoignent votre révision', one: '1 phrase rejoint votre révision');
    return '$_temp0';
  }

  @override
  String get missionBackToPath => 'Retour au parcours de la mission';

  @override
  String get missionNext => 'Mission suivante';

  @override
  String get missionNotFound => 'Cette mission ne fait pas partie de votre cours actuel.';

  @override
  String get backHome => 'Retour à l’accueil';

  @override
  String get reviewTitle => 'Révision';

  @override
  String get reviewHowDoYouSay => 'Comment dit-on…';

  @override
  String get reviewSayThenShow => 'Dites-le à voix haute, puis affichez la réponse.';

  @override
  String get reviewShowAnswer => 'Voir la réponse';

  @override
  String get reviewAgain => 'À revoir';

  @override
  String get reviewHard => 'Difficile';

  @override
  String get reviewGood => 'Bien';

  @override
  String get reviewEasy => 'Facile';

  @override
  String reviewLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Encore $count', one: 'Encore 1');
    return '$_temp0';
  }

  @override
  String get reviewAllDone => 'Tout est à jour pour aujourd’hui.';

  @override
  String get reviewEmpty => 'Les phrases utilisées en mission reviennent ici, juste avant que vous ne les oubliiez.';

  @override
  String get progressTitle => 'Votre progression';

  @override
  String get xpLabel => 'XP';

  @override
  String get xpNote => 'Les XP mesurent votre pratique, pas votre niveau à l’oral.';

  @override
  String get streakTitle => 'Série';

  @override
  String get thisWeek => 'Cette semaine';

  @override
  String get missionsDoneTitle => 'Missions terminées';

  @override
  String countOfTotal(int done, int total) {
    return '$done sur $total';
  }

  @override
  String get phrasesTitle => 'Phrases';

  @override
  String get phrasesMet => 'Rencontrées en leçon';

  @override
  String get phrasesInReview => 'En révision';

  @override
  String get strengthLearning => 'En apprentissage';

  @override
  String get strengthYoung => 'En progrès';

  @override
  String get strengthSolid => 'Solides';

  @override
  String get strengthNote => 'D’après votre calendrier de révision — pas une note de votre oral.';

  @override
  String get progressEmpty => 'Commencez une mission pour voir votre progression ici.';

  @override
  String get freeTitle => 'Gratuit pour tous';

  @override
  String get freeBody => 'LangQuest n’a ni paywall, ni abonnement, ni crédits, ni compteur d’utilisation.';

  @override
  String get appLanguage => 'Langue de l’application';

  @override
  String get yourCourses => 'Vos cours';

  @override
  String get addCourse => 'Ajouter un cours';

  @override
  String get removeCourse => 'Retirer';

  @override
  String removeCourseTitle(String course) {
    return 'Retirer $course ?';
  }

  @override
  String get reportAllClear => 'Tout était clair : rien à retravailler.';

  @override
  String get reportCardTitle => 'Votre prononciation';

  @override
  String aiResting(DateTime date) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMMd(localeName);
    final String dateString = dateDateFormat.format(date);

    return 'L’IA de LangQuest se repose sur votre compte jusqu’au $dateString. Tout le reste fonctionne comme d’habitude.';
  }

  @override
  String get reportFailed => 'Le bilan n’a pas pu être fait pour l’instant. Vos enregistrements sont gardés jusqu’à la fermeture de l’app.';

  @override
  String reportFirstTry(String band) {
    return 'Premier essai : $band';
  }

  @override
  String reportListening(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'L’IA de LangQuest écoute vos $count enregistrements…',
      one: 'L’IA de LangQuest écoute votre enregistrement…',
    );
    return '$_temp0';
  }

  @override
  String get reportListeningNote => 'Elle écoute une seule fois, toute la mission. Vous pouvez continuer : le bilan vous attendra dans la mission.';

  @override
  String get reportNoSpeech => 'Rien entendu';

  @override
  String get reportNone => 'Pas encore de bilan pour cette mission. Dites ses répliques à voix haute : une IA les écoutera à la fin.';

  @override
  String get reportNote =>
      'Une IA a écouté vos enregistrements ensemble, une seule fois, à la fin. Ses notes sont des estimations, pas des mesures, et elles ne comptent pas dans votre progression.';

  @override
  String reportPhraseSemantics(String phrase, String band) {
    return '$phrase : $band';
  }

  @override
  String get reportPhrases => 'Phrase par phrase';

  @override
  String reportPractise(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Retravailler ces $count phrases', one: 'Retravailler cette phrase');
    return '$_temp0';
  }

  @override
  String get reportRedoIntro => 'Les phrases relevées par votre bilan. Écoutez, puis redites chacune.';

  @override
  String reportRedoSayingTitle(String mission) {
    return 'Retravailler · $mission';
  }

  @override
  String get reportRedoTitle => 'Votre deuxième essai';

  @override
  String get reportRetry => 'Réessayer';

  @override
  String get reportSee => 'Voir mon bilan';

  @override
  String get reportSeeResult => 'Voir le résultat';

  @override
  String get reportTitle => 'Bilan de prononciation';

  @override
  String get reportToWork => 'À travailler';

  @override
  String get reportWentWell => 'Ce qui va bien';

  @override
  String get removeCourseBody => 'Sa progression et ses révisions sur cet appareil sont supprimées. Vos autres cours ne sont pas touchés.';

  @override
  String get yourData => 'Vos données';

  @override
  String get yourDataBody => 'Tout est enregistré sur cet appareil uniquement. Cette version n’a pas de compte.';

  @override
  String get resetAll => 'Tout réinitialiser';

  @override
  String get resetAllTitle => 'Tout réinitialiser ?';

  @override
  String get resetAllBody => 'Tous les cours, révisions, XP et appels de cet appareil sont supprimés, ainsi que votre ville de Balade à Moscou.';

  @override
  String get resetConfirm => 'Réinitialiser';

  @override
  String get activeCourse => 'Actif';

  @override
  String get openSourceLicenses => 'Licences open source';

  @override
  String get catalogTitle => 'Cours';

  @override
  String get catalogSubtitle => '30 cours. De vrais dialectes. Gratuit.';

  @override
  String get catalogSearch => 'Rechercher une langue ou un dialecte';

  @override
  String catalogVersions(int count) {
    return '$count versions';
  }

  @override
  String get catalogChooseVersion => 'Choisissez une version';

  @override
  String get catalogDarija => 'Marocain (darija)';

  @override
  String get catalogLevantine => 'Oriental (levantin)';

  @override
  String get catalogReady => 'Prêt · brouillon';

  @override
  String get catalogPlanned => 'Prévu';

  @override
  String get catalogEnrolled => 'Inscrit';

  @override
  String catalogNoResults(String query) {
    return 'Aucun cours ne correspond à « $query »';
  }

  @override
  String get browseAllCourses => 'Parcourir les 30 cours';

  @override
  String get sceneCafe => 'Café';

  @override
  String get sceneStreet => 'Rue';

  @override
  String get sceneAirport => 'Aéroport';

  @override
  String get sceneMarket => 'Marché';

  @override
  String get sceneHome => 'Maison';

  @override
  String get sceneOffice => 'Bureau';

  @override
  String get sceneTransit => 'En route';

  @override
  String get sceneRestaurant => 'Restaurant';

  @override
  String get sceneGathering => 'Terrasse';

  @override
  String get sceneStation => 'Gare';

  @override
  String get scenePark => 'Parc';

  @override
  String get sceneClinic => 'Clinique';

  @override
  String get accountTitle => 'Compte';

  @override
  String get accountPitch =>
      'Enregistrez vos cours et vos missions terminées dans un compte, et reprenez où vous en étiez sur un autre appareil ou navigateur.';

  @override
  String get accountDeviceOnly =>
      'L’XP d’entraînement et vos révisions restent sur cet appareil : le serveur ne compte l’XP que pour les missions avec une prise de parole qu’il a évaluée, et les enregistrements faits ici ne quittent jamais cet appareil.';

  @override
  String get accountEmail => 'E-mail';

  @override
  String get accountPassword => 'Mot de passe';

  @override
  String get accountSignIn => 'Se connecter';

  @override
  String get accountCreate => 'Créer un compte';

  @override
  String get accountMissingFields => 'Saisissez votre e-mail et un mot de passe.';

  @override
  String get accountConfirmEmail => 'Vérifiez vos e-mails : le lien reçu confirme le compte et vous connecte ici.';

  @override
  String accountSignedInAs(String email) {
    return 'Connecté en tant que $email';
  }

  @override
  String get accountSaving => 'Enregistrement dans votre compte…';

  @override
  String get accountSaved => 'Vos cours et vos missions terminées sont enregistrés dans votre compte.';

  @override
  String get accountSyncFailed => 'Impossible de joindre votre compte. Votre progression reste sur cet appareil et sera enregistrée plus tard.';

  @override
  String get accountTryAgain => 'Réessayer';

  @override
  String accountNotSaved(String courses) {
    return 'Non enregistré dans votre compte : $courses. Une autre langue d’explication de ce cours y est déjà active.';
  }

  @override
  String get accountSignOut => 'Se déconnecter';

  @override
  String get yourDataBodyAccount =>
      'Vos cours et vos missions terminées sont aussi conservés dans votre compte. Tout le reste — XP d’entraînement, révisions, réglages — n’est enregistré que sur cet appareil.';

  @override
  String get yourDataBodySignedOut =>
      'Tout est enregistré uniquement sur cet appareil, sauf si vous vous connectez ci-dessus pour conserver vos cours et vos missions terminées dans un compte.';

  @override
  String get accountExportFailed => 'Impossible d’enregistrer le fichier. Réessayez.';

  @override
  String get accountExport => 'Exporter mes données';

  @override
  String accountExported(String file) {
    return 'Enregistré : $file';
  }

  @override
  String get accountDelete => 'Supprimer mon compte';

  @override
  String get accountDeleteTitle => 'Supprimer votre compte ?';

  @override
  String get accountDeleteBody =>
      'Supprime définitivement votre compte, ainsi que les cours et la progression qui y sont enregistrés. Cette action est irréversible. La progression sur cet appareil reste jusqu’à ce que vous la réinitialisiez.';

  @override
  String accountDeleteType(String word) {
    return 'Tapez $word pour confirmer.';
  }

  @override
  String get accountDeleteWord => 'SUPPRIMER';

  @override
  String get accountDeleted => 'Votre compte a été supprimé.';

  @override
  String get accountDeleteScheduled => 'Votre compte sera supprimé sous 30 jours. Reconnectez-vous pour annuler.';

  @override
  String get recordYourself => 'Enregistrez-vous';

  @override
  String get recordStop => 'Arrêter';

  @override
  String get recordStopSemantics => 'Arrêter l’enregistrement';

  @override
  String get recordingNow => 'Enregistrement en cours';

  @override
  String get recordMyVoice => 'Ma voix';

  @override
  String get recordMyVoiceSemantics => 'Écouter votre enregistrement';

  @override
  String get recordStopPlayingSemantics => 'Arrêter la lecture de votre enregistrement';

  @override
  String get recordAgain => 'Recommencer';

  @override
  String get recordAgainSemantics => 'Enregistrer à nouveau';

  @override
  String get recordTryAgain => 'Réessayer';

  @override
  String get recordStaysOnDevice => 'Votre enregistrement reste sur cet appareil.';

  @override
  String recordCompare(String listen, String mine) {
    return 'Comparez : $listen, puis $mine.';
  }

  @override
  String get recordSilent => 'Je n’ai rien entendu. Vérifiez votre micro et réessayez.';

  @override
  String get recordTooShort => 'Prise trop courte. Maintenez le bouton et parlez dès qu’il devient rouge.';

  @override
  String get recordInterrupted => 'Enregistrement interrompu. Rien n’a été envoyé.';

  @override
  String get recordResend => 'Renvoyer';

  @override
  String get recordFinishing => 'Fin de l’enregistrement…';

  @override
  String get recordBlockedApp => 'Autorisez LangQuest à utiliser le micro, puis réessayez.';

  @override
  String get recordBlocked => 'Le micro est bloqué. Autorisez-le pour ce site, puis réessayez.';

  @override
  String get recordNoMicrophone => 'Aucun micro trouvé.';

  @override
  String get recordFailed => 'L’enregistrement n’a pas fonctionné.';

  @override
  String get recordReplayFailed => 'Lecture impossible. Réessayez ou refaites l’enregistrement.';

  @override
  String get display => 'Affichage';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDevice => 'Appareil';

  @override
  String get textSize => 'Taille du texte';

  @override
  String get textSizeBody => 'En plus de la taille du texte de votre appareil.';

  @override
  String get reduceMotion => 'Réduire les animations';

  @override
  String get reduceMotionBody => 'Les scènes, Melo et les changements de page restent immobiles.';

  @override
  String get reduceMotionDevice => 'Activé dans les réglages de votre appareil.';

  @override
  String get showMascot => 'Afficher Melo, la mascotte';

  @override
  String get showMascotBody => 'Melo vous encourage ; le masquer ne masque rien d’autre.';

  @override
  String get textSmaller => 'Texte plus petit';

  @override
  String get textLarger => 'Texte plus grand';

  @override
  String textSizeValue(String percent) {
    return 'Taille du texte $percent';
  }

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get enterEmailFirst => 'Saisissez d’abord votre adresse e-mail.';

  @override
  String get passwordResetSent => 'Si un compte utilise cette adresse, un e-mail avec un lien pour choisir un nouveau mot de passe arrive.';

  @override
  String get emailConfirmed => 'Adresse e-mail confirmée. Vous êtes connecté à votre compte.';

  @override
  String get emailLinkFailedApp => 'Ce lien a peut-être expiré ou déjà servi. Demandez un nouveau lien et ouvrez-le sur le même appareil.';

  @override
  String get emailLinkFailed =>
      'Ce lien ne peut pas être utilisé : il a peut-être expiré, déjà servi, ou été ouvert dans un autre navigateur que celui qui l’a demandé. Demandez-en un nouveau dans les Réglages.';

  @override
  String get newPasswordTitle => 'Choisissez un nouveau mot de passe';

  @override
  String newPasswordBody(String email) {
    return 'Vous avez ouvert un lien de réinitialisation pour $email.';
  }

  @override
  String get newPasswordLabel => 'Nouveau mot de passe';

  @override
  String get newPasswordSave => 'Enregistrer';

  @override
  String get newPasswordFailed => 'Le mot de passe n’a pas pu être enregistré. Réessayez.';

  @override
  String get later => 'Plus tard';

  @override
  String get passwordChanged => 'Votre mot de passe a été modifié.';

  @override
  String get practiseSayingEntry => 'S’entraîner à dire les phrases';

  @override
  String practiseSayingTitle(String mission) {
    return 'S’entraîner à dire · $mission';
  }

  @override
  String get practiseSayingNote => 'Écoutez, enregistrez-vous, puis comparez. Pas de note : il faudrait un évaluateur de prononciation que ce cours n’a pas.';

  @override
  String get practiseSayingDone => 'Terminé';

  @override
  String get previousPhrase => 'Phrase précédente';

  @override
  String get warmupTitle => 'Essayez votre première phrase';

  @override
  String get warmupBody => 'Écoutez, puis dites-la à voix haute. Rien n’est noté ici.';

  @override
  String get warmupContinue => 'Commencer à apprendre';

  @override
  String get warmupBodyNoVoice => 'Dites-la à voix haute. Rien n’est noté ici.';

  @override
  String get recordChecked => 'LangQuest vérifie ce que vous avez dit ; l’enregistrement n’est pas conservé.';

  @override
  String get recordCheckedKept => 'LangQuest vérifie ce que vous avez dit ; les enregistrements sont conservés selon vos réglages de confidentialité.';

  @override
  String get recordChecking => 'Vérification de ce que vous avez dit…';

  @override
  String get recordCheckFailed => 'Impossible de vérifier cette prise.';

  @override
  String get verdictUnderstood => 'Compris !';

  @override
  String get verdictNotQuite => 'Pas tout à fait';

  @override
  String get verdictNotQuiteHint => 'Écoutez le modèle, puis réessayez.';

  @override
  String get verdictUnsure => 'Je n’ai pas bien compris';

  @override
  String get verdictUnsureHint => 'Réessayez, un peu plus près du micro.';

  @override
  String verdictHeard(String heard) {
    return 'J’ai entendu : « $heard »';
  }

  @override
  String missionSpokenSummary(int understood, int checked) {
    return 'Compris à l’oral : $understood sur $checked';
  }

  @override
  String get practiseSayingNoteChecked =>
      'Écoutez, enregistrez-vous : LangQuest vous dit si ce que vous avez dit a été compris, et Prononciation (IA) estime comment cela sonnait, mot par mot.';

  @override
  String get callIntroTitle => 'Entraînez-vous dans une vraie conversation';

  @override
  String get callIntroBody =>
      'Quelqu’un de cette mission décroche et vous parle dans la langue que vous apprenez. Répondez à voix haute, ou écrivez. Quand vous raccrochez, LangQuest vous dit comment ça s’est passé.';

  @override
  String get callIntroBodyText =>
      'Quelqu’un de cette mission discute avec vous dans la langue que vous apprenez. Quand vous terminez, LangQuest vous dit comment ça s’est passé.';

  @override
  String get callIntroNote => 'Utilise l’IA de LangQuest. Vos enregistrements ne sont pas conservés.';

  @override
  String get callIntroNoteKept => 'Utilise l’IA de LangQuest. Les enregistrements sont conservés selon vos réglages de confidentialité.';

  @override
  String get callStart => 'Appeler';

  @override
  String get callStartText => 'Commencer la discussion';

  @override
  String get callCalling => 'Appel en cours…';

  @override
  String get callFailedUnavailable => 'Les appels en direct ne sont pas encore disponibles pour ce cours.';

  @override
  String get callFailedNetwork => 'L’appel n’a pas abouti. Vérifiez votre connexion et réessayez.';

  @override
  String get callFailedEnded => 'Cet appel est terminé.';

  @override
  String get callTryAgain => 'Réessayer';

  @override
  String callSpeaking(String name) {
    return '$name parle';
  }

  @override
  String callThinking(String name) {
    return '$name réfléchit…';
  }

  @override
  String get callListening => 'Je vous écoute…';

  @override
  String get callYourTurnVoice => 'À vous : touchez le micro et répondez';

  @override
  String get callYourTurnText => 'À vous : écrivez votre réponse';

  @override
  String get callTalk => 'Parler';

  @override
  String get callSend => 'Envoyer';

  @override
  String get callCancelTake => 'Annuler';

  @override
  String get callType => 'Écrire plutôt';

  @override
  String get callTypeHint => 'Écrivez votre réponse…';

  @override
  String get callHangUp => 'Raccrocher';

  @override
  String get callEndChat => 'Terminer la discussion';

  @override
  String get callHint => 'Indice';

  @override
  String get callRepeat => 'Répéter';

  @override
  String get callSlower => 'Plus lentement';

  @override
  String get callTranslate => 'Traduire';

  @override
  String get callGoals => 'Objectifs';

  @override
  String callGoalDone(String goal) {
    return '$goal : fait';
  }

  @override
  String callGoalProbably(String goal) {
    return '$goal : sans doute fait';
  }

  @override
  String callGoalNotYet(String goal) {
    return '$goal : pas encore';
  }

  @override
  String get callNoSpeech => 'Je n’ai rien entendu. Réessayez, un peu plus près du micro.';

  @override
  String get callTurnFailed => 'Ça n’est pas passé. Réessayez.';

  @override
  String callSaidGoodbye(String name) {
    return '$name vous a dit au revoir. Raccrochez pour voir comment ça s’est passé.';
  }

  @override
  String get callEnding => 'On raccroche… LangQuest regarde comment ça s’est passé.';

  @override
  String get callEndedTitle => 'Appel terminé';

  @override
  String get callChatEndedTitle => 'Discussion terminée';

  @override
  String callGoalsMet(int met, int total) {
    return 'Objectifs atteints : $met sur $total';
  }

  @override
  String get callNextTime => 'La prochaine fois, essayez';

  @override
  String callYouSaid(String text) {
    return 'Vous avez dit : « $text »';
  }

  @override
  String get callNotEvaluated => 'LangQuest n’a pas pu évaluer cet appel : rien n’a été compté.';

  @override
  String get callAgain => 'Rappeler';

  @override
  String get callYou => 'Vous';

  @override
  String get callReplayLine => 'Réécouter cette réplique';

  @override
  String get callHeardYou => 'Écoute de votre réponse…';

  @override
  String get pathTalkSubtitle => 'Un appel en direct : utilisez ce que vous avez appris, à voix haute';

  @override
  String get pathTalkSubtitleText => 'Une discussion en direct : utilisez ce que vous avez appris';

  @override
  String get missionTryLiveCall => 'Essayez-le dans un appel en direct';

  @override
  String courseIncludesLiveCalls(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count personnages IA', one: 'le personnage IA du cours');
    return 'Des appels en direct avec $_temp0, à l’oral ou par écrit (avec un compte gratuit)';
  }

  @override
  String get courseIncludesSpokenCheck =>
      'Vos réponses orales vérifiées : LangQuest vous dit si vous avez été compris, et une IA estime votre prononciation mot par mot (avec un compte gratuit)';

  @override
  String get courseMissingPronunciationScore => 'Une note de prononciation mesurée : l’avis de l’IA est une estimation, pas une mesure acoustique';

  @override
  String get courseLimitedForDialect =>
      'La reconnaissance vocale et les voix IA restent limitées pour ce dialecte (pas encore relues par des locuteurs natifs)';

  @override
  String get listenAiVoiceSemantics => 'Écouter (voix IA)';

  @override
  String get listenSlowlyAiVoiceSemantics => 'Écouter lentement (voix IA)';

  @override
  String get tabAudio => 'Audio';

  @override
  String get audioLibraryTitle => 'Leçons audio';

  @override
  String get audioLibraryBody =>
      'Chaque leçon avance en quatre temps : vous écoutez, vous répétez, vous retrouvez de mémoire, puis vous tenez votre rôle dans la conversation.';

  @override
  String get audioReadByAi => 'Lue par une voix IA';

  @override
  String get audioReadByDevice => 'Lue par la voix de votre appareil';

  @override
  String audioLessonMeta(int phrases, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(phrases, locale: localeName, other: '$phrases phrases', one: '1 phrase');
    return '$_temp0 · environ $minutes min';
  }

  @override
  String get audioListened => 'Écoutée';

  @override
  String get audioLessonLabel => 'Leçon audio';

  @override
  String audioIntro(String mission) {
    return '$mission. Écoutez la conversation.';
  }

  @override
  String get audioPhrasesIntro => 'Maintenant, phrase par phrase. Écoutez, puis dites-la à voix haute.';

  @override
  String get audioOutro => 'C’est la fin de la leçon. Bravo !';

  @override
  String get audioSectionConversation => 'Écouter';

  @override
  String get audioSectionPhrases => 'Répéter';

  @override
  String get audioYourTurn => 'À vous : dites-la';

  @override
  String get audioPlay => 'Lecture';

  @override
  String get audioPause => 'Pause';

  @override
  String get audioNextLine => 'Réplique suivante';

  @override
  String get audioPreviousLine => 'Réplique précédente';

  @override
  String get audioSlowly => 'Lentement';

  @override
  String get audioTurns => 'Temps pour répéter';

  @override
  String get audioFinished => 'Leçon terminée';

  @override
  String get audioPlayAgain => 'Réécouter';

  @override
  String get audioYou => 'Vous';

  @override
  String courseIncludesAudioLessons(String voice) {
    return 'Des leçons audio lues par $voice';
  }

  @override
  String get courseVoiceAi => 'une voix IA';

  @override
  String get courseIncludesAiClips => 'Des phrases lues par une voix IA';

  @override
  String get courseVoiceWithAccount => 'Des extraits lus par une voix IA pour les missions prises en charge, avec un compte gratuit';

  @override
  String get courseMissingLineAudio => 'Des extraits audio pour les phrases du cours';

  @override
  String get courseVoiceDevice => 'la voix de votre appareil';

  @override
  String get courseMissingAudioRecorded => 'De l’audio enregistré par des locuteurs natifs';

  @override
  String get courseIncludesAiVoiceDialect => 'Une voix IA pour ce dialecte (avec un compte gratuit)';

  @override
  String get tabSpeak => 'Converser';

  @override
  String get speakTitle => 'Parlez avec les gens d’ici';

  @override
  String get speakBody =>
      'Des conversations libres avec les personnages du cours, à l’oral ou par écrit. Utilisez ce que vous avez appris ; demandez un indice quand vous en avez besoin.';

  @override
  String get speakNoCharacters => 'Aucun personnage n’est encore publié pour ce cours.';

  @override
  String speakCall(String name) {
    return 'Appeler $name';
  }

  @override
  String callFreeTitle(String name) {
    return 'Appeler $name';
  }

  @override
  String get callFreeBody =>
      'Une conversation libre, dans la langue que vous apprenez, sur la vie de tous les jours. Répondez à voix haute, ou écrivez. Quand vous raccrochez, LangQuest vous dit comment ça s’est passé.';

  @override
  String get callFreeBodyText =>
      'Une discussion libre, dans la langue que vous apprenez, sur la vie de tous les jours. Quand vous terminez, LangQuest vous dit comment ça s’est passé.';

  @override
  String get missionAnswerOutLoud => 'Répondez à voix haute';

  @override
  String get missionAnswerOutLoudHint => 'Dites votre réponse : LangQuest la vérifie. Ou choisissez-la ci-dessus.';

  @override
  String get missionAnsweredOutLoud => 'Répondu à voix haute';

  @override
  String get reviewSayItChecked => 'Dites-la à voix haute : LangQuest la vérifie, puis montre la réponse. Ou affichez-la vous-même.';

  @override
  String get reviewSuggested => 'suggéré';

  @override
  String get progressSpeakingTitle => 'À l’oral';

  @override
  String get progressUnderstood => 'Prises comprises (vérifiées par LangQuest)';

  @override
  String get progressCalls => 'Appels en direct';

  @override
  String progressCallsValue(int calls, int minutes) {
    return '$calls · $minutes min';
  }

  @override
  String get progressLessons => 'Leçons audio écoutées jusqu’au bout';

  @override
  String get progressCanDoTitle => 'Ce que vous savez faire';

  @override
  String get progressCanDoNote => 'Mesuré par LangQuest à partir de vos réponses à voix haute, de vos missions et de vos appels.';

  @override
  String get progressCanDoEmpty =>
      'Rien de mesuré pour l’instant. Répondez à voix haute dans une mission ou appelez un personnage : ce que vous savez faire apparaîtra ici.';

  @override
  String get progressCanDoFailed => 'Impossible de charger ce que vous savez faire.';

  @override
  String get masteryEmerging => 'En émergence';

  @override
  String get masteryPracticed => 'Pratiqué';

  @override
  String get masteryIndependent => 'Autonome';

  @override
  String get masteryDurable => 'Acquis durablement';

  @override
  String get masteryHintEmerging => 'Vous l’avez essayé avec de l’aide.';

  @override
  String get masteryHintPracticed => 'Vous y arrivez avec quelques indices.';

  @override
  String get masteryHintIndependent => 'Vous l’avez fait sans aide en conversation.';

  @override
  String get masteryHintDurable => 'Vous l’avez fait sans aide plusieurs fois, sur plusieurs semaines.';

  @override
  String progressEvidenceCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count observations', one: '1 observation');
    return '$_temp0';
  }

  @override
  String progressSkillLabel(String skill, String level, int step, String evidence) {
    return '$skill : $level, étape $step sur 4, $evidence';
  }

  @override
  String get progressHowMeasured => 'Comment c’est mesuré';

  @override
  String get progressHowMeasuredNote =>
      'Chaque niveau repose sur ce que LangQuest a observé, et sur la fréquence et la date des observations. Moins d’observations, moins de certitude. Les niveaux du CECR (A1, A2…) décrivent la compétence, pas votre niveau : ce n’est pas un certificat.';

  @override
  String get callNothingSaid => 'Vous avez raccroché avant de répondre : il n’y avait rien à évaluer. Rappelez quand vous voulez.';

  @override
  String get callPhrasesTitle => 'Des phrases qui peuvent servir';

  @override
  String get callPhrases => 'Phrases';

  @override
  String get speakRecentCalls => 'Appels récents';

  @override
  String speakRecordLabel(String name, String date, String duration) {
    return 'Appel avec $name, $date, $duration';
  }

  @override
  String speakRecordCorrections(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count corrections', one: '1 correction');
    return '$_temp0';
  }

  @override
  String get callRecordConversation => 'La conversation';

  @override
  String get callRecordYou => 'Vous';

  @override
  String get callRecordKept => 'Gardé sur cet appareil seulement. « Tout réinitialiser » le supprime.';

  @override
  String get callRecordDelete => 'Supprimer cet appel';

  @override
  String get callRecordDeleteTitle => 'Supprimer cet appel ?';

  @override
  String get callRecordDeleteBody => 'Sa transcription et ses corrections sont supprimées de cet appareil.';

  @override
  String get callRecordDeleteConfirm => 'Supprimer';

  @override
  String get callRecordMissing => 'Cet appel n’est plus sur cet appareil.';

  @override
  String pathTalkLocked(String name) {
    return 'Un appel en direct avec $name : avec un compte gratuit';
  }

  @override
  String get pathTalkLockedNoName => 'Un appel en direct : avec un compte gratuit';

  @override
  String get missionLiveCallAccount => 'Pratiquer en appel direct (compte gratuit)';

  @override
  String get callExplain => 'Expliquer';

  @override
  String get callExample => 'Exemple';

  @override
  String get callExplanation => 'Explication';

  @override
  String get micHelpTitle => 'Comment autoriser le micro';

  @override
  String get micHelpAppIos => 'Ouvrez Réglages › Confidentialité et sécurité › Microphone. Activez LangQuest, puis maintenez à nouveau le micro appuyé.';

  @override
  String get micHelpIos =>
      'Sur iPhone ou iPad (Safari) : touchez « aA » à gauche de l’adresse, puis Réglages du site web › Microphone › Autoriser. Si Safari ne demande jamais : Réglages de l’iPhone › Safari › Microphone › Demander. Puis touchez de nouveau Enregistrer.';

  @override
  String get micHelpAppAndroid =>
      'Ouvrez Paramètres › Applications › LangQuest › Autorisations › Microphone. Autorisez l’accès pendant l’utilisation de l’application, puis réessayez.';

  @override
  String get micHelpAndroid =>
      'Sur Android (Chrome) : touchez l’icône à gauche de l’adresse (cadenas ou réglages), puis Autorisations › Micro › Autoriser. Puis touchez de nouveau Enregistrer.';

  @override
  String get micHelpDesktop =>
      'Sur un ordinateur : cliquez sur l’icône à gauche de l’adresse (cadenas ou réglages), mettez Micro sur Autoriser, puis réessayez.';

  @override
  String get callMicBlocked => 'Le micro est bloqué : vous pouvez écrire vos réponses. Autorisez-le pour parler.';

  @override
  String pronunciationScore(int score) {
    return '$score/100';
  }

  @override
  String get pronunciationNativeLike => 'Comme un natif';

  @override
  String get pronunciationClearAccent => 'Clair, avec un accent';

  @override
  String get pronunciationHard => 'Difficile à comprendre';

  @override
  String get pronunciationOffTarget => 'Ce n’était pas la phrase';

  @override
  String get pronunciationNoSpeech => 'Je n’ai rien entendu. Vérifiez votre micro et réessayez.';

  @override
  String get pronunciationWordGood => 'bien';

  @override
  String get pronunciationWordUnclear => 'pas clair';

  @override
  String get pronunciationWordToWork => 'à travailler';

  @override
  String get pronunciationWordMissing => 'manquant';

  @override
  String pronunciationWordLabel(String word, String status) {
    return '$word : $status';
  }

  @override
  String pronunciationSounds(String heard, String expected) {
    return 'Entendu /$heard/ · attendu /$expected/';
  }

  @override
  String get pronunciationNote => 'Une estimation de l’IA qui a écouté votre enregistrement, pas une mesure. Elle ne compte pas dans votre progression.';

  @override
  String get readAloud => 'Lire à voix haute';

  @override
  String get readAloudSetting => 'Lire les exercices à voix haute';

  @override
  String get readAloudSettingBody =>
      'À chaque exercice : son contexte et sa question dans votre langue, lus par une voix IA naturelle, puis la phrase avec la voix du cours.';

  @override
  String get soundEffectsSetting => 'Effets sonores';

  @override
  String get soundEffectsSettingBody => 'De courts sons quand vous répondez, associez des cartes ou finissez une mission. Jamais pendant un enregistrement.';

  @override
  String get placeSoundsSetting => 'Ambiance sonore';

  @override
  String get placeSoundsSettingBody =>
      'Le bruit discret de chaque lieu pendant une conversation : un café, une rue, une gare. Plus doux quand quelqu’un parle, et jamais pendant un enregistrement.';

  @override
  String get placeSoundsMute => 'Couper l’ambiance sonore';

  @override
  String get placeSoundsUnmute => 'Remettre l’ambiance sonore';

  @override
  String get realExamplesButton => 'Exemples réels';

  @override
  String get realExamplesButtonSemantics => 'Exemples réels de cette phrase, tirés de Tatoeba';

  @override
  String get realExamplesTitle => 'Exemples réels';

  @override
  String realExamplesIntro(String phrase) {
    return 'Des phrases écrites par des contributeurs de Tatoeba qui utilisent « $phrase ».';
  }

  @override
  String realExamplesAttested(String phrase) {
    return '« $phrase » est elle-même une phrase de Tatoeba : on la dit vraiment ainsi.';
  }

  @override
  String get realExamplesRecording => 'Enregistrement natif';

  @override
  String get realExamplesRecordingSemantics => 'Écouter l’enregistrement d’un locuteur natif';

  @override
  String realExamplesBy(String id, String author) {
    return 'Tatoeba nº $id par $author';
  }

  @override
  String realExamplesById(String id) {
    return 'Tatoeba nº $id';
  }

  @override
  String realExamplesRecordingBy(String author, String license) {
    return 'Enregistrement : $author · $license';
  }

  @override
  String get realExamplesRegion => 'Tatoeba n’indique pas de quel pays vient une phrase : un exemple peut employer les mots d’une autre région.';

  @override
  String realExamplesCredit(String license, String date) {
    return 'Tiré de Tatoeba (tatoeba.org), phrases sous licence $license, export du $date.';
  }

  @override
  String courseIncludesRealExamples(int attested, int total) {
    return '$attested phrases sur $total trouvées telles quelles dans Tatoeba, un recueil de phrases réelles, avec des exemples réels à lire';
  }

  @override
  String get recordSignInToCheck => 'Faites vérifier ce que vous avez dit et votre prononciation : créez un compte gratuit';

  @override
  String get recordAndCompare => 'Enregistrer et comparer';

  @override
  String get continueWithoutRecording => 'Continuer sans enregistrer';

  @override
  String get useMicrophone => 'Utiliser le micro';

  @override
  String get missionYourReply => 'Votre réponse';

  @override
  String get speakToContinue => 'Dites-le à voix haute pour continuer';

  @override
  String speakTryAgain(int tries, int max) {
    return 'Pas encore tout à fait : réessayez ($tries sur $max)';
  }

  @override
  String get speakCantNow => 'Impossible de parler maintenant';

  @override
  String get speakCantNowDone => 'Les étapes orales sont en pause pendant 15 minutes.';

  @override
  String get speakSignUpTitle => 'Appelez les personnages de ce cours';

  @override
  String get speakSignUpBody =>
      'Des appels en direct avec les personnages IA du cours, à la voix ou par écrit, avec des corrections après chaque appel. Gratuit : il suffit d’un compte, pour garder vos appels et vos progrès.';

  @override
  String get speakSignUpButton => 'Créer un compte gratuit pour appeler';

  @override
  String get speakSignUpAlready => 'Vous en avez un ? Connectez-vous';

  @override
  String get adminModelsEntry => 'Modèles d’IA (admin)';

  @override
  String get adminModelsEntryBody => 'Quel modèle fait quoi, et le changer';

  @override
  String get adminModelsTitle => 'Modèles d’IA';

  @override
  String get adminModelsIntro =>
      'Chaque tâche de l’IA, le modèle qui la fait (puis ses remplaçants, essayés dans l’ordre), et pour quels cours. Un changement est testé sur-le-champ avant d’être enregistré, et s’applique en une minute.';

  @override
  String get adminModelsAllCourses => 'Tous les cours';

  @override
  String get adminModelsDefault => 'par défaut';

  @override
  String get adminModelsChanged => 'changé par un admin';

  @override
  String adminModelsFallbacks(String models) {
    return 'Ensuite : $models';
  }

  @override
  String adminModelsVoice(String voice) {
    return 'Voix : $voice';
  }

  @override
  String get adminModelsChange => 'Changer';

  @override
  String get adminModelsReadOnly => 'Non modifiable ici';

  @override
  String get adminModelsScope => 'Pour';

  @override
  String get adminModelsPrimary => 'Modèle';

  @override
  String get adminModelsFallbacksField => 'Remplaçants (séparés par des virgules, dans l’ordre)';

  @override
  String get adminModelsVoiceField => 'Voix';

  @override
  String get adminModelsVoiceDefault => 'La voix par défaut du cours';

  @override
  String get adminModelsSave => 'Tester et enregistrer';

  @override
  String get adminModelsSaved => 'Enregistré : tests réussis.';

  @override
  String adminModelsFailed(String reason) {
    return 'Non enregistré : $reason';
  }

  @override
  String get adminModelsLoadFailed => 'Impossible de charger les modèles. Êtes-vous connecté en tant qu’admin ?';

  @override
  String get adminTask_character_dialogue => 'Appels : ce que dit le personnage';

  @override
  String get adminTask_learner_evaluation => 'Appels : le bilan après l’appel';

  @override
  String get adminTask_source_explanation => 'Appels : Traduire, Indice, Expliquer, Exemple';

  @override
  String get adminTask_scene_planning => 'Appels : préparer la scène';

  @override
  String get adminTask_meaning_assessment => 'Réponses orales : le sens a-t-il été compris ?';

  @override
  String get adminTask_pronunciation_feedback => 'Note de prononciation (écoute par IA)';

  @override
  String get adminTask_speech_recognition => 'Parole en texte (vos prises, les appels)';

  @override
  String get adminTask_speech_synthesis => 'Voix IA du serveur (narrateur, appels, phrases sans clip intégré)';

  @override
  String get adminTask_language_quality_check => 'Vérifie que chaque phrase de l’IA est dans la bonne langue';

  @override
  String get adminTask_content_generation => 'Usine à contenu : rédaction des cours';

  @override
  String get adminTask_transcription_alignment => 'Audiothèque : transcriptions';

  @override
  String get adminTask_pronunciation_assessment => 'Note acoustique de prononciation (Azure, non configuré)';

  @override
  String get adminTask_realtime_conversation => 'Chaîne des appels vocaux (parole en texte, dialogue, voix)';

  @override
  String get practiceListenPrompt => 'Écoutez. Qu’est-ce que ça veut dire ?';

  @override
  String get practiceReadPrompt => 'Qu’est-ce que ça veut dire ?';

  @override
  String get practiceReversePrompt => 'Laquelle dit cela ?';

  @override
  String get practiceGapPrompt => 'Complétez la phrase';

  @override
  String get practiceRight => 'C’est bien ça !';

  @override
  String get practiceNext => 'Continuer';

  @override
  String get practiceGapSemantics => 'mot manquant';

  @override
  String practiceWrongSemantics(String option) {
    return '$option, pas celle-ci';
  }

  @override
  String practiceRightSemantics(String option) {
    return '$option, bonne réponse';
  }

  @override
  String get practiceHearPrompt => 'Écoutez. Laquelle avez-vous entendue ?';

  @override
  String get practiceTrueFalsePrompt => 'Est-ce bien ce que ça veut dire ?';

  @override
  String get practiceYes => 'Oui';

  @override
  String get practiceNo => 'Non';

  @override
  String get practiceBuildByEarPrompt => 'Écoutez, puis reconstituez la phrase';

  @override
  String get practiceTypePrompt => 'Écrivez cette phrase';

  @override
  String get practiceTypeHint => 'Écrivez ici';

  @override
  String get practiceShowAnswer => 'Voir la réponse';

  @override
  String get practiceWrong => 'Pas tout à fait';

  @override
  String get practiceComesBack => 'Elle reviendra à la fin.';

  @override
  String get practiceEarlier => 'D’une mission précédente';

  @override
  String get practiceOnceMore => 'Encore une fois';

  @override
  String get practiceAccents => 'C’est ça. Attention aux accents.';

  @override
  String get practiceTypo => 'C’est ça, à une lettre près : vérifiez l’orthographe.';

  @override
  String get practiceDoneTitle => 'Entraînement terminé';

  @override
  String get practiceDoneAllRight => 'Tout juste du premier coup.';

  @override
  String practiceDoneScore(int right, int total) {
    return '$right sur $total justes du premier coup';
  }

  @override
  String get practiceRevisitTitle => 'À revoir';

  @override
  String chapterProgress(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done missions terminées sur $total',
      one: '1 mission terminée sur $total',
      zero: 'Aucune mission terminée sur $total',
    );
    return '$_temp0';
  }

  @override
  String get missionDone => 'Terminée';

  @override
  String phrasesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases', one: '1 phrase');
    return '$_temp0';
  }

  @override
  String missionOf(int index, int total) {
    return 'Mission $index sur $total';
  }

  @override
  String get pathMoreWays => 'D’autres façons de s’entraîner';

  @override
  String get pathAudioLesson => 'Leçon audio';

  @override
  String get pathPlayGames => 'Jouer aux mini-jeux';

  @override
  String get literalLabel => 'Mot à mot';

  @override
  String get pronunciationLabel => 'Prononciation';

  @override
  String get audioMixesTitle => 'Mélanges';

  @override
  String get audioMixLabel => 'Mélange';

  @override
  String get audioMixRecallTitle => 'Rappel de mémoire';

  @override
  String audioMixRecallBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phrases déjà apprises, demandées de mémoire',
      one: '1 phrase déjà apprise, demandée de mémoire',
    );
    return '$_temp0';
  }

  @override
  String get audioMixConversationsTitle => 'Toutes les conversations';

  @override
  String audioMixConversationsBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conversations à la suite, juste pour écouter',
      one: '1 conversation, juste pour écouter',
    );
    return '$_temp0';
  }

  @override
  String audioAboutMinutes(int minutes) {
    return 'Environ $minutes min';
  }

  @override
  String audioTimeLeft(int minutes) {
    return 'encore $minutes min environ';
  }

  @override
  String get audioSectionRecall => 'De mémoire';

  @override
  String get audioSectionRolePlay => 'Votre rôle';

  @override
  String get audioRecallIntro => 'Maintenant, de mémoire. Vous entendez un sens : dites la phrase avant la voix.';

  @override
  String get audioRolePlayIntro => 'À présent, tenez votre rôle dans la conversation. Dites vos répliques à voix haute, puis écoutez pour vérifier.';

  @override
  String audioSayCue(String meaning) {
    return 'Dites : $meaning';
  }

  @override
  String get audioMixConversationsIntro => 'Toutes les conversations du cours, l’une après l’autre. Écoutez simplement.';

  @override
  String get audioMixRecallIntro => 'De mémoire, les phrases que vous avez apprises. Dites chacune avant la voix.';

  @override
  String get audioYourTurnRecall => 'À vous : dites-la de mémoire';

  @override
  String get gamesTitle => 'Mini-jeux';

  @override
  String gamesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Une autre façon de retrouver les $count phrases que vous avez apprises. Chaque mission en ajoute.',
      one: 'Une autre façon de retrouver la phrase que vous avez apprise.',
    );
    return '$_temp0';
  }

  @override
  String homeGamesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Jouez avec les $count phrases que vous connaissez',
      one: 'Jouez avec 1 phrase que vous connaissez',
    );
    return '$_temp0';
  }

  @override
  String get gamesNeedPhrases => 'Les jeux se jouent avec les phrases que vous avez apprises. Apprenez les premières : ils s’ouvrent aussitôt.';

  @override
  String get gameMemoryName => 'Paires de lanternes';

  @override
  String get gameMemoryPitch => 'Chaque phrase et son sens se cachent sous les lanternes. Trouvez les paires.';

  @override
  String get gameMemoryHint => 'Retournez deux lanternes : une phrase et son sens restent allumés.';

  @override
  String gameMemoryHidden(int index) {
    return 'Lanterne $index, non retournée';
  }

  @override
  String gameMemoryResult(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Toutes les paires en $count coups', one: 'Toutes les paires en 1 coup');
    return '$_temp0';
  }

  @override
  String gameMemoryDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count phrases retrouvées avec leur sens.',
      one: '1 phrase retrouvée avec son sens.',
    );
    return '$_temp0';
  }

  @override
  String gameMovesSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count coups', one: '1 coup');
    return '$_temp0';
  }

  @override
  String get gameQuickName => 'Du tac au tac';

  @override
  String get gameQuickPitch => 'Une phrase, un sens : oui ou non ? Le plus possible avant la fin du temps.';

  @override
  String gameQuickRules(int seconds) {
    return 'Vous voyez une phrase et un sens. Est-ce bien ce qu’elle veut dire ? Répondez au plus grand nombre en $seconds secondes. Une erreur montre le bon sens.';
  }

  @override
  String gameQuickResult(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bonnes réponses',
      one: '1 bonne réponse',
      zero: 'Aucune bonne réponse cette fois',
    );
    return '$_temp0';
  }

  @override
  String gameQuickDetail(int answered, int streak) {
    return 'Sur $answered réponses. Plus longue série sans erreur : $streak.';
  }

  @override
  String gameQuickMeans(String meaning) {
    return 'Cela veut dire : $meaning';
  }

  @override
  String gameRightSemantics(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count bonnes réponses', one: '1 bonne réponse');
    return '$_temp0';
  }

  @override
  String gameSecondsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count secondes restantes', one: '1 seconde restante');
    return '$_temp0';
  }

  @override
  String gameStreak(int count) {
    return '$count d’affilée';
  }

  @override
  String get gameEarName => 'À l’oreille';

  @override
  String get gameEarPitch => 'Une phrase est dite. Retrouvez-la parmi celles écrites.';

  @override
  String gameEarResult(int right, int total) {
    return '$right sur $total reconnues à l’oreille';
  }

  @override
  String get gameDashName => 'Phrases chrono';

  @override
  String get gameDashPitch => 'Remettez les mots de chaque phrase dans l’ordre, contre la montre.';

  @override
  String get gameDashRules =>
      'Vous recevez un sens et les mots de sa phrase, mêlés à un intrus. Remettez-les dans l’ordre. Le chrono tourne jusqu’à la dernière phrase juste.';

  @override
  String gameDashResult(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases en $time', one: '1 phrase en $time');
    return '$_temp0';
  }

  @override
  String gameTimeSemantics(String time) {
    return 'Temps : $time';
  }

  @override
  String gameBestMoves(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Votre record : $count coups', one: 'Votre record : 1 coup');
    return '$_temp0';
  }

  @override
  String gameBestRight(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Votre record : $count bonnes réponses', one: 'Votre record : 1 bonne réponse');
    return '$_temp0';
  }

  @override
  String gameBestTime(String time) {
    return 'Votre record : $time';
  }

  @override
  String get gameStart => 'Commencer';

  @override
  String get gamePlayAgain => 'Rejouer';

  @override
  String get gameBackToGames => 'Retour aux jeux';

  @override
  String get gameNewRecord => 'Nouveau record';

  @override
  String get courseIncludesGames => 'Des mini-jeux avec les phrases que vous avez apprises';

  @override
  String get tabPlay => 'Jouer';

  @override
  String get stopPlay => 'Jouer';

  @override
  String pathPlaySubtitle(String game) {
    return '$game, avec les phrases de cette mission';
  }

  @override
  String practicePlayNext(String game) {
    return 'Jouer : $game';
  }

  @override
  String get gameMissionDetail => 'À présent, utilisez ces phrases dans la mission.';

  @override
  String get gamesEmptyTitle => 'Jouez avec ce que vous apprenez';

  @override
  String get gamesLearnFirst => 'Apprendre mes premières phrases';

  @override
  String get gamesInMissions => 'Chaque mission a aussi sa propre manche, à son étape Jouer.';

  @override
  String get passcodeTitle => 'LangQuest est en test';

  @override
  String get passcodeBody =>
      'Entrez le code d\'accès que l\'on vous a donné pour ouvrir l\'application. Chaque appareil reçoit son propre compte de test : les appels en direct et la vérification de la prononciation marchent tout de suite.';

  @override
  String get passcodeField => 'Code d\'accès';

  @override
  String get passcodeShow => 'Afficher le code';

  @override
  String get passcodeHide => 'Masquer le code';

  @override
  String get passcodeOpen => 'Ouvrir LangQuest';

  @override
  String passcodeWrong(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Encore $count essais', one: 'Encore 1 essai');
    return 'Ce n\'est pas le bon code. $_temp0 avant une pause de 8 heures.';
  }

  @override
  String passcodeLocked(String time) {
    return 'Trop d\'essais incorrects depuis cette connexion. Vous pourrez réessayer après $time.';
  }

  @override
  String get passcodeUnreachable => 'Impossible de joindre LangQuest. Vérifiez votre connexion et réessayez.';

  @override
  String get passcodeClosed => 'Les tests sont fermés pour le moment.';

  @override
  String get passcodeEmpty => 'Entrez d\'abord le code.';

  @override
  String get testerAccessTitle => 'Accès de test sur cet appareil';

  @override
  String get testerAccessBody => 'Cet appareil a son propre compte de test, ouvert avec le code d\'accès. Votre progression y est enregistrée.';

  @override
  String get testerLock => 'Verrouiller l\'application sur cet appareil';

  @override
  String get testerLockBody =>
      'Le code d\'accès sera de nouveau demandé. Un nouveau compte de test commencera alors ; ce que vous avez appris reste sur cet appareil.';

  @override
  String get briefingMeet => 'Qui vous allez rencontrer';

  @override
  String get briefingYouWillSay => 'Ce que vous saurez dire';

  @override
  String get briefingEnter => 'Entrer dans la scène';

  @override
  String get homeComingUp => 'La suite de l’histoire';

  @override
  String homeWithCharacter(String name) {
    return 'avec $name';
  }

  @override
  String get journeyLevel => 'Quel est votre niveau ?';

  @override
  String get journeyHint => 'Le point de départ et les indices s’adaptent à votre réponse.';

  @override
  String get journeyBeginner => 'Je débute';

  @override
  String get journeyBasics => 'Je connais quelques mots';

  @override
  String get journeyChat => 'Je peux discuter';

  @override
  String get journeyExpert => 'Niveau expert';

  @override
  String get journeyLevel0 => 'Des mots en images, puis des phrases';

  @override
  String get journeyLevel1 => 'Un rappel de mots, puis un modèle';

  @override
  String get journeyLevel2 => 'Un dialogue avec des indices au besoin';

  @override
  String get journeyLevel3 => 'Exprimer une idée avec vos mots';

  @override
  String get journeyGoal => 'Votre priorité ?';

  @override
  String get journeyEveryday => 'La vie quotidienne';

  @override
  String get journeyPeople => 'Faire des rencontres';

  @override
  String get journeyTravel => 'Voyager';

  @override
  String get journeyTime => 'Mon rythme quotidien';

  @override
  String get journeyStart => 'Entrer dans l’histoire';

  @override
  String get journeyEdit => 'Personnaliser mon parcours';

  @override
  String get journeyExplore => 'Explorer les lieux';

  @override
  String get journeyFocus => 'À reprendre à l’oral';

  @override
  String get journeyIndependent => 'Réponses comprises sans modèle';

  @override
  String get journeyTrial => 'Essayer sans modèle';

  @override
  String get journeyScript => 'Voir le dialogue';

  @override
  String get journeyMore => 'Comprendre la phrase';

  @override
  String get journeySummary => 'Bilan de la scène';

  @override
  String get journeyChoices => 'Afficher les réponses';

  @override
  String get journeyTranslate => 'Afficher le sens';

  @override
  String get journeyHold => 'Maintenir pour parler';

  @override
  String get journeyRelease => 'Relâchez pour envoyer';

  @override
  String get journeyReleaseLocal => 'Relâchez pour valider';

  @override
  String get journeyOpen => 'Ouverture du micro…';

  @override
  String get journeySend => 'Envoyer';

  @override
  String get journeyKeep => 'Valider';

  @override
  String get journeyRestart => 'Refaire';

  @override
  String get journeySent => 'Réponse enregistrée';

  @override
  String get journeyStop => 'Arrêter et envoyer';

  @override
  String get journeyStopLocal => 'Arrêter et valider';

  @override
  String get journeyByEar => 'Écoutez, puis répondez avec vos mots.';

  @override
  String get journeyMemory => 'Répondez de mémoire';

  @override
  String get journeyReveal => 'Voir un exemple';

  @override
  String get journeyChallenge => 'À vous de choisir';

  @override
  String get journeyAskAgain => 'Faire répéter';

  @override
  String get journeyNext => 'Poursuivre l’histoire';

  @override
  String get journeyDialogue => 'Écoutez la question. Choisissez, puis dites votre réponse à voix haute.';

  @override
  String get journeyFirst => 'Pour commencer';

  @override
  String get journeyMode => 'S’entraîner en silence';

  @override
  String get journeyRecordLocal => 'Enregistrement local uniquement';

  @override
  String get journeyWelcome => 'Entrez dans la conversation';

  @override
  String get journeyWelcomeBody =>
      'Rencontrez quelqu’un, écoutez sa question et répondez à votre façon. À chaque scène, vous aurez un peu moins besoin du modèle.';

  @override
  String get journeyOrder => 'Un deuxième verre pour un ami. Cette fois, choisissez ce qui lui ferait plaisir.';

  @override
  String get journeyBuy => 'Vous revenez au marché. Le prix vous convient ?';

  @override
  String get journeyInvite => 'Une invitation de dernière minute. Vous avez déjà un engagement. Déclinez ou proposez un autre jour.';

  @override
  String get journeyCup => 'Commande prête';

  @override
  String get journeyPurchased => 'Achat conclu';

  @override
  String get journeyDeclined => 'Vous avez décliné poliment.';

  @override
  String get journeyRescheduled => 'C’est bon pour dimanche !';

  @override
  String get journeyShift => 'Changer de réponse';

  @override
  String get journeyTryAgain => 'Redemandez plus lentement';

  @override
  String get journeyTakeAway => 'À votre tour de parler';

  @override
  String get journeyChange => 'Changer';

  @override
  String get journeyFree => 'Répondez librement';

  @override
  String get journeyMemoryGoal => 'Donnez un détail personnel, puis posez une question en retour.';

  @override
  String get journeyNoviceGoal => 'Reprenez la phrase en changeant un détail.';

  @override
  String get journeyHardGoal => 'Justifiez votre choix, proposez une autre solution et vérifiez que vous vous êtes compris.';

  @override
  String get journeySkip => 'Passer à la suite';

  @override
  String get journeyStages => 'Mon parcours';

  @override
  String get journeyOptional => 'Cartes et jeux en option';

  @override
  String get journeySteps0 => 'Répondre à quelqu’un';

  @override
  String get journeySteps1 => 'Relancer l’échange';

  @override
  String get journeySteps2 => 'Faire des projets';

  @override
  String get journeySteps3 => 'Résoudre un imprévu';

  @override
  String get journeySteps4 => 'Tenir une conversation';

  @override
  String get journeyFreeMeet => 'Dites votre prénom et demandez celui de la personne en face de vous.';

  @override
  String get journeyFreeCafe => 'Commandez autre chose et précisez une préférence, par exemple la taille.';

  @override
  String get journeyFreeMarket => 'Le prix dépasse votre budget. Proposez un autre prix ou déclinez poliment.';

  @override
  String get journeyFreeTime => 'Le rendez-vous ne vous convient plus. Proposez un autre jour et confirmez l’heure.';

  @override
  String get journeyFreeDirections => 'Vous avez manqué la dernière indication. Faites répéter puis vérifiez où tourner.';

  @override
  String get journeyFreeLuggage => 'On vous présente la mauvaise valise. Décrivez la vôtre et demandez la livraison.';

  @override
  String get journeyFreeDebate => 'Donnez votre point de vue, puis trouvez un point d’accord avec votre interlocuteur.';

  @override
  String get journeyFreeStory => 'Racontez ce qui s’est passé en trois étapes et demandez un avis.';

  @override
  String get journeyAsked => 'Demandes de répétition';

  @override
  String get journeyPerformance => 'Essais en autonomie';

  @override
  String get journeyExplained => 'Sur le modèle de';

  @override
  String get journeyActual => 'À votre rythme, sans note. Cet essai reste sur cet appareil.';

  @override
  String get journeyCompare => 'Votre réponse exprime-t-elle la même idée ?';

  @override
  String get journeyGotIt => 'Oui, j’ai réussi';

  @override
  String get journeyPracticeAgain => 'À retravailler';

  @override
  String get journeySelf => 'Réponses autoévaluées';

  @override
  String get storyPick => 'Que voulez-vous faire en premier ?';

  @override
  String get storyChoose => 'Les trois scènes sont au programme. Choisissez la première.';

  @override
  String get storyCafe => 'Commander au café';

  @override
  String get storyMeet => 'Faire connaissance';

  @override
  String get storyWay => 'Trouver mon chemin';

  @override
  String get storyShort => 'Première conversation · 2 min environ';

  @override
  String storyMeetWho(Object name) {
    return 'Rencontrer $name';
  }

  @override
  String storyTryWho(Object name) {
    return 'Essayer avec $name';
  }

  @override
  String storyAt(Object name) {
    return 'Au café avec $name';
  }

  @override
  String storyAct(Object number) {
    return 'Épisode $number';
  }

  @override
  String get storyOpen => 'Écouter une réponse';

  @override
  String get storyListen => 'Écouter';

  @override
  String get storyAgain => 'Réécouter';

  @override
  String get storyVoice => 'Voix IA';

  @override
  String get storyPickDrink => 'Changer de boisson';

  @override
  String get storyReply => 'Choisir une réponse';

  @override
  String get storyStart => 'Écoutez un exemple, puis essayez.';

  @override
  String get storyNote => 'Suivez le modèle, puis répondez de mémoire.';

  @override
  String get storySwap => 'Gardez la formule de politesse, puis changez la boisson.';

  @override
  String get storyGuide => 'Le sens';

  @override
  String get storyTyped => 'À l’écrit';

  @override
  String get storyLocal => 'À l’oral · autoévaluation';

  @override
  String get storyHelped => 'Avec un indice';

  @override
  String get storySolo => 'Sans indice';

  @override
  String get storyRead => 'Avec le modèle';

  @override
  String get storyWin => 'Vous avez tenu l’échange !';

  @override
  String get storyOrderDone => 'Votre boisson est prête !';

  @override
  String get storyKey => 'Une phrase à retenir';

  @override
  String get storyTryOther => 'Une autre façon de répondre';

  @override
  String get storyRetry => 'Réessayer sans indice';

  @override
  String get storyBack => 'Continuer mon histoire';

  @override
  String get storyPrep => 'Échauffement · 30 s';

  @override
  String get storyPractice => 'Réécoutez une question et répondez sans lire.';

  @override
  String get storyLesson => 'Conversation complète';

  @override
  String get storyMismatch => 'La phrase diffère du modèle. Réessayez ou consultez les réponses.';

  @override
  String get storyModel => 'Voir la réponse';

  @override
  String get storyListenPlan => 'Commandez une boisson, puis précisez votre choix.';

  @override
  String get storyMarketPlan => 'Demandez le prix des fruits, puis décidez si vous en achetez.';

  @override
  String get storyMarket => 'Au marché';

  @override
  String get storySmallTalk => 'Dites votre prénom et apprenez à connaître la personne en face de vous.';

  @override
  String get storyReplay => 'Rejouer la scène';

  @override
  String get storyLead => 'À vous de lancer la conversation.';

  @override
  String get storyHoldTip => 'À vous de répondre';

  @override
  String get storyMute => 'Couper le son';

  @override
  String get storyUnmute => 'Activer le son';

  @override
  String storyGoTo(Object city) {
    return 'Partir à $city';
  }

  @override
  String get storyCityMoscow => 'Moscou';

  @override
  String get storyCityBeijing => 'Pékin';

  @override
  String get storyModelType => 'Écrivez la phrase du modèle, en alphabet latin ou dans l’écriture d’origine.';

  @override
  String get firstWord => 'Ma boisson';

  @override
  String get firstCafeGoal => 'Commencez par le nom de votre boisson. Un mot suffit.';

  @override
  String get firstPriceGoal => 'Apprenez à demander le prix. Écoutez ensuite la réponse.';

  @override
  String get firstRepeat => 'Écoutez et répétez';

  @override
  String get firstShort => 'Une petite phrase';

  @override
  String get firstOneMore => 'Ajoutez « s’il vous plaît »';

  @override
  String get firstCup => 'Précisez la quantité';

  @override
  String get firstMilk => 'Ajoutez du lait';

  @override
  String get firstTry => 'Passer à la phrase';

  @override
  String firstPartner(Object name) {
    return 'Avec $name';
  }

  @override
  String get firstUse => 'À vous de jouer';

  @override
  String get firstAsk => 'Demandez le prix';

  @override
  String get firstThen => 'Dites la même phrase';

  @override
  String get firstNoMic => 'Je l’ai dit sans micro';

  @override
  String get firstAgain => 'Répéter encore';

  @override
  String get firstDialogue => 'Essayer le dialogue complet';

  @override
  String get firstCafeReview => 'Au café · Pas à pas';

  @override
  String get firstTea => 'Essayer le thé';

  @override
  String get firstCoffee => 'Revenir au cappuccino';

  @override
  String get firstNext => 'Vous avez choisi votre boisson !';

  @override
  String get firstPriceDone => 'Vous avez demandé le prix !';

  @override
  String get firstStart => 'Commencer par un mot';

  @override
  String get firstOpening => 'Une phrase à la fois, avec le modèle sous les yeux.';

  @override
  String get firstTryReal => 'Essayer en situation';

  @override
  String get firstChoose => 'Un mot à la fois · Environ 1 min';

  @override
  String get firstResume => 'Continuer pas à pas';

  @override
  String get firstMemory => 'Essayer de mémoire';

  @override
  String get firstGoal => 'Par quoi commencer ?';

  @override
  String get firstPlan => 'Après les bases, vous vivrez les trois scènes. Choisissez la première.';

  @override
  String get firstBasicsTitle => 'Les bases';

  @override
  String get firstBasics => 'Commencer par les bases';

  @override
  String get firstBasicsWhat => 'Bonjour et merci';

  @override
  String get firstBasicsGoal => 'Écoutez, répétez puis retrouvez le sens de ces deux expressions.';

  @override
  String get firstHello => 'Vous arrivez. Dites bonjour.';

  @override
  String get firstThanks => 'On vous aide. Dites merci.';

  @override
  String get firstToThanks => 'Apprendre à dire merci';

  @override
  String get firstListen => 'À l’écoute';

  @override
  String get firstMeaning => 'Que veut dire cette expression ?';

  @override
  String get firstCheck => 'Reconnaître à l’oreille';

  @override
  String get firstHint => 'On le dit en arrivant.';

  @override
  String get firstCorrect => 'C’est ça !';

  @override
  String get firstPractised => 'Bien joué !';

  @override
  String get firstReview => 'Revoir les bases';

  @override
  String get firstSayName => 'Ajoutez votre prénom';

  @override
  String get firstExcuse => 'Attirez son attention';

  @override
  String get firstWhere => 'Demandez où est la gare';

  @override
  String get holdTip => 'Maintenez le micro pendant que vous parlez, puis relâchez.';

  @override
  String get quickWords => 'Rappel express';

  @override
  String get newExpression => 'Une nouvelle expression';

  @override
  String get checkMeaning => 'Vérifier le sens';

  @override
  String get reviewExpression => 'Revoir l’expression';

  @override
  String get responseStarter => 'Un début possible';

  @override
  String get otherWording => 'Je n’ai pas reconnu cette formulation. Comparez le sens ou réessayez.';

  @override
  String get compareExample => 'Comparer avec un exemple';

  @override
  String get sameIdea => 'Même idée · Continuer sans note';

  @override
  String expertIdea(String meaning) {
    return 'À vous de reformuler « $meaning »';
  }

  @override
  String get exampleResponse => 'Exemple de réponse';

  @override
  String get acknowledge => 'Reconnaissez que votre ami a raison sur ce point.';

  @override
  String get disagree => 'Dites poliment que vous n’êtes pas du même avis.';

  @override
  String get lostBag => 'Expliquez que votre valise n’est pas arrivée.';

  @override
  String get sceneWords => 'Les mots de la scène';

  @override
  String get practicePrefix => 'Dites seulement les mots affichés';

  @override
  String get rehearseWord => 'Dites le mot';

  @override
  String get rehearseLine => 'Dites la phrase';

  @override
  String get practiceMatch => 'Associez les paires';

  @override
  String get practiceBuild => 'Remettez dans l’ordre';

  @override
  String get practiceFill => 'Quel mot manque ?';

  @override
  String get practiceHear => 'Ce que vous allez entendre';

  @override
  String get practiceRemember => 'Dites-le de mémoire';

  @override
  String get practiceReveal => 'Voir le modèle';

  @override
  String get practiceTitle => 'Entraînement';

  @override
  String get practiceTry => 'Presque ! Essayez encore.';

  @override
  String get practiceClear => 'Tout effacer';

  @override
  String get practiceCheck => 'Vérifier';

  @override
  String get wordFirst => 'Les premiers mots';

  @override
  String get wordSpot => 'Quelle image correspond ?';

  @override
  String get wordRecall => 'Comment le dire ?';

  @override
  String expressThis(String meaning) {
    return 'Comment dire « $meaning » ?';
  }

  @override
  String get debateDoubt => 'Vous avez des doutes. Comment le dire poliment ?';

  @override
  String get debatePrefer => 'Dites que le centre-ville est plus sympa.';

  @override
  String get debateReason => 'Expliquez qu’on peut tout faire à pied, sans voiture.';

  @override
  String get debatePoint => 'Reconnaissez que votre ami marque un point.';

  @override
  String get debateCommute => 'Demandez-lui son avis sur les trajets domicile-travail.';

  @override
  String get responseAim => 'Votre objectif';

  @override
  String get abcTitle => 'Les ABC';

  @override
  String get abcAbout => 'Les premiers mots en images';

  @override
  String get abcNumbers => 'Nombres';

  @override
  String get abcDays => 'Jours de la semaine';

  @override
  String get abcColors => 'Couleurs';

  @override
  String get abcArrows => 'Directions';

  @override
  String get abcLearn => 'Découvrez ces mots';

  @override
  String abcRound(Object index, Object total) {
    return 'Série $index sur $total';
  }

  @override
  String get abcPrompt => 'Trouvez le bon mot';

  @override
  String get abcMeaning => 'Quel est le sens de ce mot ?';

  @override
  String get abcAgain => 'Réessayez';

  @override
  String get abcNext => 'Série suivante';

  @override
  String get abcBack => 'Choisir un thème';

  @override
  String get abcPlay => 'À vous de jouer';

  @override
  String get abcComplete => 'Série réussie !';

  @override
  String get abcReplay => 'Revoir les mots';

  @override
  String get abcReview => 'À revoir';

  @override
  String get abcMore => 'Jeux de conversation';

  @override
  String get abcUnlock => 'Terminez une leçon du parcours pour débloquer les jeux de phrases.';

  @override
  String abcLearned(Object count, Object total) {
    return '$count mots sur $total';
  }

  @override
  String get abcSpeak => 'Écouter le mot';

  @override
  String get abcPrevious => 'Série précédente';

  @override
  String get speechReview => 'Bilan de mission';

  @override
  String get ambienceOff => 'Couper l’ambiance sonore';

  @override
  String get ambienceOn => 'Remettre l’ambiance sonore';

  @override
  String get nextCafe => 'Continuer au café';

  @override
  String get nextMarket => 'Continuer au marché';

  @override
  String get nextName => 'Continuer · Les présentations';

  @override
  String get nextWay => 'Continuer · Les directions';

  @override
  String nextScene(String scene) {
    return 'Continuer · $scene';
  }

  @override
  String attemptNumber(int count, int limit) {
    return 'Essai $count sur $limit';
  }

  @override
  String get attemptLimit => 'On avance. Vous pourrez réessayer plus tard.';

  @override
  String get practiceLater => 'À reprendre';

  @override
  String get practicePrompt => 'Réécoutez au ralenti ou réessayez quand vous voulez.';

  @override
  String get reviewReady => 'Entraînement terminé';

  @override
  String get speechHistory => 'Mes bilans oraux';

  @override
  String get speechChecks => 'Réponses comprises';

  @override
  String get speechCorrected => 'Compris après un nouvel essai';

  @override
  String get speechNeedsWork => 'À revoir';

  @override
  String get speechUnverified => 'Non vérifié';

  @override
  String get speechSkip => 'Continuer sans validation';

  @override
  String get speechMatchNote => 'Les mots courts sont comparés à ce que le micro a reconnu. Seules les phrases évaluées ont une note de prononciation.';

  @override
  String get speechCheckLater => 'Prononciation en cours d’analyse…';

  @override
  String get speechNoAssess => 'Ces prises n’ont pas pu être vérifiées. Réessayez avec une connexion au service vocal.';

  @override
  String get speechDetails => 'Écouter et retravailler';

  @override
  String get speechWeakWord => 'Mot à reprendre';

  @override
  String get speechOnDevice => 'Entraînement sans vérification';

  @override
  String get speechListenAgain => 'Réécouter le modèle au ralenti';

  @override
  String get speechUngraded => 'Reconnaissance des mots uniquement';

  @override
  String get speechEarlier => 'Bilans précédents';

  @override
  String get speechRest => 'Analyse en pause. Vous pourrez relancer le bilan plus tard.';

  @override
  String get taleMission => 'Votre mission';

  @override
  String get taleListen => 'Réécouter le récit';

  @override
  String get taleStop => 'Arrêter le récit';

  @override
  String get taleNext => 'À suivre';

  @override
  String get taleGoalCafe => 'Commandez votre boisson en une petite phrase.';

  @override
  String get taleGoalCafeFull => 'Commandez une boisson et précisez comment vous la voulez.';

  @override
  String get taleGoalMarket => 'Demandez le prix et écoutez la réponse.';

  @override
  String get taleGoalMarketFull => 'Demandez le prix. À vous de décider si vous achetez.';

  @override
  String get taleGoalName => 'Présentez-vous avec votre prénom.';

  @override
  String get taleGoalWay => 'Attirez l’attention du passant et demandez où se trouve la gare.';

  @override
  String get taleGoalFirst => 'Saluez la personne qui vous accueille. Remerciez-la pour son aide.';

  @override
  String get taleGoalFirstCafe => 'Un bonjour en arrivant, un merci pour la carte.';

  @override
  String get taleGoalFirstWay => 'Dites bonjour, puis merci pour le coup de main.';

  @override
  String get taleInvite => 'Vous avez déjà des projets. Déclinez ou proposez un autre jour.';

  @override
  String get taleSeat => 'Une table se libère. Dites bonjour.';

  @override
  String get taleHelloWay => 'Un passant s’arrête. Dites bonjour.';

  @override
  String get taleThanksMenu => 'La carte arrive. Dites merci.';

  @override
  String get taleThanksWay => 'On vous montre le chemin. Dites merci.';

  @override
  String get taleMenu => 'La carte se déplie… elle est plus grande que la table !';

  @override
  String get taleMap => 'On vous montre la gare sur le plan. Ah, vous teniez le plan à l’envers !';

  @override
  String get taleSmile => 'Le pas ralentit. Votre bonjour vient de lancer la conversation.';

  @override
  String get taleWave => 'Un sourire en retour. Vous voilà en terrain connu.';

  @override
  String get taleMenuReady => 'La carte est ouverte. À vous de choisir.';

  @override
  String get taleOrderWord => 'Sur la carte, un mot vous fait envie.';

  @override
  String get taleOrderCoffee => 'Le cappuccino vous tente ? Commencez par son nom.';

  @override
  String get taleOrderTea => 'Plutôt un thé ? Commencez par son nom.';

  @override
  String get taleTeaChosen => 'Le thé l’emporte. Il ne reste qu’à le demander poliment.';

  @override
  String get taleChosen => 'Le choix est fait. Il reste à passer commande.';

  @override
  String get taleWaiter => 'Le carnet est ouvert, le crayon en l’air. À vous !';

  @override
  String get taleQuestion => 'On attend votre commande.';

  @override
  String get taleFoam => 'Un cappuccino et, à la première gorgée, une moustache de mousse !';

  @override
  String get taleTea => 'Le thé arrive. Il y a même un petit biscuit sur la soucoupe.';

  @override
  String get taleDrink => 'Votre commande arrive à la bonne table. La vôtre !';

  @override
  String get taleMarket => 'Une étiquette sans prix. Voilà une bonne raison de parler.';

  @override
  String get talePrice => 'Le prix est annoncé. À vous de décider si ça vaut le coup.';

  @override
  String get taleBag => 'Le sac se remplit. Il va falloir le porter jusqu’à la maison !';

  @override
  String get taleDecline => 'Un sourire, et vous repartez les mains libres.';

  @override
  String get taleMeet => 'Maintenant, vous pourrez vous saluer par vos prénoms.';

  @override
  String get taleWay => 'Le chemin se précise. Écoutez bien le premier virage.';

  @override
  String get taleRepeat => 'Votre interlocuteur se tourne vers vous. C’est le moment.';

  @override
  String get taleNeighbour => 'La porte s’ouvre un peu plus. Vous avez fait connaissance.';

  @override
  String get taleTaxi => 'La voiture s’arrête. La prochaine question sera la destination.';

  @override
  String get taleIce => 'Une boule, c’est dit. Difficile de négocier avec une glace qui fond !';

  @override
  String get taleRetry => 'Un regard hésitant. Réessayez à votre rythme.';

  @override
  String get taleRetryWord => 'Encore un doute sur la boisson. Redites son nom.';

  @override
  String get taleDialogue => 'Revoir l’échange';

  @override
  String get taleLater => 'L’agenda reste ouvert. Vous venez de proposer une autre date.';

  @override
  String get taleBusy => 'Une invitation déclinée, et toujours quelqu’un à appeler le week-end prochain.';

  @override
  String get taleRide => 'La monnaie dans la poche, vous voilà à destination.';

  @override
  String get taleMeal => 'On débarrasse votre assiette. Vous aviez pourtant gardé une place pour le dessert…';

  @override
  String get taleClothes => 'Un dernier coup d’œil dans le miroir. Vous repartez avec un sac de plus.';

  @override
  String get taleTrain => 'Le billet en poche, vous tendez l’oreille à l’annonce du quai.';

  @override
  String get taleHelp => 'Quelqu’un s’est arrêté pour vous aider. Vous savez maintenant où aller.';

  @override
  String get taleFamily => 'Vous connaissez les prénoms. Prochain défi, ne pas confondre les cousins !';

  @override
  String get taleDay => 'Vous connaissez les habitudes de l’autre. De quoi relancer la conversation demain.';

  @override
  String get taleWork => 'Un premier visage familier au bureau. La prochaine question sera plus facile à poser.';

  @override
  String get taleHobby => 'Une passion partagée, et peut-être un premier rendez-vous dans l’agenda.';

  @override
  String get taleAdvice => 'Vous rangez votre guide. Les meilleurs tuyaux ne sont pas toujours dedans !';

  @override
  String get taleDebate => 'La discussion se termine avec un sourire. La revanche au prochain café ?';

  @override
  String get taleStory => 'Votre public sourit. Cette histoire risque de faire le tour du quartier.';

  @override
  String get taleHome => 'Vous imaginez déjà le canapé près de la fenêtre. Reste à le faire passer par la porte !';

  @override
  String get talePost => 'Le colis part en voyage. Il reste à garder la surprise jusqu’à son arrivée.';

  @override
  String get taleReturn => 'Le problème est réglé. Vous gardez quand même le ticket, au cas où.';

  @override
  String get taleDoctor => 'Vous quittez le cabinet en sachant quoi faire une fois à la maison.';

  @override
  String get taleClub => 'Le prochain rendez-vous est noté. La prochaine fois, on vous reconnaîtra !';

  @override
  String get taleLuggage => 'Votre valise aura voyagé plus longtemps que vous. Vous savez enfin quand la retrouver.';

  @override
  String get taleFirstExchange => 'La conversation est lancée. Découvrez la suite dans le dialogue complet.';

  @override
  String get taleGoalTaxi => 'Hélez le taxi. La destination, ce sera pour plus tard.';

  @override
  String get taleGoalNeighbour => 'Expliquez que vous venez d’emménager.';

  @override
  String get taleGoalIce => 'Commandez une glace. Une seule, pour commencer !';

  @override
  String get audioUnavailable => 'Lecture impossible. Vérifiez la connexion et retouchez le haut-parleur.';

  @override
  String get labMovement => 'Revoir le mouvement de la bouche';

  @override
  String get labCourseVoice => 'Voix du cours';

  @override
  String get labSend => 'Envoyer pour analyse';

  @override
  String get labPrivacy =>
      'Envoyez ces enregistrements à LangQuest pour un avis de l’IA sur chaque phrase. L’estimation porte sur la prononciation dans la langue du cours.';

  @override
  String get labLocal => 'Comparer sur cet appareil';

  @override
  String get labCompare => 'Écoutez le modèle puis votre voix. Avez-vous reproduit le son souligné ?';

  @override
  String get labSelf => 'Mon autoévaluation';

  @override
  String get labClear => 'Réussi';

  @override
  String get labAgain => 'À reprendre';

  @override
  String get labReady => 'Enregistrements prêts';

  @override
  String get labFailed => 'Analyse indisponible. Comparez à l’oreille ou réessayez.';

  @override
  String get labAi => 'Estimation de l’IA pour cette phrase';

  @override
  String get labPracticeOnly => 'Micro indisponible. Répétez à voix haute puis choisissez un autre son.';

  @override
  String get labOverview => 'Bilan de la série';

  @override
  String get labFinish => 'Vérifier mes prises';

  @override
  String get labRepeat => 'Refaire la série';

  @override
  String get labTitle => 'Accent Lab';

  @override
  String get labChoose => 'Quel accent voulez-vous essayer ?';

  @override
  String get labOptional => 'Facultatif. Vous pouvez changer d’accent dans Accent Lab. Vos leçons restent les mêmes.';

  @override
  String get labPitch => 'Entraînez-vous à former les sons';

  @override
  String get labChange => 'Changer d’accent';

  @override
  String get labDevice => 'Voix de l’appareil';

  @override
  String get labTry => 'À vous';

  @override
  String get labReplay => 'Reprendre les sons manqués';

  @override
  String get labIpa => 'Son visé en alphabet phonétique international';

  @override
  String get labNote => 'Ces exemples illustrent une façon de parler dans chaque région. Les voix de synthèse peuvent varier.';

  @override
  String get episodesPlayed => 'Épisodes joués';

  @override
  String get gamesAfterEpisodes => 'Les jeux de phrases s’ouvrent dès que vous avez pratiqué quatre phrases dans vos épisodes.';

  @override
  String episodeEarnedXp(int xp) {
    return '+$xp XP';
  }

  @override
  String episodeEarnedPhrases(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases ajoutées à vos révisions', one: '1 phrase ajoutée à vos révisions');
    return '$_temp0';
  }

  @override
  String get homeReviseTitle => 'Réviser';

  @override
  String get homeHello => 'Bonjour !';

  @override
  String get homeStartNudge => 'On commence ?';

  @override
  String get homeContinueNudge => 'On continue ?';

  @override
  String get homeStart => 'Commencer';

  @override
  String get homeContinue => 'Continuer';

  @override
  String homeStartWhat(String title) {
    return 'Commencer : $title';
  }

  @override
  String homeContinueWhat(String title) {
    return 'Continuer : $title';
  }

  @override
  String homePhrases(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count phrases', one: '1 phrase');
    return '$_temp0';
  }

  @override
  String homeDue(int count) {
    return '$count à revoir';
  }

  @override
  String get homePath => 'Parcours';

  @override
  String homePathPlayed(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done épisodes joués sur $total',
      one: '1 épisode joué sur $total',
      zero: 'Aucun épisode joué sur $total',
    );
    return '$_temp0';
  }

  @override
  String pathReplayWhat(String title) {
    return 'Rejouer : $title';
  }

  @override
  String get pathDraftBadge => 'IA · non relu';

  @override
  String pathDraftMore(String notice) {
    return '$notice En savoir plus';
  }

  @override
  String get pathGotIt => 'Compris';

  @override
  String homeWeak(int count) {
    return '$count à reprendre';
  }

  @override
  String get pathByEar => 'À l’oreille';

  @override
  String get storySound => 'Son';

  @override
  String get storySoundAll => 'Son de l’épisode';

  @override
  String storyStepOf(int step, int total) {
    return 'Étape $step sur $total';
  }

  @override
  String get firstNoMicShort => 'Sans micro';

  @override
  String get writeShort => 'Écrire';

  @override
  String get skipShort => 'Passer';

  @override
  String get choicesShort => 'Réponses';

  @override
  String episodeEarnedShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '+$count phrases', one: '+1 phrase');
    return '$_temp0';
  }

  @override
  String streakShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count jours', one: '1 jour', zero: '0 jour');
    return '$_temp0';
  }

  @override
  String nextUp(int number) {
    return 'Ensuite · Épisode $number';
  }

  @override
  String get episodeAgain => 'Rejouer cet épisode';

  @override
  String get storyOptions => 'Façons de rejouer';

  @override
  String get nextOnly => 'Ensuite';

  @override
  String get reviewAgainShort => 'Encore';

  @override
  String get reviewAnswerShort => 'Réponse';

  @override
  String reviewCardOf(int step, int total) {
    return 'Phrase $step sur $total';
  }

  @override
  String get streakInARow => 'd’affilée';

  @override
  String get streakPausedShort => 'Série en pause';

  @override
  String dayPractised(String day) {
    return '$day : pratiqué';
  }

  @override
  String get episodesTitle => 'Épisodes';

  @override
  String chapterOfTotal(int number, int total) {
    return 'Chapitre $number sur $total';
  }

  @override
  String xpCount(int xp) {
    return '$xp XP';
  }

  @override
  String get progressMore => 'Plus de détails';

  @override
  String progressPhrases(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: 'Déjà $count phrases !', one: 'Déjà 1 phrase !');
    return '$_temp0';
  }

  @override
  String get progressStart => 'Votre histoire commence ici.';

  @override
  String progressGoodWeek(String name) {
    return 'Belle semaine, $name.';
  }

  @override
  String get progressGoodWeekPlain => 'Belle semaine.';

  @override
  String get progressBackAtIt => 'On s’y remet ?';

  @override
  String progressGoal(String goal) {
    return 'Objectif : $goal';
  }

  @override
  String phrasesLearning(int count) {
    return '$count en cours';
  }

  @override
  String phrasesSolid(int count) {
    String _temp0 = intl.Intl.pluralLogic(count, locale: localeName, other: '$count solides', one: '1 solide', zero: '0 solide');
    return '$_temp0';
  }

  @override
  String gamesUnlockSoon(int count, int games) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Encore $count phrases : $games nouveaux jeux !',
      one: 'Encore 1 phrase : $games nouveaux jeux !',
    );
    return '$_temp0';
  }

  @override
  String audioLessonNumber(int number) {
    return 'Leçon $number';
  }

  @override
  String audioLessonShort(int phrases, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(phrases, locale: localeName, other: '$phrases phrases', one: '1 phrase');
    return '$_temp0 · $minutes min';
  }

  @override
  String minutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get audioMixRecallShort => 'De mémoire';

  @override
  String get audioMixAllShort => 'Tout écouter';

  @override
  String audioListenTo(String title) {
    return 'Écouter : $title';
  }

  @override
  String get audioVoiceNoteAi => 'Les leçons sont lues par une voix IA.';

  @override
  String get audioVoiceNoteDevice => 'Les leçons sont lues par la voix de synthèse de votre appareil.';

  @override
  String get welcomeShort => 'De vraies situations. Toujours gratuit.';

  @override
  String get storyTalk => 'Conversation';

  @override
  String talkWith(String name) {
    return 'Conversation avec $name';
  }

  @override
  String get storyMemory => 'De mémoire';

  @override
  String get homeMemoryNudge => 'On s’en souvient ?';
}
