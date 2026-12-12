import '../../core/content/content_models.dart';
import '../learn/learn_content.dart';

/// The second visit is a separate conversation. It reuses the original
/// partner's recorded question, but more than one answer makes sense here.
enum Visit { cafe, market, weekend }

typedef Phrase = ({String text, String? latin, String fr, String en});

const _drinks = <String, Phrase>{
  'russian': (text: 'Большой, пожалуйста.', latin: 'Bolshoy, pozhaluysta.', fr: 'Un grand, s’il vous plaît.', en: 'A large one, please.'),
  'lingala': (text: 'Na sukali, mpo na ngai.', latin: null, fr: 'Avec du sucre pour moi.', en: 'With sugar for me.'),
  'swahili': (text: 'Bila maziwa, tafadhali.', latin: null, fr: 'Sans lait, s’il vous plaît.', en: 'Without milk, please.'),
  'arabic-moroccan': (text: 'قهوة كحلة عافاك', latin: 'Qhwa k7la 3afak', fr: 'Un café noir, s’il vous plaît.', en: 'Black coffee, please.'),
  'chinese-simplified': (text: '请给我热的。', latin: 'Qǐng gěi wǒ rè de.', fr: 'Je le voudrais chaud, s’il vous plaît.', en: 'A hot one, please.'),
  'spanish-latin-american': (text: 'Pequeño, por favor.', latin: null, fr: 'Un petit, s’il vous plaît.', en: 'A small one, please.'),
  'spanish-spain': (text: 'Solo, por favor.', latin: null, fr: 'Un café noir, s’il vous plaît.', en: 'Black coffee, please.'),
};

const _repeat = <String, (String, String?)>{
  'russian': ('Повторите, пожалуйста.', 'Povtorite, pozhaluysta.'),
  'lingala': ('Zongelá, nabondeli yo.', null),
  'swahili': ('Tafadhali, unaweza kurudia?', null),
  'arabic-moroccan': ('عاود عافاك', '3awed 3afak'),
  'chinese-simplified': ('请再说一遍。', 'Qǐng zài shuō yí biàn.'),
  'spanish-latin-american': ('¿Me lo puede repetir, por favor?', null),
  'spanish-spain': ('¿Me lo puedes repetir, por favor?', null),
};

/// New phrases have no reference recording. Never play or submit a different
/// sentence under a reused expression id.
Expression _extra(String track, String key, Phrase phrase) => Expression(
  id: 'visit/$track/$key',
  key: key,
  intentKey: key,
  slotId: null,
  speaker: Speaker.learner,
  text: phrase.text,
  forms: [if (phrase.latin case final latin?) ExpressionForm(script: 'Latn', scheme: 'transliteration', text: latin)],
  register: 'polite',
  meanings: {
    'fr': Meaning(meaning: phrase.fr),
    'en': Meaning(meaning: phrase.en),
  },
);

class Encounter {
  final Visit visit;
  final Expression cue, first, alternate, repeat;
  final Expression? followUp;
  const Encounter(this.visit, this.cue, this.first, this.alternate, this.repeat, {this.followUp});

  static Encounter? of(MissionLearnPlan plan) {
    final track = plan.track.id;
    final drink = _drinks[track];
    final again = _repeat[track];
    if (drink == null || again == null) return null;
    final repeat = _extra(track, 'repeat', (text: again.$1, latin: again.$2, fr: 'Pouvez-vous répéter, s’il vous plaît ?', en: 'Could you repeat that, please?'));
    final slots = {
      for (final line in plan.mission.expressions)
        if (line.slotId != null) line.slotId!: line,
    };
    switch (plan.mission.blueprintKey) {
      case 'cafe_order_drink':
        final choice = slots['choice'];
        final cue = slots['options'];
        if (choice == null || cue == null) return null;
        final other = plan.mission.expressions.where((e) => e.text == drink.text && e.byLearner).firstOrNull ?? _extra(track, 'drink', drink);
        return Encounter(Visit.cafe, cue, choice, other, repeat);
      case 'market_ask_price':
        final cue = slots['price'];
        final buy = slots['deal'];
        final decline = slots['no_thanks'];
        if (cue == null || buy == null || decline == null) return null;
        return Encounter(Visit.market, cue, buy, decline, repeat);
      case 'make_weekend_plans':
        final partners = plan.sceneLines.where((l) => !l.byLearner).map((l) => l.expression).toList();
        final decline = slots['decline'];
        final propose = slots['other_time'];
        if (partners.length < 2 || decline == null || propose == null) return null;
        return Encounter(Visit.weekend, partners.first, decline, propose, repeat, followUp: partners[1]);
    }
    return null;
  }
}
