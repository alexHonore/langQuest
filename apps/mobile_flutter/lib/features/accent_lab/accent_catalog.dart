/// French-source pilot. These are examples to try, not rules for every speaker
/// in a region. The bracketed IPA is only for the highlighted part of the line.
library;

part 'practice_rounds.dart';

enum Articulation { lips, labiodental, rounded, teeth, ridge, nearRidge, blade, palate, velum, throat, lowVowel, centralVowel }

class SoundDrill {
  const SoundDrill(this.ipa, this.place, this.line, this.focus, this.meaning, this.gesture, this.tryIt, {this.reading, this.latinFocus, this.last = false});

  final String ipa;
  final Articulation place;
  final String line, focus, meaning, gesture, tryIt;
  final String? reading, latinFocus;
  final bool last;
}

class LabAccent {
  const LabAccent(this.locale, this.fr, this.en, this.sounds, {this.courseAudio = false});

  final String locale, fr, en;
  final List<SoundDrill> sounds;

  // Only these models match the direction given to the course's synthetic
  // voices. A comparison with another region must name the course voice.
  final bool courseAudio;
  String name(String ui) => ui == 'fr' ? fr : en;
  List<List<SoundDrill>> rounds(String track) {
    final extra = _moreDrills[track]!;
    return [sounds, extra.sublist(0, 4), extra.sublist(4)];
  }

  String keyFor(SoundDrill sound) => sounds.contains(sound) ? '$locale/${sound.ipa}' : '$locale/${sound.ipa}/${sound.line}';
}

List<LabAccent> accentsFor(String track, String source) => source == 'fr' ? _pilot[track] ?? const [] : const [];

LabAccent? selectedAccent(String track, String source, String? saved) {
  final options = accentsFor(track, source);
  return options.where((a) => a.locale == saved).firstOrNull ?? options.firstOrNull;
}

const _pilot = <String, List<LabAccent>>{
  'english': [
    LabAccent('en-US', 'États-Unis', 'United States', [_farUS, _thanks, _hello, _where], courseAudio: true),
    LabAccent('en-GB', 'Sud de l’Angleterre', 'Southern England', [_farGB, _thanks, _hello, _where]),
  ],
  'lingala': [
    LabAccent('ln-CD', 'Kinshasa', 'Kinshasa', [_mbote, _mingi, _malamu, _yo], courseAudio: true),
    LabAccent('ln-CG', 'Brazzaville', 'Brazzaville', [_nkombo, _mbote, _malamu, _yo]),
  ],
  'swahili': [
    LabAccent('sw-KE', 'Kenya', 'Kenya', [_shikamoo, _chai, _karibu, _mbali], courseAudio: true),
    LabAccent('sw-TZ', 'Tanzanie', 'Tanzania', [_tafadhali, _chai, _karibu, _mbali]),
  ],
  'arabic-moroccan': [
    LabAccent('ary-MA', 'Casablanca', 'Casablanca', [_wakha, _smeh, _ghali, _awed], courseAudio: true),
  ],
  'russian': [
    LabAccent('ru-RU', 'Moscou', 'Moscow', [_vy, _den, _daleko, _pomoch], courseAudio: true),
  ],
  'spanish-latin-american': [
    LabAccent('es-MX', 'Mexico', 'Mexico City', [_llego, _caro, _gracias, _mucho], courseAudio: true),
    LabAccent('es-AR', 'Buenos Aires', 'Buenos Aires', [_llegoAR, _caro, _gracias, _mucho]),
    LabAccent('es-CO', 'Bogotá', 'Bogotá', [_dias, _caro, _llego, _mucho]),
    LabAccent('es-PE', 'Lima', 'Lima', [_rico, _caro, _gracias, _mucho]),
    LabAccent('es-CL', 'Santiago', 'Santiago', [_estas, _caro, _llego, _mucho]),
  ],
  'kinyarwanda': [
    LabAccent('rw-RW', 'Kigali', 'Kigali', [_mwiriwe, _muraho, _nde, _ushaka], courseAudio: true),
  ],
};

