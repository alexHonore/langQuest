import 'package:flutter/painting.dart';

import '../../core/content/content_models.dart';

/// The look of a lesson character, as data: what the clay portrait is built from.
///
/// The vocabulary and the palette are the art roster's (`packages/ui/src/art/characters`, rules in
/// `docs/design/character-casting.md`): contemporary everyday clothing, no costumes, flags, logos or text.
enum HeadShape { round, oval, square, heart, long }

enum HairStyle {
  short,
  buzz,
  curlyShort,
  curlyVolume,
  afro,
  longStraight,
  bob,
  bun,
  braids,
  locs,
  wavyMedium,
  sidePart,
  ponytail,
  headscarf,
  bald,
  pigtails,
  twists,
  cornrows,
  topknot,
}

enum FacialHair { none, stubble, beard, moustache, goatee }

enum Glasses { none, round, rect }

enum Earrings { none, studs, hoops }

enum Clothing { crew, collar, vneck, apron, coat, hoodie, blazer, scarf, cardigan, scrubs, polo, turtleneck, kurta, jersey, overalls }

enum Extra { cap, lanyard, headband, beanie, headphones, stethoscope, tie }

enum AgeBand { child, teen, adult, elder }

enum Presentation { feminine, masculine }

/// Coarse skin-tone family (two tones each), as the casting rules count them.
enum SkinFamily { light, medium, brown, deep }

/// Skin tones `s1`–`s8` of the art palette.
const skinTones = [
  Color(0xFFF6D7C3),
  Color(0xFFEEC4A8),
  Color(0xFFE2AC86),
  Color(0xFFC98F66),
  Color(0xFFA86D4A),
  Color(0xFF8A5536),
  Color(0xFF6B4027),
  Color(0xFF4B2C1A),
];

abstract final class HairColors {
  static const black = Color(0xFF1F1B1C);
  static const darkBrown = Color(0xFF3D2A20);
  static const brown = Color(0xFF6B4A33);
  static const auburn = Color(0xFF8C4A2F);
  static const blonde = Color(0xFFD9B36B);
  static const grey = Color(0xFF9FA4A8);
  static const silver = Color(0xFFD6D9DC);

  static bool isLight(Color c) => c == blonde || c == grey || c == silver;
}

abstract final class ClothColors {
  static const teal = Color(0xFF3A9D8F);
  static const coral = Color(0xFFF07C5E);
  static const mustard = Color(0xFFE0A93A);
  static const navy = Color(0xFF2F4A6D);
  static const plum = Color(0xFF7A4B7D);
  static const olive = Color(0xFF7F8C4F);
  static const sky = Color(0xFF6FB2D8);
  static const sand = Color(0xFFD9C39A);
  static const white = Color(0xFFF7F7F5);
  static const charcoal = Color(0xFF3C3F45);
  static const rose = Color(0xFFD86B8A);
  static const mint = Color(0xFF8FD3B5);
  static const rust = Color(0xFFB5562F);
  static const denim = Color(0xFF4A6FA5);

  static const everyday = [teal, coral, mustard, navy, plum, olive, sky, sand, rose, mint, rust, denim, charcoal, white];
}

const _backdrops = [Color(0xFFF7E6D4), Color(0xFFE3F0EA), Color(0xFFE6E9F8), Color(0xFFFBE3E0), Color(0xFFFFF0CC), Color(0xFFE0F1F8), Color(0xFFEFE5F6)];

class ClayLook {
  const ClayLook({
    required this.skin,
    required this.head,
    required this.hair,
    required this.hairColor,
    required this.clothing,
    required this.cloth,
    required this.accent,
    required this.backdrop,
    required this.age,
    required this.presentation,
    this.eye = const Color(0xFF3B2416),
    this.facialHair = FacialHair.none,
    this.glasses = Glasses.none,
    this.earrings = Earrings.none,
    this.extras = const {},
    this.freckles = false,
  });

  /// 1–8, into [skinTones].
  final int skin;
  final HeadShape head;
  final HairStyle hair;
  final Color hairColor;
  final Clothing clothing;
  final Color cloth;
  final Color accent;
  final Color backdrop;
  final Color eye;
  final AgeBand age;
  final Presentation presentation;
  final FacialHair facialHair;
  final Glasses glasses;
  final Earrings earrings;
  final Set<Extra> extras;
  final bool freckles;

