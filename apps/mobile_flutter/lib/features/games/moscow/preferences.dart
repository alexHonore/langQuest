import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/services/learner_store.dart';
import 'script.dart';

const jackets = [
  Color(0xff85279d),
  Color(0xfff36741),
  Color(0xff007e86),
  Color(0xff364a78),
  Color(0xff292c44),
  Color(0xffe8a031),
  Color(0xfff7efdf),
  Color(0xff263025),
  Color(0xff9b4d2e),
  Color(0xffbd2342),
  Color(0xffe9789a),
  Color(0xff80b7e9),
];
const jacketNames = ['Prune', 'Corail', 'Sarcelle', 'Bleu', 'Anthracite', 'Miel', 'Ivoire', 'Forêt', 'Cuir', 'Carmin', 'Rose', 'Ciel'];
const tones = [Color(0xffffd2ae), Color(0xffefad76), Color(0xffc27a48), Color(0xff955130), Color(0xff653320), Color(0xff43261e)];
const hairColors = [
  Color(0xff43241d),
  Color(0xff241f28),
  Color(0xffb24525),
  Color(0xffdb953e),
  Color(0xff9e97a3),
  Color(0xff895139),
  Color(0xfff2d8a7),
  Color(0xff5c3877),
  Color(0xffdd6098),
  Color(0xff265179),
];
const hairNames = ['Brun', 'Noir', 'Roux', 'Blond', 'Gris', 'Châtain', 'Platine', 'Violet', 'Rose', 'Bleu'];
const trousers = [
  Color(0xff344d8a),
  Color(0xff302c40),
  Color(0xffbd8346),
  Color(0xff465c47),
  Color(0xff78334e),
  Color(0xfff7ebcc),
  Color(0xff161b27),
  Color(0xff80a9cd),
  Color(0xff918894),
  Color(0xff734538),
  Color(0xff6250ac),
  Color(0xffbf3149),
];
const trouserNames = ['Jean', 'Ardoise', 'Camel', 'Kaki', 'Bordeaux', 'Écru', 'Noir', 'Ciel', 'Gris', 'Café', 'Violet', 'Carmin'];
// The first four are the original hat colours. Keep indices stable in local saves.
const accessoryColors = [
  Color(0xffffac0a),
  Color(0xff6487fa),
  Color(0xff139679),
  Color(0xffdb342f),
  Color(0xff272330),
  Color(0xfffff4df),
  Color(0xff244380),
  Color(0xff8042b0),
  Color(0xffe65b94),
  Color(0xff687349),
  Color(0xff85432b),
  Color(0xff9495a7),
];
const accessoryNames = ['Jaune', 'Bleu', 'Vert', 'Rouge', 'Noir', 'Crème', 'Marine', 'Violet', 'Rose', 'Kaki', 'Cognac', 'Gris'];
const hairStyles = [
  'Boucles',
  'Courts',
  'Carré',
  'Tresses',
  'Queue basse',
  'Rasés',
  'Dégradé',
  'Raie de côté',
  'Pompadour',
  'Afro',
  'Vanilles',
  'Chignon haut',
  'Ondulations',
  'Deux chignons',
  'Longs lisses',
  'Crête',
];

enum AvatarSex {
  neutral('Neutre'),
  female('Femme'),
  male('Homme');

  const AvatarSex(this.label);
  final String label;
}

enum FacialHair {
  none('Sans'),
  moustache('Moustache'),
  beard('Barbe courte');

  const FacialHair(this.label);
  final String label;
}

enum Outfit {
  hoodie('Sweat à capuche'),
  varsity('Blouson'),
  coat('Manteau'),
  suit('Costume'),
  polo('Polo'),
  overshirt('Surchemise'),
  puffer('Doudoune'),
  knit('Pull rayé'),
  moto('Veste de moto'),
  cardigan('Cardigan');

  const Outfit(this.label);
  final String label;
}

enum Bottom {
  jeans('Jean'),
  cargo('Cargo'),
  joggers('Jogging'),
  skirt('Jupe plissée');

  const Bottom(this.label);
  final String label;
}

enum Footwear {
  sneakers('Baskets'),
  boots('Bottines'),
  derby('Derbies');

  const Footwear(this.label);
  final String label;
}

class Look {
  AvatarSex sex = AvatarSex.neutral;
  FacialHair facialHair = FacialHair.none;
  Outfit outfit = Outfit.hoodie;
  Bottom bottom = Bottom.jeans;
  Footwear shoes = Footwear.sneakers;
  int skin = 2, hair = 0, color = 0, jacket = 0, pants = 0;
  bool hasHat = true, glasses = false, backpack = true;
  int hat = 0, frames = 4, bag = 0, bands = 0, scarf = 5, tie = 3;
  int? shoeColor;
  bool get hasBands => hair == 3 || hair == 4 || hair == 11 || hair == 13;

