import '../../../core/backend/speech_check.dart';
import '../../../core/content/content_bundle.dart';
import 'neighborhood.dart';

part 'first_words.dart';

class Phrase {
  const Phrase(this.ru, this.latin, this.fr, {this.id, this.clip, this.word, this.audio});
  final String ru, latin, fr;
  final String? id, clip, word;
  final Future<String?> Function()? audio;
}

class Reply {
  const Reply(this.phrase, this.next, [this.alternatives = '']);
  final Phrase phrase;
  final String next;
  final String alternatives;
  bool accepts(String words) {
    final said = _bare(words);
    final options = [
      for (final s in [phrase.ru, phrase.latin, ...alternatives.split('|')])
        if (s.isNotEmpty) _bare(spokenWords(s)),
    ];
    if (options.contains(said)) return true;
    // A recogniser writes « 10 » where the learner said « десять ». Compare
    // in figures only then: written out, « одна » and « один » still differ.
    if (!said.contains(RegExp(r'\d'))) return false;
    final heard = figures(said);
    return options.any((s) => figures(s) == heard);
  }
}

// A Latin reading marks a soft sign with an apostrophe (« den' »). Typed
// without it, the same word was refused.
String _bare(String words) => words.replaceAll("'", '');

/// Whether two answers are the same words, whatever their case, punctuation
/// or soft-sign apostrophes.
bool sameWords(String a, String b) => _bare(spokenWords(a)) == _bare(spokenWords(b));

const _numbers = {
  'ноль': 0, 'один': 1, 'одна': 1, 'одно': 1, 'одну': 1, 'два': 2, 'две': 2, 'три': 3, 'четыре': 4, //
  'пять': 5, 'шесть': 6, 'семь': 7, 'восемь': 8, 'девять': 9, 'десять': 10, 'одиннадцать': 11, 'двенадцать': 12,
  'тринадцать': 13, 'четырнадцать': 14, 'пятнадцать': 15, 'шестнадцать': 16, 'семнадцать': 17, 'восемнадцать': 18,
  'девятнадцать': 19, 'двадцать': 20, 'тридцать': 30, 'сорок': 40, 'пятьдесят': 50, 'шестьдесят': 60, 'семьдесят': 70,
  'восемьдесят': 80, 'девяносто': 90, 'сто': 100, 'двести': 200, 'триста': 300, 'четыреста': 400, 'пятьсот': 500,
  'шестьсот': 600, 'семьсот': 700, 'восемьсот': 800, 'девятьсот': 900, 'первый': 1, 'первая': 1, 'первое': 1,
  'первую': 1, 'второй': 2, 'вторая': 2, 'второе': 2, 'вторую': 2, 'третий': 3, 'третья': 3, 'третье': 3, 'третью': 3,
};
const _endings = {'й', 'я', 'е', 'го', 'ой', 'ый', 'ий', 'ая', 'ое', 'ую', 'м'};

/// The same words with every number in figures, the way a recogniser writes
/// them: « десять пятнадцать » and « 10:15 » both give « 10 15 », and
/// « двадцать пять » gives « 25 ». Takes words already through [spokenWords].
String figures(String words) {
  final out = <String>[];
  int? sum;
  var last = 0;
  void flush() {
    if (sum != null) out.add('$sum');
    sum = null;
  }

  for (final w in words.split(' ')) {
    final n = _numbers[w];
    if (n == null) {
      flush();
      // « 3-й ряд »: the ending of an ordinal written in figures.
      if (_endings.contains(w) && out.isNotEmpty && int.tryParse(out.last) != null) continue;
      out.add(w);
      continue;
    }
    // A smaller number goes on from a round one: 20 and 5, 100 and 40.
    final goesOn = sum != null && (last >= 100 && n < 100 || last >= 20 && last < 100 && n < 10);
    if (!goesOn) flush();
    sum = (sum ?? 0) + n;
    last = n;
  }
  flush();
  return out.join(' ');
}

