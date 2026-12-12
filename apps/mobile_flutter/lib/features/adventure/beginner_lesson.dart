import '../../core/content/content_bundle.dart';
import '../../core/content/content_models.dart';
import '../../core/learning/journey.dart';
import '../learn/learn_content.dart';
import 'episode.dart';

/// One model at a time. A word or phrase cut from a longer recording has its
/// own local id. It must never be assessed against the full sentence.
typedef _Model = ({String text, String? latin, String fr, String en});

const _drinks = <String, (_Model, _Model?)>{
  'russian': (
    (text: 'Капучино', latin: 'Kapuchino', fr: 'Un cappuccino', en: 'A cappuccino'),
    (text: 'Капучино, пожалуйста.', latin: 'Kapuchino, pozhaluysta.', fr: 'Un cappuccino, s’il vous plaît.', en: 'A cappuccino, please.'),
  ),
  'russian-tea': (
    (text: 'Чай', latin: 'Chay', fr: 'Un thé', en: 'Tea'),
    (text: 'Чай, пожалуйста.', latin: 'Chay, pozhaluysta.', fr: 'Un thé, s’il vous plaît.', en: 'Tea, please.'),
  ),
  'lingala': ((text: 'Kafe', latin: null, fr: 'Un café', en: 'Coffee'), (text: "Kafe, s’il vous plaît.", latin: null, fr: 'Un café, s’il vous plaît.', en: 'Coffee, please.')),
  'swahili': ((text: 'Chai', latin: null, fr: 'Un thé', en: 'Tea'), (text: 'Chai, tafadhali.', latin: null, fr: 'Un thé, s’il vous plaît.', en: 'Tea, please.')),
  'arabic-moroccan': ((text: 'القهوة', latin: 'L9ahwa', fr: 'Le café', en: 'Coffee'), (text: 'واحد القهوة', latin: 'Wa7ed l9ahwa', fr: 'Un café', en: 'One coffee')),
  'chinese-simplified': ((text: '拿铁', latin: 'Nátiě', fr: 'Un latte', en: 'A latte'), (text: '一杯拿铁', latin: 'Yì bēi nátiě', fr: 'Une tasse de latte', en: 'One cup of latte')),
  'spanish-latin-american': (
    (text: 'Un café', latin: null, fr: 'Un café', en: 'A coffee'),
    (text: 'Un café, por favor.', latin: null, fr: 'Un café, s’il vous plaît.', en: 'A coffee, please.'),
  ),
  'spanish-spain': ((text: 'Un café', latin: null, fr: 'Un café', en: 'A coffee'), null),
};

const _prices = <String, _Model>{
  'russian': (text: 'Сколько?', latin: 'Skolko?', fr: 'Combien ?', en: 'How much?'),
  'lingala': (text: 'Ezali boni?', latin: null, fr: 'C’est combien ?', en: 'How much is it?'),
  'swahili': (text: 'Bei gani?', latin: null, fr: 'Quel prix ?', en: 'What price?'),
  'chinese-simplified': (text: '多少钱？', latin: 'Duōshao qián?', fr: 'Combien ça coûte ?', en: 'How much is it?'),
  'spanish-latin-american': (text: '¿Cuánto cuestan?', latin: null, fr: 'Combien ça coûte ?', en: 'How much are they?'),
  'spanish-spain': (text: '¿Cuánto cuesta?', latin: null, fr: 'Combien ça coûte ?', en: 'How much is it?'),
};

Expression _excerpt(String name, _Model phrase) => Expression(
  id: 'beginner/$name',
  key: name,
  intentKey: name,
  slotId: null,
  speaker: Speaker.learner,
  text: phrase.text,
  forms: [if (phrase.latin case final latin?) ExpressionForm(script: 'Latn', scheme: 'transliteration', text: latin)],
  register: 'neutral',
  meanings: {
    'fr': Meaning(meaning: phrase.fr),
    'en': Meaning(meaning: phrase.en),
  },
);

enum BeginnerTask { hello, thanks, recognize, word, combine, repeat, answer, askPrice }

class BeginnerStep {
  const BeginnerStep(this.task, this.model, {this.cue, this.reply});
  final BeginnerTask task;
  final Expression model;
  final Expression? cue, reply;
}

class BeginnerLesson {
  const BeginnerLesson(this.missionKey, this.steps, {this.tea = false});
  final String missionKey;
  final List<BeginnerStep> steps;
  final bool tea;

  static String? assetOf(Expression line) => line.id.startsWith('beginner/') ? 'assets/sounds/${line.id}.mp3' : null;
  static bool hasDrink(String track) => _drinks.containsKey(track);