const _farUS = SoundDrill(
  'ɹ',
  Articulation.nearRidge,
  'Is it far?',
  'r',
  'C’est loin ?',
  'Langue relevée sans toucher le palais',
  'Dites « fa », puis relevez légèrement la pointe de la langue vers le palais. Gardez un petit espace. Le r final de « far » se fait entendre sans racler la gorge.',
);
const _farGB = SoundDrill(
  'ɑː',
  Articulation.lowVowel,
  'Is it far?',
  'ar',
  'C’est loin ?',
  'Mâchoire ouverte, voyelle longue',
  'Ouvrez la bouche et gardez la langue basse, légèrement en arrière. Tenez le « a » de « far » sur deux temps. Dans ce modèle, le r reste muet en fin de phrase.',
);
const _thanks = SoundDrill(
  'θ',
  Articulation.teeth,
  'Thanks, bye!',
  'Th',
  'Merci, au revoir !',
  'Pointe entre les dents, souffle sans voix',
  'Laissez dépasser le bout de la langue entre les dents, sans mordre. Soufflez doucement puis enchaînez « thanks ». La gorge ne vibre pas pendant le th.',
);
const _hello = SoundDrill(
  'h',
  Articulation.throat,
  'Hello!',
  'H',
  'Bonjour !',
  'Souffle libre dans la gorge',
  'Soufflez comme pour embuer une vitre. Gardez la langue souple et passez directement du souffle à la voyelle de « hello ». Sentez l’air sur votre paume.',
);
const _where = SoundDrill(
  'w',
  Articulation.rounded,
  'Where to?',
  'Wh',
  'Où allez-vous ?',
  'Lèvres arrondies puis écartées',
  'Commencez comme dans « oui ». Arrondissez les lèvres puis ouvrez-les en un seul geste pour dire « where ». Les dents ne touchent pas la lèvre.',
);

const _mbote = SoundDrill(
  'mb',
  Articulation.lips,
  'Mbote!',
  'Mb',
  'Bonjour !',
  'Lèvres fermées, du m au b',
  'Faites vibrer un m, lèvres jointes. Coupez le passage de l’air par le nez et ouvrez les lèvres sur « bo ». Enchaînez « mbo » sans ajouter de voyelle avant le b.',
);
const _mingi = SoundDrill(
  'ŋɡ',
  Articulation.velum,
  'Matondi mingi.',
  'ng',
  'Merci beaucoup.',
  'Arrière de la langue relevé, du son nasal au g',
  'Dans « mingi », gardez la pointe en bas. Appuyez le dos de la langue contre le fond du palais. Laissez passer l’air par le nez, puis relâchez sur « gi » avec le g de « gare ».',
);
const _nkombo = SoundDrill(
  'ŋk',
  Articulation.velum,
  'Nkombo na yo nani?',
  'Nk',
  'Comment vous appelez-vous ?',
  'Arrière de la langue relevé, du son nasal au k',
  'Préparez un k avec le dos de la langue contre le fond du palais. Faites d’abord résonner le nez, puis libérez le k sur « ko ». Reprenez « nkombo » sans insérer de voyelle.',
);
const _malamu = SoundDrill(
  'u',
  Articulation.rounded,
  'Ozali malamu?',
  'u',
  'Vous allez bien ?',
  'Lèvres arrondies, langue haute en arrière',
  'Gardez les lèvres en petit cercle comme pour le « ou » de « tout ». Dites « ma-la-mu » puis « malamu » d’un seul élan en conservant le son « ou » final.',
);
const _yo = SoundDrill(
  'j',
  Articulation.palate,
  'Nasepeli koyeba yo.',
  'y',
  'Enchanté de vous connaître.',
  'Milieu de la langue proche du palais',
  'Partez du i de « hier » et glissez vers la voyelle suivante. Dites « ye », puis « yo ». Chaque groupe se dit en une seule syllabe.',
);

const _shikamoo = SoundDrill(
  'ʃ',
  Articulation.blade,
  'Shikamoo!',
  'Sh',
  'Bonjour ! (par respect)',
  'Langue derrière les gencives, souffle continu',
  'Faites le « ch » de « chat », lèvres un peu arrondies. Étirez le souffle puis passez à « shi » sans le bloquer. Répétez « shikamoo ».',
);
const _tafadhali = SoundDrill(
  'ð',
  Articulation.teeth,
  'Moja tu, tafadhali.',
  'dh',
  'Un seul, s’il vous plaît.',
  'Pointe entre les dents, gorge qui vibre',
  'Pour cette prononciation de « dh », placez la pointe entre les dents et laissez filer l’air en faisant vibrer la gorge. Essayez « dha », puis « tafadhali ». On entend aussi un z.',
);
const _chai = SoundDrill(
  'tʃ',
  Articulation.blade,
  'Asante kwa chai!',
  'ch',
  'Merci pour le thé !',
  'Bref blocage puis souffle de « ch »',
  'Bloquez l’air juste derrière les gencives. Relâchez-le comme au début de « tchèque ». Dites « chai » avec ce petit départ net.',
);
const _karibu = SoundDrill(
  'ɾ',
  Articulation.ridge,
  'Karibu sana!',
  'r',
  'Bienvenue !',
  'Un battement de la pointe de la langue',
  'Posez brièvement la pointe juste derrière les dents du haut, comme pour un d très rapide. Dites « a-ri », puis « karibu » avec un seul contact.',
);
const _mbali = SoundDrill(
  'mb',
  Articulation.lips,
  'Ni mbali?',
  'mb',
  'C’est loin ?',
  'Lèvres fermées, du m au b',
  'Fermez les lèvres et faites un m sonore. Ouvrez-les d’un coup sur « ba ». Répétez « mbali » sans glisser un e entre le m et le b.',
);