  Color get skinColor => skinTones[skin - 1];
  SkinFamily get skinFamily => SkinFamily.values[(skin - 1) ~/ 2];
}

/* --------------------------------------------------------------------------------------------- casting --- */

/// A stable 32-bit hash (FNV-1a), the same on every platform: on the web an `int` is a double, so the multiply is
/// done in two halves.
int _hash(String text) {
  var h = 0x811C9DC5;
  for (final unit in text.codeUnits) {
    h = (h ^ (unit & 0xFF)) & 0xFFFFFFFF;
    h = _mul(h, 0x01000193);
    h = (h ^ (unit >> 8)) & 0xFFFFFFFF;
    h = _mul(h, 0x01000193);
  }
  // One avalanche round, so nearby keys do not give nearby draws.
  h ^= h >> 15;
  h = _mul(h & 0xFFFFFFFF, 0x2C1B3C6D);
  h ^= h >> 12;
  return h & 0xFFFFFFFF;
}

int _mul(int a, int b) {
  final low = a & 0xFFFF;
  final high = (a >> 16) & 0xFFFF;
  return (low * b + (((high * b) & 0xFFFF) * 0x10000)) % 0x100000000;
}

/// The draws of one character: each trait has its own, so adding a trait never reshuffles the others.
class _Dice {
  _Dice(this.seed);
  final String seed;

  double roll(String trait) => _hash('$seed/$trait') / 0x100000000;

  bool chance(String trait, double p) => roll(trait) < p;

  T pick<T>(String trait, List<T> from) => from[(roll(trait) * from.length).floor().clamp(0, from.length - 1)];

  T weighted<T>(String trait, Map<T, double> weights) {
    final total = weights.values.fold(0.0, (a, b) => a + b);
    var at = roll(trait) * total;
    for (final entry in weights.entries) {
      at -= entry.value;
      if (at < 0) return entry.key;
    }
    return weights.keys.last;
  }
}

/// Where a course is spoken, as far as a face is concerned: the mix of skin tones and hair of the people who live
/// there today. A mix, never one tone: every place has its own diversity, and every character is a local.
enum _Place {
  nordic,
  westEurope,
  northAmerica,
  southEurope,
  eastSlavic,
  levant,
  northAfrica,
  eastAsia,
  southEastAsia,
  southAsia,
  centralAfrica,
  swahiliCoast,
  caribbean,
  brazil,
  andes,
}

_Place _placeOf(String trackId) {
  if (trackId.startsWith('danish') || trackId.startsWith('swedish')) return _Place.nordic;
  if (trackId.startsWith('french') || trackId.startsWith('german')) return _Place.westEurope;
  if (trackId.startsWith('english')) return _Place.northAmerica;
  if (trackId.startsWith('russian') || trackId.startsWith('ukrainian')) return _Place.eastSlavic;
  if (trackId == 'arabic-moroccan' || trackId == 'arabic-egyptian') return _Place.northAfrica;
  if (trackId.startsWith('arabic') || trackId.startsWith('hebrew')) return _Place.levant;
  if (trackId.startsWith('chinese') || trackId.startsWith('japanese') || trackId.startsWith('korean')) return _Place.eastAsia;
  if (trackId.startsWith('vietnamese')) return _Place.southEastAsia;
  if (trackId.startsWith('hindi')) return _Place.southAsia;
  if (trackId.startsWith('kinyarwanda') || trackId.startsWith('lingala')) return _Place.centralAfrica;
  if (trackId.startsWith('swahili')) return _Place.swahiliCoast;
  if (trackId.startsWith('haitian')) return _Place.caribbean;
  if (trackId == 'portuguese-brazilian') return _Place.brazil;
  if (trackId == 'spanish-latin-american') return _Place.andes;
  return _Place.southEurope;
}

