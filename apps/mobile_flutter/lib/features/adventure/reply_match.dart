import '../../core/backend/speech_check.dart';
import '../../core/content/content_models.dart';
import '../learn/learn_content.dart';

/// Local fallback for typed replies and clear transcripts. Compare a whole
/// thought. Never use a keyword or an intent alone: two orders can name
/// different drinks, and two "agree" lines can concede different points.
bool acceptsParaphrase(MissionLearnPlan plan, Expression target, String input) {
  if (target.personal || input.length > 1200) return false;
  final heard = spokenWords(input);
  if (heard.isEmpty || heard == spokenWords(target.text)) return false;
  final track = plan.track.id;
  final scene = plan.mission.blueprintKey;
  final references = <String>[
    target.text,
    ?target.romanization,
    for (final other in plan.phrases)
      if (other.id != target.id &&
          !other.personal &&
          other.intentKey == target.intentKey &&
          normalizeForCompare(plan.shortMeaningOf(other)) == normalizeForCompare(plan.shortMeaningOf(target))) ...[
        other.text,
        ?other.romanization,
      ],
    ...?_variants[(track, scene, target.key)],
  ];
  final text = _form(track, heard);
  if (text.isEmpty) return false;
  if (references.any((s) => _form(track, spokenWords(s)) == text)) return true;
  if (track != 'english' || scene != 'friendly_debate') return false;
  // Combinations of hedges and clauses are more useful than requiring a
  // particular filler, contraction or word order from the model recording.
  return switch (target.key) {
    'disagree' => _doubt.hasMatch(text),
    'opinion' => _downtown.hasMatch(text),
    'because' => _reason.hasMatch(text),
    'agree' => _point.hasMatch(text),
    'what_do_you_think' => _commute.hasMatch(text),
    _ => false,
  };
}

final _doubt = RegExp(
  r'^(?:(?:i see (?:what you mean|your point)|i understand|that may be true|maybe|perhaps|fair enough|i get that) but )?'
  r'(?:i am not (?:really |quite |entirely |totally |so |too )?(?:sure(?: about (?:that|it)| (?:that )?i (?:quite )?agree(?: with (?:you|that))?)?'
  r'|convinced(?: about that| by that)?|certain(?: about that)?)'
  r'|i do not (?:quite |really |fully |entirely |necessarily )?(?:agree(?: with (?:you|that))?|think so|know about that|see it that way)'
  r'|i (?:would )?(?:respectfully )?disagree(?: with (?:you|that))?'
  r'|i (?:still )?have (?:some |my )?doubts(?: about that)?'
  r'|i see (?:things|it) (?:a little |a bit )?differently'
  r'|i would not (?:be so sure|say that)'
  r'|i am (?:a bit |a little )?(?:skeptical|sceptical)(?: about that)?|i beg to differ)$',
);
final _downtown = RegExp(
  r'^(?:(?:personally|in my opinion|if you ask me|for me) )?(?:i (?:think|feel|believe) (?:that )?)?'
  r'(?:(?:living )?(?:in )?(?:downtown|the city cent(?:er|re)|the city) is (?:a lot |much |way |a bit )?'
  r'(?:more fun|more exciting|livelier|better)(?: than (?:living in )?the suburbs)?'
  r'|i prefer (?:living )?(?:in )?(?:downtown|the city cent(?:er|re)|the city)'
  r'|i find (?:downtown|the city cent(?:er|re)) '
  r'(?:more fun|more exciting))$',
);
const _walk = r'(?:you|we|i) can (?:walk (?:almost )?everywhere|get (?:around|everywhere) on foot)';
const _car = r'(?:(?:you|we|i) do not need a car|there is no need for a car|a car is not (?:necessary|needed))';
final _reason = RegExp(
  '^(?:because |since )?(?:$_walk (?:so |and |and so )?$_car|$_car (?:as |because |since |and )?$_walk|$_walk without (?:needing )?a car)\$',
);
final _point = RegExp(
  r'^(?:(?:okay|ok|yes|yeah|actually|true|fair enough|well) )?(?:you (?:have (?:got )?a (?:good |fair |valid )?point(?: there)?'
  r'|are right(?: about that| there)?)'
  r'|that is (?:true|fair|a (?:good |fair |valid )?point)'
  r'|i (?:see your point|agree with you on that)|fair (?:point|enough))$',
);
final _commute = RegExp(
  r'^(?:(?:but|and|so) )?(?:(?:what do you think (?:of|about)|how do you feel about|what about|how about) '
  r'(?:the |your |that )?(?:commute|commuting|trip to work|journey to work)|how is (?:the|your) commute)$',
);