/// The words of a mission sentence, one learning step each. A preposition
/// with no vowel (« в », « с », « к ») stays with the word it leads: nobody
/// says it alone, and no recogniser returns it alone.
List<String> missionWords(String ru) {
  final out = <String>[];
  String? lead;
  for (final w in ru.split(RegExp(r'\s+'))) {
    final said = spokenWords(w);
    if (said.isEmpty) continue;
    final word = lead == null ? w : '$lead $w';
    if (RegExp(r'^[бвгджзйклмнпрстфхцчшщъь]+$').hasMatch(said)) {
      lead = word;
      continue;
    }
    out.add(word);
    lead = null;
  }
  if (lead != null) out.isEmpty ? out.add(lead) : out[out.length - 1] = '${out.last} $lead';
  return out;
}

class Exchange {
  const Exchange(this.line, this.goal, this.replies);
  final Phrase line;
  final String goal;
  final List<Reply> replies;
  bool get finished => replies.isEmpty;
}

/// Typed and transcribed answers use the same branches. Check full words:
/// "не хочу чай" should never count as a successful order for tea.
class StreetDialogue {
  StreetDialogue(this.person, Course course, {this.familiar = false, this.usual, this.practice, this.level = 3}) {
    if (person.lesson.isEmpty || practice != null) return;
    final mission = course.missions.firstWhere((m) => m.key == 'russian_${person.lesson}');
    for (final e in mission.expressions) {
      lines[e.key] = Phrase(e.text, e.romanization ?? '', e.meaningIn('fr')!.meaning, id: e.id);
    }
  }
  final Neighbor person;
  int level;
  int part = 0;

  // In an explicit mission, every word still has to be produced. Keep the
  // complete recording as the listening prompt, and never synthesize fragments.
  late final List<String> _words = practice == null ? const [] : missionWords(practice!.ru);
  int get chunk => level == 1 ? 1 : 2;
  bool get segmented => level <= 2 && _words.length > chunk;
  int get parts => (_words.length / chunk).ceil();
  bool get shortTalk => level <= 2 && practice == null;
  String get stepLabel => segmented
      ? '${part + 1}/$parts'
      : stage == 'start'
      ? '1/2'
      : '2/2';

  /// Goes on after the words already produced on the written path, so that
  /// choosing « Parler » half-way does not start the sentence again.
  void resume(int words) {
    if (!segmented || words <= 0) return;
    part = (words ~/ chunk).clamp(0, parts - 1);
    if (part > 0) stage = 'segment';
  }

  void setLevel(int value) {
    if (level == value) return;
    if (stage != 'end' && (practice != null || value <= 2 || level <= 2)) {
      // Only preserve stages which have the same meaning on both paths.
      if (!(stage == 'meet' && person == Neighbor.olga || stage == 'size' && person == Neighbor.dima)) stage = 'start';
    }
    part = 0;
    retry = false;
    level = value;
  }

  final bool familiar;
  final String? usual;
  final Phrase? practice;
  final lines = <String, Phrase>{};
  String stage = 'start';
  bool retry = false, tea = false;
  static const coffee = Phrase('Капучино, пожалуйста.', 'Kapuchino, pozhaluysta.', 'Un cappuccino, s’il vous plaît.', clip: 'russian-order');
  static const chai = Phrase('Чай, пожалуйста.', 'Chay, pozhaluysta.', 'Un thé, s’il vous plaît.', clip: 'russian-tea-order');
  static const thanks = Phrase('Спасибо!', 'Spasibo!', 'Merci !', clip: 'russian-thanks');
  static const large = Phrase('Большой, пожалуйста.', 'Bolshoy, pozhaluysta.', 'Grand, s’il vous plaît.', clip: 'russian-large');
  static const pet = Phrase('Как зовут вашу собаку?', 'Kak zovut vashu sobaku?', 'Comment s’appelle votre chien ?', clip: 'russian-pet');
  static const dog = Phrase('Его зовут Рыжик! А я Ольга.', 'Yego zovut Ryzhik! A ya Olga.', 'Il s’appelle Ryjik ! Et moi, c’est Olga.', clip: 'russian-dog');
  static const repeat = Phrase(
    'Не понимаю. Повторите, пожалуйста.',
    'Ne ponimayu. Povtorite, pozhaluysta.',
    'Je ne comprends pas. Répétez, s’il vous plaît.',
    clip: 'russian-repeat-f',
  );
  static const teaServed = Phrase(
    'Вот ваш чай. Что-нибудь ещё?',
    'Vot vash chay. Chto-nibud yeshchyo?',
    'Voici votre thé. Autre chose ?',
    clip: 'russian-tea-served',
  );
  static const streetHello = Phrase('Вам помочь?', 'Vam pomoch?', 'Je peux vous aider ?', id: 'russian_ch1:russian_meet_neighbour:offer_help_variant_10');
  static const dogQuestion = Reply(pet, 'dog', 'как его зовут|как зовут собаку|как зовут пса|kak zovut sobaku');