/// Weights of the eight skin tones, lightest first.
const _skinMix = <_Place, List<double>>{
  _Place.nordic: [4, 4, 1.4, 0.7, 0.6, 0.5, 0.4, 0.2],
  _Place.westEurope: [2.5, 3.5, 2.2, 1.3, 0.9, 0.8, 0.7, 0.3],
  _Place.northAmerica: [2, 3, 2.2, 1.6, 1.4, 1.3, 1, 0.5],
  _Place.southEurope: [1.2, 3.5, 4, 2, 0.8, 0.5, 0.4, 0.1],
  _Place.eastSlavic: [3.5, 4, 1.6, 0.8, 0.2, 0.1, 0.05, 0],
  _Place.levant: [0.9, 2.7, 4, 2.9, 1.3, 0.5, 0.3, 0.05],
  _Place.northAfrica: [0.4, 1.6, 3.4, 3.7, 2.2, 1.2, 0.7, 0.15],
  _Place.eastAsia: [2, 4.5, 3.5, 1.2, 0.1, 0, 0, 0],
  _Place.southEastAsia: [0.6, 3, 4.5, 2.6, 0.4, 0, 0, 0],
  _Place.southAsia: [0, 0.6, 2.2, 3.8, 3.6, 2, 0.5, 0],
  _Place.centralAfrica: [0, 0, 0, 0.1, 0.6, 2.5, 4.5, 3.5],
  _Place.swahiliCoast: [0, 0, 0.1, 0.4, 1.2, 2.8, 4.2, 2.8],
  _Place.caribbean: [0, 0, 0.1, 0.3, 1, 2.8, 4.4, 3],
  _Place.brazil: [0.8, 2, 2.8, 3, 2.6, 2, 1.4, 0.6],
  _Place.andes: [0.5, 1.8, 3.2, 3.8, 2.4, 1.1, 0.6, 0.2],
};

enum _Texture { straight, mixed, coily }

_Texture _textureOf(_Place place, int skin, _Dice dice) {
  switch (place) {
    case _Place.eastAsia || _Place.southEastAsia || _Place.southAsia:
      return _Texture.straight;
    case _Place.centralAfrica || _Place.swahiliCoast || _Place.caribbean:
      return _Texture.coily;
    default:
      if (skin >= 7) return _Texture.coily;
      if (skin == 6) return dice.chance('texture', 0.7) ? _Texture.coily : _Texture.mixed;
      if (skin == 5 && (place == _Place.brazil || place == _Place.northAmerica || place == _Place.westEurope)) {
        return dice.chance('texture', 0.4) ? _Texture.coily : _Texture.mixed;
      }
      return _Texture.mixed;
  }
}

/// How often a woman of the place wears a headscarf as everyday wear. Drawn like any other garment.
double _headscarfShare(_Place place) => switch (place) {
  _Place.northAfrica || _Place.levant => 0.3,
  _Place.swahiliCoast => 0.28,
  _Place.westEurope || _Place.nordic || _Place.northAmerica => 0.04,
  _ => 0,
};

bool _coldPlace(_Place place) =>
    place == _Place.nordic || place == _Place.westEurope || place == _Place.eastSlavic || place == _Place.northAmerica || place == _Place.eastAsia;

/// Roles every course has and an elder could well hold: in each course one of them is held by an elder, so no
/// course's cast is all one age.
const _elderRoles = ['landlord', 'passer-by', 'local', 'host'];

AgeBand _ageOf(String role, _Dice dice, String trackId) {
  if (role.contains('child') || role.contains('kid') || role.contains('schoolgirl') || role.contains('schoolboy')) return AgeBand.child;
  if (role.contains('teen')) return AgeBand.teen;
  if (role.contains('grand') || role.contains('retired') || role.contains('elder')) return AgeBand.elder;
  if (role == _Dice(trackId).pick('elderRole', _elderRoles)) return AgeBand.elder;
  // Otherwise an elder is sometimes who holds the role: a neighbour, a stallholder, someone to ask the way.
  final elderShare = switch (role) {
    'landlord' || 'neighbour' => 0.3,
    'market vendor' || 'passer-by' || 'local' => 0.22,
    'helpful bystander' || 'host' => 0.18,
    'friendly local acquaintance' || 'taxi driver' => 0.12,
    'post office clerk' || 'doctor' => 0.08,
    _ => 0.0,
  };
  return dice.chance('age', elderShare) ? AgeBand.elder : AgeBand.adult;
}