  // These two expressions are shared across goals in a course. Reuse whole
  // recordings when possible and isolate only the words that need it.
  static BeginnerLesson? foundations(Course course) {
    final track = course.track.id;
    final lines = course.missions.expand((m) => m.expressions);
    Expression? whole(String text) => lines.where((e) => e.text == text).firstOrNull;
    Expression cut(String key, String text, String? latin, String fr, String en) => _excerpt('$track-$key', (text: text, latin: latin, fr: fr, en: en));
    final hello = switch (track) {
      'russian' => whole('Добрый день!'),
      'lingala' => whole('Mbote!'),
      'swahili' => cut('hello', 'Mambo!', null, 'Salut !', 'Hi!'),
      'arabic-moroccan' => whole('سلام'),
      'chinese-simplified' => whole('你好！'),
      'spanish-spain' || 'spanish-latin-american' => cut('hello', '¡Hola!', null, 'Bonjour !', 'Hello!'),
      _ => lines.where((e) => e.byLearner && e.slotId == 'greeting').firstOrNull,
    };
    final thanks = switch (track) {
      'russian' => cut('thanks', 'Спасибо!', 'Spasibo!', 'Merci !', 'Thank you!'),
      'lingala' => cut('thanks', 'Matondi!', null, 'Merci !', 'Thank you!'),
      'swahili' => cut('thanks', 'Asante!', null, 'Merci !', 'Thank you!'),
      'arabic-moroccan' => whole('شكرا'),
      'chinese-simplified' => cut('thanks', '谢谢！', 'Xièxie!', 'Merci !', 'Thank you!'),
      'spanish-latin-american' => whole('¡Gracias!'),
      'spanish-spain' => whole('Gracias.'),
      _ => lines.where((e) => e.byLearner && e.slotId == 'thanks' && e.intentKey == 'thank').firstOrNull,
    };
    if (hello == null || thanks == null) return null;
    return BeginnerLesson(Journey.basicsKey, [BeginnerStep(BeginnerTask.hello, hello), BeginnerStep(BeginnerTask.thanks, thanks), BeginnerStep(BeginnerTask.recognize, hello)]);
  }

  /// The short route stays replayable even if the learner tried the old café
  /// before choosing (or coming back to) the beginner level.
  static BeginnerLesson? of(MissionLearnPlan plan, {bool tea = false}) {
    final track = plan.track.id;
    final m = plan.mission;
    final episode = Episode.of(plan);
    if (episode == null) return null;
    final opening = episode.turns.first;
    if (m.blueprintKey == 'cafe_order_drink' && hasDrink(track)) {
      final useTea = track == 'russian' && tea;
      final name = useTea ? 'russian-tea' : track;
      final pair = _drinks[name]!;
      final word = _excerpt('$name-word', pair.$1);
      final order = pair.$2 == null ? opening.model : _excerpt('$name-order', pair.$2!);
      return BeginnerLesson(m.key, [
        BeginnerStep(BeginnerTask.word, word),
        BeginnerStep(BeginnerTask.combine, order),
        BeginnerStep(BeginnerTask.answer, order, cue: opening.question),
      ], tea: useTea);
    }
    if (m.blueprintKey == 'market_ask_price') {
      final price = plan.mission.expressions.where((line) => !line.byLearner && line.slotId == 'price').firstOrNull;
      final phrase = _prices[track];
      final short = phrase == null ? opening.model : _excerpt('$track-price', phrase);
      return BeginnerLesson(m.key, [BeginnerStep(BeginnerTask.repeat, short), BeginnerStep(BeginnerTask.askPrice, short, reply: price)]);
    }

    // The first encounters introduce one actual learner line before the
    // partner speaks. Don't require a second reply or a change of intent yet.
    final goal = switch (m.blueprintKey) {
      'greet_and_introduce' => 'my_name',
      'ask_directions' => 'where_is',
      'take_taxi' => 'hail',
      'meet_neighbour' => 'new_neighbour',
      'buy_ice_cream' => 'scoop',
      _ => null,
    };
    final slot = goal == null ? null : plan.exchanges.where((x) => x.answer.slotId == goal).firstOrNull;
    final answer = slot?.answer ?? opening.model;
    final cue = slot == null ? opening.question : slot.cue;
    final excuse = m.blueprintKey == 'ask_directions' ? m.learnerExpressions.where((e) => e.slotId == 'excuse_me').firstOrNull : null;
    final at = plan.sceneLines.indexWhere((x) => x.expression.id == answer.id);
    final next = at < 0 ? null : plan.sceneLines.elementAtOrNull(at + 1);
    return BeginnerLesson(m.key, [
      if (excuse != null) BeginnerStep(BeginnerTask.repeat, excuse),
      BeginnerStep(BeginnerTask.repeat, answer),
      BeginnerStep(BeginnerTask.answer, answer, cue: cue, reply: cue == null && next?.byLearner == false ? next?.expression : null),
    ]);
  }

  int resume(Journey path) {
    if (path.visits.contains('first/$missionKey/done')) return 0;
    for (int i = steps.length - 1; i > 0; i--) {
      if (path.visits.contains(checkpoint(i))) return i;
    }
    return 0;
  }

  String checkpoint(int next) => 'first/$missionKey/${tea ? "tea" : "regular"}/$next';
  Journey finishStep(Journey path, int index) {
    if (index + 1 < steps.length) return path.visit(checkpoint(index + 1));
    final done = path.visit('first/$missionKey/done');
    return missionKey == Journey.basicsKey ? done : done.visit('episode/$missionKey');
  }
}