  static const repeatMale = Phrase(
    'Не понимаю. Повторите, пожалуйста.',
    'Ne ponimayu. Povtorite, pozhaluysta.',
    'Je ne comprends pas. Répétez, s’il vous plaît.',
    clip: 'russian-repeat-m',
  );
  Phrase get prompt {
    if (!retry || level <= 2) return exchange.line;
    return person == Neighbor.dima || person == Neighbor.dmitri ? repeatMale : repeat;
  }

  Exchange get exchange {
    Phrase line(String key) => lines[key]!;
    Reply say(String key, String to, [String alt = '']) => Reply(line(key), to, alt);
    Exchange at(String key, String goal, List<Reply> replies) => Exchange(line(key), goal, replies);
    final bye = Reply(thanks, 'end', 'большое спасибо|спасибо большое|до свидания|spasibo bolshoe');
    if (shortTalk) return _shortTalk();
    if (practice case final target?) {
      if (level <= 2 && stage == 'end') return const Exchange(thanks, '', []);
      if (level <= 2 && !segmented) return Exchange(target, target.fr, [Reply(target, 'end')]);
      if (segmented) {
        final segment = _words.skip(part * chunk).take(chunk).join(' ');
        final model = Phrase(segment, romanize(segment), '', word: _recorded.contains(segment) ? segment : null);
        return Exchange(target, target.fr, [Reply(model, part + 1 == parts ? 'end' : 'segment')]);
      }
      return stage == 'start'
          ? Exchange(cityPhrase('Послушайте и повторите.', 'Écoutez et répétez.'), target.fr, [Reply(target, 'end')])
          : Exchange(cityPhrase('До скорой встречи!', 'À très vite !'), '', []);
    }
    if (person == Neighbor.dima && stage == 'start' && usual != null) {
      final order = usual == 'tea' ? chai : coffee;
      return Exchange(cityPhrase('Как обычно?', 'Comme d’habitude ?'), 'Confirmez votre commande ou changez de boisson.', [
        Reply(order, 'size', order == chai ? 'чай' : 'капучино'),
        Reply(order == chai ? coffee : chai, 'size', order == chai ? 'капучино' : 'чай'),
      ]);
    }
    return switch (person) {
      Neighbor.dima => switch (stage) {
        'start' => at('dima_hello', 'Commandez une boisson.', const [
          Reply(
            coffee,
            'size',
            'капучино|мне капучино|можно капучино|мне капучино пожалуйста|я хочу капучино|я хотел бы капучино пожалуйста|я хотела бы капучино пожалуйста|kapuchino',
          ),
          Reply(chai, 'size', 'чай|чёрный чай|можно чай|мне чай пожалуйста|чай без сахара|можно чёрный чай пожалуйста|chay'),
        ]),
        'size' => at('options', 'Précisez la taille de votre boisson.', [
          say('choice', 'serve', 'маленький|маленький спасибо|маленький капучино|malenkiy|маленькую'),
          const Reply(large, 'serve', 'большой|большой спасибо|большой капучино|bolshoy|bol\'shoy pozhaluysta'),
        ]),
        'serve' => Exchange(tea ? teaServed : line('dima_coffee'), 'Demandez l’addition ou remerciez Dima.', [
          say('bill', 'bill', 'счет|можно счет|можно счет пожалуйста'),
          say('thanks', 'end', 'спасибо|нет спасибо'),
        ]),
        'bill' => at('dima_total', 'Remerciez Dima.', [say('thanks', 'end', 'спасибо'), bye]),
        _ => at('dima_bye', '', []),
      },
      Neighbor.olga => switch (stage) {
        'start' => at('olga_morning', 'Saluez votre voisine.', [
          say('greeting', 'meet', 'привет|добрый день|privet'),
          say('greet_hello_variant_8', 'meet'),
          dogQuestion,
        ]),
        'meet' => at('olga_not_met', 'Faites connaissance avec Olga.', [say('your_name', 'name', 'как тебя зовут|а как вас зовут'), dogQuestion]),
        'name' => at('olga_name', 'Réagissez ou posez une question sur le chien.', [
          say('nice_to_meet', 'farewell', 'приятно познакомиться'),
          dogQuestion,
          say('how_are_you', 'how', 'как дела'),
        ]),
        'dog' => Exchange(dog, 'Répondez à Olga.', [
          say('nice_to_meet', 'farewell', 'какой милый|очень милый|приятно познакомиться'),
          say('how_are_you', 'how', 'как дела'),
        ]),
        'how' => at('olga_fine', 'Dites comment vous allez.', [say('fine', 'farewell', 'хорошо|хорошо спасибо|все хорошо'), say('goodbye', 'end')]),
        'farewell' => at('olga_hurry', 'Dites au revoir.', [say('goodbye', 'end', 'пока'), say('say_goodbye_variant_9', 'end')]),
        _ => at('olga_bye', '', []),
      },
      Neighbor.valentina => switch (stage) {
        'start' => at('valya_hello', 'Demandez le prix des pommes.', [
          say('how_much', 'price', 'сколько стоят яблоки|почем эти яблоки|сколько стоит килограмм яблок|сколько|skolko stoyat yabloki'),
          say('ask_price_variant_8', 'price'),
        ]),
        'price' => at('price', 'Négociez le prix ou acceptez.', [
          say('lower', 'lower', 'можно дешевле|можно подешевле'),
          say('deal', 'pears', 'беру|да беру'),
          say('expensive', 'haggle'),
        ]),
        'haggle' => at('valya_homegrown', 'Proposez un autre prix.', [
          say('offer_lower_price_variant_9', 'lower', 'давайте за сто|за сто'),
          say('lower', 'lower'),
        ]),
        'lower' => at('valya_deal', 'Acceptez ou refusez l’offre.', [say('deal', 'pears', 'беру|хорошо'), say('no_thanks', 'end', 'нет спасибо')]),
        'pears' => at('valya_pears', 'Répondez à la proposition.', [say('no_thanks', 'end', 'нет спасибо|нет'), say('deal', 'end', 'да|да спасибо')]),
        _ => at('valya_bye', '', []),
      },
      Neighbor.dmitri => switch (stage) {
        'start' => Exchange(streetHello, 'Demandez le chemin de la gare.', [
          say('where_is', 'route', 'где вокзал|где находится вокзал|как дойти до вокзала'),
          say('ask_where_is_variant_4', 'route'),
        ]),
        'route' => at('straight', 'Demandez de répéter ou de ralentir.', [
          say('repeat', 'again', 'повторите|еще раз пожалуйста'),
          say('slower', 'slow', 'помедленнее пожалуйста'),
          say('far', 'near'),
        ]),
        'again' || 'slow' => at(stage == 'again' ? 'dmitry_again' : 'dmitry_slowly', 'Demandez la distance à pied.', [
          say('far', 'near', 'далеко'),
          say('ask_is_it_far_variant_8', 'near', 'сколько минут пешком'),
        ]),
        'near' => at('near', 'Remerciez Dmitri.', [say('thanks', 'end', 'спасибо за помощь'), bye]),
        _ => at('dmitry_bye', '', []),
      },
      _ => switch (stage) {
        'start' => Exchange(
          familiar ? cityPhrase('Снова вы! Как дела?', 'Vous revoilà ! Comment ça va ?') : cityPhrase('Чем могу помочь?', 'Comment puis-je vous aider ?'),
          person.profile.play,
          [
            Reply(cityPhrase(person.profile.ru, person.profile.fr), 'activity'),
            Reply(cityPhrase('Расскажите о себе.', 'Parlez-moi de vous.'), 'about'),
            if (familiar) Reply(cityPhrase('Всё хорошо, спасибо!', 'Tout va bien, merci !'), 'activity'),
          ],
        ),
        'about' => Exchange(cityPhrase(introductions[person.slot], person.profile.bio), person.profile.play, [
          Reply(cityPhrase(person.profile.ru, person.profile.fr), 'activity'),
          bye,
        ]),
        'activity' => Exchange(cityPhrase(person.profile.answer, person.profile.translation), 'Réagissez à la proposition.', [
          Reply(cityPhrase('Хорошая идея!', 'Bonne idée !'), 'end'),
          bye,
        ]),
        _ => Exchange(cityPhrase('До скорой встречи!', 'À bientôt !'), '', []),
      },
    };
  }