HairStyle _hairOf(_Dice dice, {required Presentation presentation, required _Texture texture, required AgeBand age, required _Place place}) {
  final feminine = presentation == Presentation.feminine;
  if (feminine && age != AgeBand.child && dice.chance('headscarf', _headscarfShare(place))) return HairStyle.headscarf;
  if (age == AgeBand.child) {
    return switch (texture) {
      _Texture.coily => dice.pick(
        'hair',
        feminine
            ? const [HairStyle.pigtails, HairStyle.braids, HairStyle.afro, HairStyle.cornrows]
            : const [HairStyle.buzz, HairStyle.curlyShort, HairStyle.afro],
      ),
      _Texture.straight => dice.pick(
        'hair',
        feminine ? const [HairStyle.pigtails, HairStyle.bob, HairStyle.ponytail] : const [HairStyle.short, HairStyle.sidePart, HairStyle.buzz],
      ),
      _Texture.mixed => dice.pick(
        'hair',
        feminine
            ? const [HairStyle.pigtails, HairStyle.bob, HairStyle.ponytail, HairStyle.curlyVolume]
            : const [HairStyle.short, HairStyle.curlyShort, HairStyle.sidePart],
      ),
    };
  }
  if (age == AgeBand.elder) {
    return switch (texture) {
      _Texture.coily => dice.pick(
        'hair',
        feminine ? const [HairStyle.curlyShort, HairStyle.bun, HairStyle.afro, HairStyle.twists] : const [HairStyle.bald, HairStyle.buzz, HairStyle.curlyShort],
      ),
      _Texture.straight => dice.pick(
        'hair',
        feminine ? const [HairStyle.bun, HairStyle.bob, HairStyle.short] : const [HairStyle.short, HairStyle.bald, HairStyle.sidePart],
      ),
      _Texture.mixed => dice.pick(
        'hair',
        feminine
            ? const [HairStyle.bun, HairStyle.bob, HairStyle.curlyShort, HairStyle.wavyMedium]
            : const [HairStyle.short, HairStyle.bald, HairStyle.sidePart, HairStyle.curlyShort],
      ),
    };
  }
  if (place == _Place.southAsia && feminine) {
    return dice.pick('hair', const [HairStyle.longStraight, HairStyle.bun, HairStyle.braids, HairStyle.ponytail, HairStyle.bob]);
  }
  return switch (texture) {
    _Texture.coily => dice.pick(
      'hair',
      feminine
          ? const [
              HairStyle.afro,
              HairStyle.curlyVolume,
              HairStyle.braids,
              HairStyle.locs,
              HairStyle.twists,
              HairStyle.bun,
              HairStyle.topknot,
              HairStyle.cornrows,
              HairStyle.curlyShort,
            ]
          : const [HairStyle.buzz, HairStyle.curlyShort, HairStyle.afro, HairStyle.locs, HairStyle.twists, HairStyle.cornrows, HairStyle.bald, HairStyle.buzz],
    ),
    _Texture.straight => dice.pick(
      'hair',
      feminine
          ? const [HairStyle.longStraight, HairStyle.bob, HairStyle.ponytail, HairStyle.bun, HairStyle.longStraight, HairStyle.topknot]
          : const [HairStyle.short, HairStyle.sidePart, HairStyle.short, HairStyle.buzz, HairStyle.sidePart],
    ),
    _Texture.mixed => dice.pick(
      'hair',
      feminine
          ? const [
              HairStyle.longStraight,
              HairStyle.wavyMedium,
              HairStyle.bob,
              HairStyle.ponytail,
              HairStyle.bun,
              HairStyle.curlyVolume,
              HairStyle.wavyMedium,
              HairStyle.curlyShort,
            ]
          : const [HairStyle.short, HairStyle.sidePart, HairStyle.curlyShort, HairStyle.buzz, HairStyle.short, HairStyle.bald, HairStyle.sidePart],
    ),
  };
}