String _form(String track, String value) {
  if (track == 'english') {
    value = value
        .replaceAll(RegExp(r"\bi'm\b"), 'i am')
        .replaceAll(RegExp(r"\bdon't\b"), 'do not')
        .replaceAll(RegExp(r"\bdidn't\b"), 'did not')
        .replaceAll(RegExp(r"\bwouldn't\b"), 'would not')
        .replaceAll(RegExp(r"\byou're\b"), 'you are')
        .replaceAll(RegExp(r"\byou've\b"), 'you have')
        .replaceAllMapped(RegExp(r"\b(that|there|it|downtown)'s\b"), (m) => '${m[1]} is')
        .replaceAll(RegExp(r'^(?:h+m+|well|honestly|actually|uh|um) +'), '');
  }
  final polite = switch (track) {
    'russian' => 'пожалуйста|pozhaluysta',
    'spanish-latin-american' || 'spanish-spain' => 'por favor|porfa',
    'english' => 'please',
    'french' || 'lingala' => "s'il vous plaît|s'il vous plait",
    'swahili' => 'tafadhali',
    'arabic-moroccan' => 'عافاك|3afak',
    'chinese-simplified' || 'chinese-mandarin' => '请问|请',
    _ => null,
  };
  if (polite == null) return value;
  if (polite.startsWith('请')) return value.replaceFirst(RegExp('^(?:$polite)'), '').trim();
  return value.replaceFirst(RegExp('^(?:$polite) '), '').replaceFirst(RegExp(' (?:$polite)\$'), '');
}