  void choose(Reply r) {
    if (r.next == 'segment') part++;
    if (person == Neighbor.dima && stage == 'start') tea = r.phrase == chai || r.phrase.word == 'Чай';
    stage = r.next;
    retry = false;
  }

  bool respond(String text, {required int level, int choice = 0}) {
    final words = spokenWords(text);
    final answers = exchange.replies;
    if (words.isEmpty || answers.isEmpty) return false;
    if (segmented) {
      // The whole sentence in one take counts at any point. It used to count
      // only before the first word, then was refused.
      if (Reply(practice!, 'end').accepts(words)) {
        choose(Reply(practice!, 'end'));
        return true;
      }
      // So do the next few words said together.
      for (var n = parts - part; n > 1; n--) {
        final run = _words.skip(part * chunk).take(n * chunk).join(' ');
        if (!Reply(Phrase(run, romanize(run), ''), '').accepts(words)) continue;
        if (part + n >= parts) {
          choose(Reply(practice!, 'end'));
        } else {
          part += n;
          stage = 'segment';
          retry = false;
        }
        return true;
      }
    }
    Reply? reply;
    if (level == 1) {
      if (answers.first.accepts(words)) reply = answers.first;
    } else if (level == 2) {
      // The highlighted choice, or any other on the list: saying the second
      // one without tapping it first was marked wrong.
      final selected = answers[choice.clamp(0, answers.length - 1)];
      reply = selected.accepts(words) ? selected : answers.where((r) => r.accepts(words)).firstOrNull;
    } else {
      reply = answers.where((r) => r.accepts(words)).firstOrNull;
      if (level == 5 && reply == null) {
        // Local conversation without a live session can also change topics.
        if (person == Neighbor.olga && dogQuestion.accepts(words)) reply = dogQuestion;
        if (person == Neighbor.dima && ['можно вместо кофе чай', 'а можно вместо кофе чай', 'чай', 'чай пожалуйста'].contains(words)) {
          tea = true;
          reply = const Reply(chai, 'size');
        }
        if (['до свидания', 'пока', 'спасибо до свидания'].contains(words)) reply = const Reply(thanks, 'end');
      }
    }
    if (reply == null) {
      retry = true;
      return false;
    }
    choose(reply);
    return true;
  }
}

Phrase cityPhrase(String ru, String fr) => Phrase(ru, romanize(ru), fr);
String romanize(String text) {
  const from = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя';
  const to = [
    'a',
    'b',
    'v',
    'g',
    'd',
    'e',
    'yo',
    'zh',
    'z',
    'i',
    'y',
    'k',
    'l',
    'm',
    'n',
    'o',
    'p',
    'r',
    's',
    't',
    'u',
    'f',
    'kh',
    'ts',
    'ch',
    'sh',
    'shch',
    '',
    'y',
    '',
    'e',
    'yu',
    'ya',
  ];
  return text.toLowerCase().split('').map((c) {
    final i = from.indexOf(c);
    return i < 0 ? c : to[i];
  }).join();
}