Color _hairColorOf(_Dice dice, {required _Place place, required int skin, required AgeBand age}) {
  if (age == AgeBand.elder) return dice.weighted('hairColor', {HairColors.grey: 5, HairColors.silver: 4, HairColors.black: 0.6});
  if (skin >= 5) return dice.weighted('hairColor', {HairColors.black: 5, HairColors.darkBrown: 2});
  return switch (place) {
    _Place.eastAsia ||
    _Place.southEastAsia ||
    _Place.southAsia ||
    _Place.centralAfrica ||
    _Place.swahiliCoast ||
    _Place.caribbean => dice.weighted('hairColor', {HairColors.black: 6, HairColors.darkBrown: 1.5}),
    _Place.levant || _Place.northAfrica => dice.weighted('hairColor', {HairColors.black: 4, HairColors.darkBrown: 4, HairColors.brown: 1}),
    _Place.southEurope || _Place.andes || _Place.brazil => dice.weighted('hairColor', {
      HairColors.black: 2.5,
      HairColors.darkBrown: 4,
      HairColors.brown: 2.5,
      HairColors.auburn: 0.6,
      if (skin <= 3) HairColors.blonde: 0.6,
    }),
    _Place.nordic || _Place.eastSlavic => dice.weighted('hairColor', {
      if (skin <= 3) HairColors.blonde: 4,
      HairColors.brown: 3,
      HairColors.darkBrown: 2,
      HairColors.auburn: 1,
      if (skin >= 4) HairColors.black: 3,
    }),
    _ => dice.weighted('hairColor', {
      HairColors.brown: 3,
      HairColors.darkBrown: 3,
      if (skin <= 3) HairColors.blonde: 2,
      HairColors.auburn: 1,
      HairColors.black: skin >= 4 ? 3 : 1,
    }),
  };
}

Color _eyeOf(_Dice dice, {required _Place place, required int skin}) {
  const brown = Color(0xFF3B2416);
  if (skin > 3) return brown;
  final lightShare = switch (place) {
    _Place.nordic || _Place.eastSlavic => 0.6,
    _Place.westEurope || _Place.northAmerica => 0.4,
    _Place.southEurope || _Place.brazil || _Place.andes => 0.15,
    _Place.levant || _Place.northAfrica => 0.08,
    _ => 0.0,
  };
  if (!dice.chance('eyeLight', lightShare)) return brown;
  return dice.pick('eye', const [Color(0xFF4A78A8), Color(0xFF5E8A5A), Color(0xFF7A5A30), Color(0xFF5B7F9C)]);
}

