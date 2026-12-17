part of 'neighborhood.dart';

class Resident {
  const Resident(this.job, this.bio, this.play, this.ru, this.fr, this.answer, this.translation);
  final String job, bio, play, ru, fr, answer, translation;
}

const zones = [
  'Place Iskra',
  'Étangs propres',
  'Marché de l’Horloge',
  'Cour de brique',
  'Parc Orbite',
  'Gare centrale',
  'Foire d’Izmaïlovo',
  'Parc Sokolniki',
  'Quai de la Moskova',
];
const venues = [
  'Cinéma Iskra',
  'Café du lac',
  'Librairie',
  'Atelier de Zoya',
  'Planétarium',
  'Hall de la gare',
  'Atelier de poterie',
  'Club de sport',
  'Salon du bateau',
];
const highlights = [
  'Tramway · Studio radio',
  'Étang · Jardin · Kiosque',
  'Fruits · Boulangerie · Horloger',
  'Garage · Clinique · Couture',
  'Fusée · Robotique · Studio son',
  'Trains · Hôtel · Poste',
  'Marionnettes · Poterie · Tissage',
  'Piste · Mur d’escalade · Patins',
  'Bateau · Thé · Oiseaux',
];
const hosts = [Neighbor.lev, Neighbor.dima, Neighbor.nina, Neighbor.zoya, Neighbor.inga, Neighbor.katya, Neighbor.yuri, Neighbor.polina, Neighbor.marina];
const cityGrid = [4, 5, 6, 1, 2, 7, 0, 3, 8];
const bands = ['A1', 'A2', 'B1', 'B2', 'C1'];
const arcs = ['La dernière image', 'Une nuit sans lumière', 'Le chœur de minuit', 'Le renard rebelle', 'Premiers pas sur la glace', 'Musique sur la Moskova'];
const modes = {'H': 'Enquête', 'L': 'Écoute', 'P': 'Spectacle', 'C': 'Conversation', 'T': 'Itinéraire', 'M': 'Création', 'S': 'Sport', 'B': 'Commerce'};
const directions = ['nord', 'est', 'sud', 'ouest'];
int? neighborZone(int zone, int edge) {
  final i = cityGrid.indexOf(zone);
  if (edge == 1 && i % 3 == 2 || edge == 3 && i % 3 == 0) return null;
  final j = i + const [-3, 1, 3, -1][edge];
  return j >= 0 && j < 9 ? cityGrid[j] : null;
}

class Adventure {
  const Adventure(this.id, this.zone, this.band, this.who, this.kind, this.arc, this.episode, this.title, this.ru, this.fr, this.correct, this.wrong);
  final int id, zone, band, arc, episode;
  final Neighbor who;
  final String kind, title, ru, fr, correct, wrong;
  String get subtitle => '${bands[band]} · ${modes[kind]}${arc < 0 ? '' : ' · ${arcs[arc]} · $episode'}';
  int get reward => 55 + band * 20 + (arc < 0 ? 0 : 25);
  bool get follow => id == 17 || id == 43 || id == 292 || kind == 'T' && id % 2 == 1;
  bool get collect => kind == 'H' || [1, 10, 224, 255, 342].contains(id);
  String get item =>
      const {
        1: 'parapluie bleu',
        9: 'photo',
        10: 'ballon rouge',
        25: 'doublure',
        49: 'reçu',
        57: 'clé',
        73: 'reflet',
        95: 'mascotte',
        113: 'contrat',
        224: 'étui',
        255: 'torchon',
        342: 'écharpe',
      }[id] ??
      'indice';
  // Walking legs have fixed coordinates so a paused trip always resumes at the same place.
  Offset get target {
    const pondStops = [
      Offset(1.8, 1.9),
      Offset(-.5, 9),
      Offset(4.5, -2),
      Offset(-3, -1),
      Offset(.64, 13),
      Offset(.2, 17.8),
      Offset(-4, 16.55),
      Offset(-2.9, 1.84),
      Offset(7.35, 2),
      Offset(-4.5, -3.42),
      Offset(2.7, -3.72),
      Offset(.7, 7.8),
    ];
    const stops = [
      Offset(-2.22, 1.4),
      Offset(.3, 4.2),
      Offset(3.1, -2),
      Offset(-3, -2),
      Offset(-4.5, 2.5),
      Offset(4.6, 1.25),
      Offset(.08, -4.18),
      Offset(-1.13, 3.2),
      Offset(5.16, -2.8),
      Offset(-4.71, -3.42),
      Offset(2.7, -3.72),
      Offset(.3, 2.85),
    ];
    if (id == 1) return const Offset(.3, 5.67);
    if (id == 9) return const Offset(-.5, 9);
    if (id == 10) return const Offset(4.5, -2);
    if (id == 17) return const Offset(.3, 9.13);
    if (id == 43) return const Offset(.4, 12.4);
    if (zone == 1 && follow) return const Offset(.25, 10.2);
    final places = zone == 1 ? pondStops : stops;
    return places[(id * 7 + band * 3 + zone * 5) % places.length];
  }

  String get action => collect
      ? 'Ramasser · $item'
      : follow
      ? 'Suivre ${who.label}'
      : const {
          'B': 'Servir la commande',
          'P': 'Lancer le spectacle',
          'L': 'Retrouver le son',
          'M': 'Ouvrir l’atelier',
          'T': 'Rejoindre le point',
          'C': 'Rencontrer le témoin',
          'S': 'Franchir la ligne',
        }[kind]!;
}

/// World coordinates are shared by the collision map, the HUD and WebGL.
enum StreetShop {
  bank(0, 'Banque', 'БАНК', Offset(5.88, .42)),
  work(5, 'Agence pour l’emploi', 'РАБОТА', Offset(-5.88, .42)),
  clothes(2, 'Vêtements', 'ОДЕЖДА', Offset(-2.8, 5.14)),
  hats(2, 'Chapellerie', 'ШЛЯПЫ', Offset(2.8, 5.14)),
  bags(2, 'Maroquinerie', 'СУМКИ', Offset(5.88, .42)),
  furniture(2, 'Magasin de meubles', 'МЕБЕЛЬ', Offset(-5.88, .42)),
  home(1, 'Mon appartement', 'МОЙ ДОМ', Offset(10.23, 3.16));

  const StreetShop(this.zone, this.label, this.sign, this.pos);
  final String label, sign;
  final Offset pos;
  final int zone;
  bool get side => pos.dx.abs() > 5;
  String get direction => side ? (pos.dx > 0 ? 'à droite' : 'à gauche') : (pos.dx < 0 ? 'devant à gauche' : 'devant à droite');
}

const vendors = {2: StreetShop.clothes, 3: StreetShop.hats, 4: StreetShop.bags, 5: StreetShop.clothes};
const prices = [0, 0, 240, 180, 290, 450];