const _wakha = SoundDrill(
  'x',
  Articulation.velum,
  'واخا',
  'خ',
  'D’accord.',
  'Frottement sourd au fond du palais',
  'Préparez un k, puis baissez à peine le dos de la langue pour laisser passer un filet d’air. Faites « kha », sans vibration de la gorge, puis « wakha ».',
  reading: 'wakha',
  latinFocus: 'kh',
);
const _smeh = SoundDrill(
  'ħ',
  Articulation.throat,
  'سمح ليا',
  'ح',
  'Excusez-moi.',
  'Souffle resserré dans la gorge',
  'Soufflez doucement comme pour embuer une vitre, en resserrant un peu le fond de la gorge, sans forcer. Retrouvez ce souffle à la fin de « sme7 ».',
  reading: 'sme7 liya',
  latinFocus: '7',
);
const _ghali = SoundDrill(
  'ɣ',
  Articulation.velum,
  'غالي بزاف!',
  'غ',
  'C’est trop cher !',
  'Frottement sonore au fond du palais',
  'Montez le dos de la langue vers le fond du palais, sans fermer le passage. Ajoutez la voix. Alternez « kha » et « gha » en posant deux doigts sur la gorge.',
  reading: 'ghali bzzaf!',
  latinFocus: 'gh',
);
const _awed = SoundDrill(
  'ʕ',
  Articulation.throat,
  'عاود عافاك',
  'ع',
  'Répète, s’il te plaît.',
  'Racine de la langue en arrière, avec la voix',
  'Partez d’un a sonore. Reculez un peu la racine de la langue puis relâchez, sans serrer les lèvres ni forcer. Essayez « 3a » au début de chaque mot.',
  reading: '3awed 3afak',
  latinFocus: '3',
);

const _vy = SoundDrill(
  'ɨ',
  Articulation.centralVowel,
  'Вы свободны?',
  'ы',
  'Vous êtes libre ?',
  'Langue haute et reculée, lèvres détendues',
  'Dites « vi ». Reculez la langue sans arrondir les lèvres. Gardez ce son dans « Вы » puis dites la question.',
  reading: 'Vy svobodny?',
  latinFocus: 'y',
);
const _den = SoundDrill(
  'dʲ',
  Articulation.palate,
  'Добрый день!',
  'д',
  'Bonjour !',
  'Pointe aux dents, milieu de la langue relevé',
  'Pour le d de « den’ », touchez le dos des dents du haut et levez en même temps le milieu de la langue comme pour un i. Relâchez directement sur la voyelle.',
  reading: 'Dobryy den’!',
  latinFocus: 'd',
);
const _daleko = SoundDrill(
  'o',
  Articulation.rounded,
  'Это далеко?',
  'о',
  'C’est loin ?',
  'Lèvres arrondies sur la syllabe forte',
  'Dans « da-le-KO », donnez plus de durée et de relief à la dernière syllabe. Gardez le o bien rond. Comparez avec la voyelle brève à la fin de « éto ».',
  reading: 'Eto daleko?',
  latinFocus: 'o',
  last: true,
);
const _pomoch = SoundDrill(
  'tɕ',
  Articulation.blade,
  'Вам помочь?',
  'ч',
  'Besoin d’aide ?',
  'Blocage puis souffle, langue haute vers l’avant',
  'Commencez par « tch » en rapprochant le milieu de la langue du palais comme pour un i. Essayez « otch » puis arrêtez-vous juste après le souffle, sans ajouter de voyelle.',
  reading: 'Vam pomoch’?',
  latinFocus: 'ch',
);