/// What someone in this role wears to it: clothing, its two colours and what goes with it.
({Clothing clothing, Color cloth, Color accent, Set<Extra> extras}) _outfitOf(
  _Dice dice, {
  required String role,
  required AgeBand age,
  required Presentation presentation,
  required _Place place,
}) {
  final feminine = presentation == Presentation.feminine;
  final cold = _coldPlace(place);
  Color any(String trait, [List<Color> from = ClothColors.everyday]) => dice.pick(trait, from);
  var clothing = Clothing.crew;
  var cloth = any('cloth');
  var accent = any('accent');
  final extras = <Extra>{};

  if (age == AgeBand.child) {
    clothing = dice.pick('clothing', const [Clothing.crew, Clothing.overalls, Clothing.hoodie, Clothing.jersey]);
    cloth = any('cloth', const [
      ClothColors.coral,
      ClothColors.mustard,
      ClothColors.sky,
      ClothColors.mint,
      ClothColors.rose,
      ClothColors.teal,
      ClothColors.white,
    ]);
    accent = any('accent', const [ClothColors.denim, ClothColors.navy, ClothColors.teal, ClothColors.plum, ClothColors.rust]);
    if (dice.chance('headband', feminine ? 0.2 : 0)) extras.add(Extra.headband);
  } else {
    switch (role) {
      case 'café server' || 'market vendor':
        clothing = Clothing.apron;
        cloth = any('cloth', const [ClothColors.white, ClothColors.sand, ClothColors.sky, ClothColors.mint, ClothColors.coral, ClothColors.mustard]);
        accent = any('accent', const [ClothColors.charcoal, ClothColors.teal, ClothColors.navy, ClothColors.olive, ClothColors.rust, ClothColors.plum]);
      case 'waiter':
        clothing = dice.pick('clothing', const [Clothing.apron, Clothing.collar]);
        cloth = ClothColors.white;
        accent = any('accent', const [ClothColors.charcoal, ClothColors.navy, ClothColors.plum]);
        if (clothing == Clothing.collar) cloth = any('cloth', const [ClothColors.charcoal, ClothColors.navy]);
        if (clothing == Clothing.collar) accent = ClothColors.white;
      case 'shop assistant':
        clothing = dice.pick('clothing', const [Clothing.polo, Clothing.collar, Clothing.cardigan]);
        if (dice.chance('lanyard', 0.5)) extras.add(Extra.lanyard);
      case 'taxi driver':
        clothing = dice.pick('clothing', cold ? const [Clothing.polo, Clothing.collar, Clothing.coat] : const [Clothing.polo, Clothing.collar, Clothing.crew]);
        if (dice.chance('cap', 0.18)) extras.add(Extra.cap);
      case 'ticket clerk' || 'post office clerk' || 'bus company desk agent':
        clothing = dice.pick('clothing', const [Clothing.collar, Clothing.polo, Clothing.blazer]);
        cloth = any('cloth', const [ClothColors.navy, ClothColors.denim, ClothColors.teal, ClothColors.charcoal, ClothColors.sky]);
        accent = ClothColors.white;
        if (dice.chance('lanyard', 0.6)) extras.add(Extra.lanyard);
      case 'airline agent':
        clothing = feminine ? dice.pick('clothing', const [Clothing.scarf, Clothing.blazer]) : Clothing.blazer;
        cloth = any('cloth', const [ClothColors.navy, ClothColors.plum, ClothColors.teal]);
        accent = clothing == Clothing.scarf ? any('accent', const [ClothColors.coral, ClothColors.mustard, ClothColors.rose]) : ClothColors.white;
        if (!feminine) extras.add(Extra.tie);
      case 'doctor':
        if (dice.chance('scrubs', 0.45)) {
          clothing = Clothing.scrubs;
          cloth = any('cloth', const [ClothColors.teal, ClothColors.sky, ClothColors.mint, ClothColors.denim]);
        } else {
          clothing = Clothing.coat;
          cloth = ClothColors.white;
          accent = any('accent', const [ClothColors.sky, ClothColors.teal, ClothColors.denim, ClothColors.rose]);
        }
        extras.add(Extra.stethoscope);
      case 'coach':
        clothing = dice.pick('clothing', const [Clothing.jersey, Clothing.hoodie, Clothing.polo]);
        if (dice.chance('cap', 0.3)) {
          extras.add(Extra.cap);
        } else if (dice.chance('headband', 0.2)) {
          extras.add(Extra.headband);
        }
      case 'team lead':
        clothing = dice.pick('clothing', const [Clothing.blazer, Clothing.turtleneck, Clothing.collar]);
        cloth = any('cloth', const [ClothColors.navy, ClothColors.charcoal, ClothColors.plum, ClothColors.teal, ClothColors.rust]);
        accent = any('accent', const [ClothColors.white, ClothColors.sky, ClothColors.sand]);
      case 'colleague':
        clothing = dice.pick('clothing', const [Clothing.collar, Clothing.cardigan, Clothing.turtleneck, Clothing.blazer, Clothing.vneck]);
        if (dice.chance('lanyard', 0.25)) extras.add(Extra.lanyard);
      case 'landlord':
        clothing = dice.pick('clothing', const [Clothing.cardigan, Clothing.collar, Clothing.vneck]);
      case 'friend':
        clothing = dice.pick('clothing', const [Clothing.hoodie, Clothing.crew, Clothing.vneck, Clothing.turtleneck, Clothing.jersey, Clothing.collar]);
        if (dice.chance('headphones', 0.08)) {
          extras.add(Extra.headphones);
        } else if (cold && dice.chance('beanie', 0.1)) {
          extras.add(Extra.beanie);
        }
      case 'host':
        clothing = place == _Place.southAsia && dice.chance('kurta', 0.5)
            ? Clothing.kurta
            : dice.pick('clothing', const [Clothing.collar, Clothing.cardigan, Clothing.vneck, Clothing.crew]);
      default:
        clothing = place == _Place.southAsia && dice.chance('kurta', 0.3)
            ? Clothing.kurta
            : dice.pick(
                'clothing',
                cold
                    ? const [
                        Clothing.crew,
                        Clothing.vneck,
                        Clothing.scarf,
                        Clothing.coat,
                        Clothing.cardigan,
                        Clothing.collar,
                        Clothing.hoodie,
                        Clothing.turtleneck,
                      ]
                    : const [Clothing.crew, Clothing.vneck, Clothing.collar, Clothing.polo, Clothing.cardigan, Clothing.crew],
              );
    }
  }
  // The second colour has to read against the first.
  if (accent == cloth) accent = cloth == ClothColors.white ? ClothColors.navy : ClothColors.white;
  return (clothing: clothing, cloth: cloth, accent: accent, extras: extras);
}