// Extra ways of expressing the same details. Keep these scoped to a course,
// scene and response, never to an intent shared by the entire curriculum.
const _variants = <(String, String, String), List<String>>{
  ('english', 'friendly_debate', 'disagree'): [
    "I'm of two minds about that.",
    "I see where you're coming from, but I'm not convinced.",
    "I'm afraid I disagree.",
    "I wouldn't go that far.",
    "I'm not sold on that.",
    "I think it depends.",
    "I'm not sure that's true.",
    "I'm not sure about the suburbs.",
    "I think I disagree.",
  ],
  ('english', 'friendly_debate', 'opinion'): ["I like downtown better.", "I think it's more fun downtown.", "Downtown seems more fun to me."],
  ('english', 'friendly_debate', 'because'): [
    "Everything is within walking distance. You don't need a car.",
    "Because you can get around on foot without a car.",
  ],
  ('english', 'friendly_debate', 'what_do_you_think'): ["What's your take on the commute?", "What do you make of the commute?"],
  ('english', 'tell_a_story', 'yesterday'): ['I got lost last night.', 'Last night I got lost.', 'I lost my way last night.'],
  ('english', 'tell_a_story', 'story'): [
    'I got on the wrong bus and ended up on the other side of town.',
    'I ended up across town because I took the wrong bus.',
  ],
  ('english', 'tell_a_story', 'i_mean'): ['It was midnight. Sorry, I meant eleven.', 'It was around midnight. Actually it was eleven.'],
  ('english', 'tell_a_story', 'kind_lady'): ['Fortunately a kind woman helped me.', 'Luckily a kind lady helped me out.', 'A nice woman helped me, luckily.'],
  ('english', 'tell_a_story', 'how_to_say'): ['She knew a raccourci. How do you say raccourci in English?'],
  ('english', 'tell_a_story', 'next_time'): ["I'll take a taxi next time.", "Next time I'll take a taxi.", "Next time I'll take a cab."],
  ('english', 'lost_luggage', 'excuse_me'): [
    'Is this the lost luggage counter?',
    'Excuse me, is this where I report lost luggage?',
    'Is this the lost baggage desk?',
  ],
  ('english', 'lost_luggage', 'lost'): [
    "My bag didn't arrive.",
    "My luggage didn't arrive.",
    "My suitcase is missing.",
    "My luggage is missing.",
    "I can't find my bag.",
    "My suitcase hasn't arrived.",
    "My bag is missing.",
  ],
  ('english', 'lost_luggage', 'flight'): ['I flew in from Paris an hour ago.', 'My flight from Paris landed an hour ago.'],
  ('english', 'lost_luggage', 'when_back'): ['When can I get my bag back?', 'When will it be returned?', 'When will I get my suitcase back?'],
  ('english', 'lost_luggage', 'deliver_to'): ['Please deliver it to my apartment at 214 Oak Street.', 'To 214 Oak Street, please.'],
  ('english', 'lost_luggage', 'thanks'): ['Thanks for your help. Have a great evening!', 'Thank you for helping me. Have a good evening.'],
  ('russian', 'friendly_debate', 'opinion'): [
    'По-моему, в городе интереснее.',
    'Я думаю, в городе жить интереснее.',
    'Мне кажется, в городе жить интереснее.',
    'Думаю, жить в городе интереснее.',
    'Po-moyemu, v gorode interesneye.',
    'Ya dumayu, v gorode zhit interesneye.',
  ],
  ('russian', 'friendly_debate', 'disagree'): [
    'Возможно, ты прав, но там скучно.',
    'Может быть, ты прав, но там скучно.',
    'Mozhet byt, ty prav, no tam skuchno.',
  ],
  ('russian', 'friendly_debate', 'because'): ['Здесь всё рядом: и театры, и кафе.', 'Потому что тут всё рядом, и театры, и кафе.'],
  ('russian', 'friendly_debate', 'agree'): [
    'Ты прав, жильё очень дорогое.',
    'Да, жильё очень дорогое.',
    'Согласен, жильё очень дорогое.',
    'Согласна, жильё очень дорогое.',
  ],
  ('russian', 'lost_luggage', 'excuse_me'): [
    'Извините, вы можете мне помочь?',
    'Не могли бы вы мне помочь?',
    'Вы не могли бы мне помочь?',
    'Izvinite, vy mozhete mne pomoch?',
  ],
  ('russian', 'lost_luggage', 'lost'): [
    'Мой чемодан не прибыл.',
    'Мой чемодан не приехал.',
    'Чемодан не прилетел.',
    'Мой багаж не прилетел.',
    'Moy chemodan ne pribyl.',
  ],
  ('russian', 'cafe_order_drink', 'order'): [
    'Можно капучино?',
    'Мне капучино, пожалуйста.',
    'Я хочу капучино.',
    'Mozhno kapuchino?',
    'Mne kapuchino, pozhaluysta.',
  ],
  ('russian', 'market_ask_price', 'how_much'): ['Почём эти яблоки?', 'Сколько стоят яблоки?', 'Skolko stoyat yabloki?'],
  ('lingala', 'friendly_debate', 'what_do_you_think'): ['Okanisi nini mpo na bomoi ya Kin?', 'Okanisi nini na ntina ya bomoi ya Kinshasa?'],
  ('lingala', 'friendly_debate', 'opinion'): ['Nakanisi ete Kin eleki malamu.', 'Namoni Kinshasa eleki malamu.'],
  ('lingala', 'friendly_debate', 'disagree'): ['Ngai nakanisi bongo te.', 'Pardon, nakanisi bongo te.'],
  ('lingala', 'friendly_debate', 'agree'): ['Ozali na raison.', 'Ezali solo, ozali na raison.'],
  ('lingala', 'lost_luggage', 'lost'): ['Valise na ngai ekomi te.', 'Valise na ngai naino eyei te.'],
  ('swahili', 'friendly_debate', 'disagree'): [
    'Sikubaliani nawe.',
    'Samahani, sikubaliani na wewe.',
    'Samahani lakini sikubaliani na wewe.',
    'Kwa heshima, sikubaliani nawe.',
  ],
  ('swahili', 'friendly_debate', 'opinion'): ['Kwangu chai ya tangawizi ni tamu zaidi.', 'Nafikiri chai ya tangawizi ni tamu zaidi.'],
  ('swahili', 'friendly_debate', 'agree'): ['Ni kweli, uko sahihi.', 'Una haki.', 'Uko sahihi.'],
  ('swahili', 'lost_luggage', 'lost'): ['Begi langu bado halijafika.', 'Begi langu halijafika.'],
  ('arabic-moroccan', 'friendly_debate', 'what_do_you_think'): ['بصح كتشوف البادية حسن؟', 'واش بصح كيبان ليك البادية حسن؟', 'Bssa7 katchouf lbadia 7sen?'],
  ('arabic-moroccan', 'friendly_debate', 'disagree'): ['سمح ليا ما متافقش معاك', 'ما متافقش معاك', 'Sme7 liya ma mtafe9ch m3ak.'],
  ('arabic-moroccan', 'friendly_debate', 'opinion'): ['كنشوف المدينة حسن بزاف', 'بالنسبة ليا المدينة حسن بزاف', 'Kanchouf lmdina 7sen bzzaf.'],
  ('arabic-moroccan', 'friendly_debate', 'agree'): ['عندك الصح', 'بصح عندك الحق', '3ndek l7e9.'],
  ('arabic-moroccan', 'lost_luggage', 'lost'): ['الفاليزا ديالي ما وصلاتش', 'Lvaliza dyali ma wslatch.'],
  ('chinese-simplified', 'friendly_debate', 'opinion'): ['我认为咖啡比茶好喝。', '我觉得咖啡更好喝。', '比起茶，我更喜欢咖啡。', 'Wǒ rènwéi kāfēi bǐ chá hǎohē.'],
  ('chinese-simplified', 'friendly_debate', 'disagree'): ['我不这么觉得，少喝一点咖啡没问题。', '我不太赞同，少喝点咖啡没问题。'],
  ('chinese-simplified', 'friendly_debate', 'what_do_you_think'): ['你真觉得茶更健康吗？', '你真的认为茶更健康吗？'],
  ('chinese-simplified', 'lost_luggage', 'lost'): ['我的行李没到。', '我的行李箱还没到。', 'Wǒ de xínglixiāng hái méi dào.'],
  ('spanish-spain', 'friendly_debate', 'what_do_you_think'): ['¿De verdad crees que allí se vive mejor?', '¿En serio piensas que se vive mejor allí?'],
  ('spanish-latin-american', 'friendly_debate', 'what_do_you_think'): ['¿De verdad crees que se vive mejor allá?', '¿En serio crees que allá se vive mejor?'],
  ('spanish-spain', 'friendly_debate', 'disagree'): ['No estoy de acuerdo.', 'Yo no lo veo así.', 'No opino lo mismo.'],
  ('spanish-latin-american', 'friendly_debate', 'disagree'): ['No estoy de acuerdo.', 'Yo no lo veo así.', 'No sé, no pienso lo mismo.'],
  ('spanish-spain', 'friendly_debate', 'agree'): ['Tienes razón en eso.', 'En eso estoy de acuerdo contigo.'],
  ('spanish-latin-american', 'friendly_debate', 'agree'): ['En eso sí tienes razón.', 'Estoy de acuerdo contigo en eso.'],
  ('spanish-spain', 'lost_luggage', 'lost'): ['Mi maleta no llegó.', 'Mi maleta aún no ha llegado.'],
  ('spanish-latin-american', 'lost_luggage', 'lost'): ['Mi morral no llegó.', 'No salió mi morral.'],
};