const _llego = SoundDrill(
  'ʝ',
  Articulation.palate,
  '¿Y cómo llego allá?',
  'll',
  'Comment y aller ?',
  'Milieu de la langue près du palais, voix continue',
  'Partez du y de « yaourt ». Rapprochez le milieu de la langue du palais jusqu’à sentir un léger frottement sonore. Essayez « lle », puis « llego ». Le ll peut aussi être plus doux.',
);
const _llegoAR = SoundDrill(
  'ʃ',
  Articulation.blade,
  '¿Y cómo llego allá?',
  'll',
  'Comment y aller ?',
  'Souffle de « ch » derrière les gencives',
  'Dans cette prononciation fréquente à Buenos Aires, dites le « ch » de « chat » pour ll. Essayez « ché », puis « llego ». On entend aussi le son j de « jour ».',
);
const _dias = SoundDrill(
  's',
  Articulation.ridge,
  'Buenos días.',
  's',
  'Bonjour.',
  'Filet d’air entre la langue et les gencives',
  'À Bogotá, on entend souvent bien le s en fin de syllabe. Gardez les dents proches et prolongez le s final de « días » comme dans « tasse », sans ajouter de e.',
  last: true,
);
const _rico = SoundDrill(
  'r',
  Articulation.ridge,
  '¡Qué rico está!',
  'r',
  'C’est délicieux !',
  'Plusieurs battements de la pointe',
  'Détendez la pointe près des gencives du haut. Faites passer l’air pour la laisser vibrer. Comparez le r initial de « rico » au contact unique de « caro ».',
);
const _estas = SoundDrill(
  'h',
  Articulation.throat,
  '¿Cómo estás?',
  's',
  'Comment ça va ?',
  'Souffle léger dans la gorge',
  'Dans une variante courante à Santiago, le s avant le t devient un souffle. Dites « es-tás », puis « eh-tás » en soufflant doucement avant le t. Les deux formes existent.',
);
const _caro = SoundDrill(
  'ɾ',
  Articulation.ridge,
  '¡Uy, es muy caro!',
  'r',
  'Oh, c’est très cher !',
  'Un seul contact juste derrière les dents',
  'Faites toucher la pointe de la langue une seule fois contre les gencives du haut. Essayez « ara », puis « caro ». Gardez le fond de la gorge détendu.',
);
const _gracias = SoundDrill(
  's',
  Articulation.ridge,
  '¡Gracias!',
  'c',
  'Merci !',
  'Filet d’air fin derrière les dents',
  'Comme dans « si », gardez la pointe près des dents du bas et laissez passer un filet d’air entre la langue et les gencives du haut. Essayez « cias », puis « gracias ».',
);
const _mucho = SoundDrill(
  'tʃ',
  Articulation.blade,
  'Mucho gusto.',
  'ch',
  'Enchanté.',
  'Blocage bref puis souffle de « ch »',
  'Partez du « tch » de « tchèque ». Le devant de la langue bloque puis libère l’air en un seul geste. Dites « cho », puis « mucho ».',
);

const _mwiriwe = SoundDrill(
  'mw',
  Articulation.lips,
  'Mwiriwe!',
  'Mw',
  'Bonsoir !',
  'Du m aux lèvres arrondies',
  'Commencez lèvres jointes sur un m. Arrondissez-les dès qu’elles se séparent, puis ouvrez sur i. Répétez « mwi » d’un seul élan.',
);
const _muraho = SoundDrill(
  'ɾ',
  Articulation.ridge,
  'Muraho!',
  'r',
  'Bonjour !',
  'Un contact rapide de la pointe',
  'Faites un d très léger derrière les dents du haut. Raccourcissez le contact pour passer de « mu » à « ra » sans racler la gorge. Essayez « muraho ».',
);
const _nde = SoundDrill(
  'nd',
  Articulation.ridge,
  'Witwa nde?',
  'nd',
  'Comment vous appelez-vous ?',
  'Langue en appui, du n au d',
  'Tenez un n avec la pointe de la langue derrière les dents du haut. Sans déplacer la pointe, coupez le passage nasal puis relâchez sur « de ». Enchaînez « nde ».',
);
const _ushaka = SoundDrill(
  'ʃ',
  Articulation.blade,
  'Ushaka iyihe?',
  'sh',
  'Lequel voulez-vous ?',
  'Souffle continu derrière les gencives',
  'Soufflez comme pour le « ch » de « chat ». Gardez les lèvres légèrement arrondies et la gorge sans vibration. Répétez « sha », puis « ushaka ».',
);