/// The look of [character] in the course [trackId]: always the same for the same person, on every device.
///
/// Who they are comes from the content (their voice, their role); the rest is drawn from what is plausible where the
/// course is spoken. Nothing here is a judgement on a name: two people with the same name in two courses differ.
ClayLook lookFor({required String trackId, required String key, required String role, required String voice, String? ageBand}) {
  final dice = _Dice('$trackId:$key');
  final place = _placeOf(trackId);
  final presentation = voice == 'male' ? Presentation.masculine : Presentation.feminine;
  final lowerRole = role.toLowerCase();
  final age = AgeBand.values.asNameMap()[ageBand] ?? _ageOf(lowerRole, dice, trackId);

  final mix = _skinMix[place]!;
  final skin = dice.weighted('skin', {for (var i = 0; i < mix.length; i++) i + 1: mix[i]});
  final texture = _textureOf(place, skin, dice);
  var hair = _hairOf(dice, presentation: presentation, texture: texture, age: age, place: place);
  final outfit = _outfitOf(dice, role: lowerRole, age: age, presentation: presentation, place: place);
  // A cap, a beanie or headphones sit on short hair or a ponytail, not on a bun or an afro.
  final hatted = outfit.extras.contains(Extra.cap) || outfit.extras.contains(Extra.beanie);
  if (hatted && const {HairStyle.bun, HairStyle.topknot, HairStyle.afro, HairStyle.curlyVolume, HairStyle.headscarf, HairStyle.pigtails}.contains(hair)) {
    hair = presentation == Presentation.feminine ? HairStyle.ponytail : HairStyle.buzz;
  }
  if (hair == HairStyle.headscarf) outfit.extras.removeAll(const [Extra.headphones, Extra.headband, Extra.cap, Extra.beanie]);

  final masculineAdult = presentation == Presentation.masculine && (age == AgeBand.adult || age == AgeBand.elder);
  final facialHair = !masculineAdult
      ? FacialHair.none
      : dice.weighted(
          'facialHair',
          place == _Place.eastAsia || place == _Place.southEastAsia
              ? const {FacialHair.none: 8.5, FacialHair.stubble: 0.8, FacialHair.moustache: 0.4, FacialHair.goatee: 0.3}
              : const {FacialHair.none: 5, FacialHair.stubble: 2, FacialHair.beard: 1.5, FacialHair.moustache: 0.8, FacialHair.goatee: 0.7},
        );
  final glasses = dice.chance('glasses', age == AgeBand.elder ? 0.45 : (age == AgeBand.child ? 0.08 : 0.18))
      ? dice.pick('glassesShape', const [Glasses.round, Glasses.rect])
      : Glasses.none;
  final earrings = presentation == Presentation.feminine && hair != HairStyle.headscarf && dice.chance('earrings', age == AgeBand.child ? 0.1 : 0.45)
      ? (age == AgeBand.child ? Earrings.studs : dice.pick('earringShape', const [Earrings.studs, Earrings.hoops, Earrings.studs]))
      : Earrings.none;

  return ClayLook(
    skin: skin,
    head: age == AgeBand.child ? HeadShape.round : dice.pick('head', HeadShape.values),
    hair: hair,
    hairColor: hair == HairStyle.headscarf ? HairColors.black : _hairColorOf(dice, place: place, skin: skin, age: age),
    clothing: outfit.clothing,
    cloth: outfit.cloth,
    accent: outfit.accent,
    backdrop: dice.pick('backdrop', _backdrops),
    eye: _eyeOf(dice, place: place, skin: skin),
    age: age,
    presentation: presentation,
    facialHair: facialHair,
    glasses: glasses,
    earrings: earrings,
    extras: outfit.extras,
    freckles: skin <= 3 && (age == AgeBand.child || age == AgeBand.teen) && dice.chance('freckles', 0.3),
  );
}

final _looks = <String, ClayLook>{};

/// The look of a lesson character of the course [trackId] (kept: a look is derived once per person).
ClayLook lookOf(StoryCharacter character, {required String trackId}) => _looks['$trackId:${character.key}'] ??= lookFor(
  trackId: trackId,
  key: character.key,
  role: character.role,
  voice: character.voice,
  ageBand: character.ageBand,
);