  Look();
  Look.from(Map m) {
    int index(String k, int count, [int initial = 0]) => m[k] is int && (m[k] as int) >= 0 && (m[k] as int) < count ? m[k] as int : initial;
    T choice<T extends Enum>(String key, List<T> values) => values.firstWhere((v) => v.name == m[key], orElse: () => values.first);
    sex = choice('sex', AvatarSex.values);
    facialHair = choice('facialHair', FacialHair.values);
    outfit = choice('outfit', Outfit.values);
    bottom = choice('bottom', Bottom.values);
    shoes = choice('shoes', Footwear.values);
    skin = index('skin', tones.length, 2);
    hair = index('hair', hairStyles.length);
    color = index('color', hairColors.length);
    jacket = index('jacket', jackets.length);
    pants = index('pants', trousers.length);
    // Before colour was separate from visibility, 4 meant "no hat".
    final legacy = !m.containsKey('hasHat');
    hasHat = legacy ? m['hat'] != 4 : m['hasHat'] != false;
    hat = index('hat', legacy ? 4 : accessoryColors.length);
    glasses = m['glasses'] == true;
    backpack = m['backpack'] != false;
    frames = index('frames', accessoryColors.length, 4);
    bag = index('bag', accessoryColors.length);
    bands = index('bands', accessoryColors.length);
    scarf = index('scarf', accessoryColors.length, 5);
    tie = index('tie', accessoryColors.length, 3);
    final shoe = index('shoeColor', accessoryColors.length, -1);
    shoeColor = shoe == -1 ? null : shoe;
  }
  Map<String, Object?> toJson() => {
    'sex': sex.name,
    'facialHair': facialHair.name,
    'outfit': outfit.name,
    'bottom': bottom.name,
    'shoes': shoes.name,
    'skin': skin,
    'hair': hair,
    'color': color,
    'jacket': jacket,
    'pants': pants,
    'hat': hat,
    'hasHat': hasHat,
    'glasses': glasses,
    'backpack': backpack,
    'frames': frames,
    'bag': bag,
    'bands': bands,
    'scarf': scarf,
    'tie': tie,
    'shoeColor': shoeColor,
  };
}

/// Slider percentages relative to the current Moscow movement defaults.
class MovementSettings {
  int speed = 100, sensitivity = 100, camera = 100;
  static const minimum = 50, maximum = 150, maxSensitivity = 200;
  MovementSettings();
  MovementSettings.from(Map m, {bool quick = true}) {
    int percent(String key, {int limit = maximum, int fallback = 100}) {
      final value = m[key];
      return value is int ? value.clamp(minimum, limit) : fallback;
    }

    speed = percent('speed');
    sensitivity = percent('sensitivity', limit: maxSensitivity);
    // Keep the former slow switch at three quarters of the default rate.
    camera = percent('camera', fallback: quick ? 100 : 75);
  }
  void reset() => speed = sensitivity = camera = 100;
  Map<String, int> toJson() => {'speed': speed, 'sensitivity': sensitivity, 'camera': camera};
}

class CitySettings {
  static const key = 'moscow.v1';
  Look look = Look();
  MovementSettings movement = MovementSettings();
  int level = 1;
  bool? autoVoice;
  bool sound = true, saver = false;

  /// How Russian is written. It is the choice made for the course in the app
  /// (Réglages › Affichage), copied here by the screen so that every panel
  /// reads it from the same place. Never saved with these preferences: the
  /// city used to keep a switch of its own, which could contradict the app.
  ScriptDisplay script = ScriptDisplay.nativeFirst;
  CitySettings();
  CitySettings.load(LearnerStore store) {
    try {
      final m = jsonDecode(store.readHistory(key) ?? '{}');
      if (m is! Map) return;
      if (m['avatar'] is Map) look = Look.from(m['avatar']);
      if (m['level'] is int) level = (m['level'] as int).clamp(1, 5);
      movement = MovementSettings.from(m['movement'] is Map ? m['movement'] : const {}, quick: m['quick'] != false);
      sound = m['sound'] != false;
      if (m['autoVoice'] is bool) autoVoice = m['autoVoice'] as bool;
      saver = m['saver'] == true;
    } on FormatException {
      /* Unreadable preferences use the initial look. */
    }
  }
  Future<void> save(LearnerStore store) => store.writeHistory(
    key,
    jsonEncode({
      'avatar': look,
      'level': level,
      'movement': movement,
      'sound': sound,
      if (autoVoice != null) 'autoVoice': autoVoice,
      'saver': saver,
    }),
  );
}
