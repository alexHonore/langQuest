import { curriculumUuid } from '@langquest/db/seed/curriculum-uuid';
import { spokenKey } from '@langquest/ai/semantic/phrase';

/** Editorial equivalences, scoped to a variety. Only write a pair if that exact
 * lesson line exists. No fuzzy inference from a shared intent, gloss or topic. */
const lines: Record<string, readonly string[][]> = {
  ro: [
    ['Ce mai faceți?', 'Cum vă merge?'],
    ['Ce mai faci?', 'Cum îți merge?'],
    ['Cum vă cheamă?', 'Cum vă numiți?'],
    ['Cum te cheamă?', 'Cum te numești?'],
    [
      'Aș vrea o cafea, vă rog.',
      'O cafea, vă rog.',
      'Doresc o cafea, vă rog.',
      'Aș dori o cafea',
      'Îmi dați o cafea, vă rog?',
    ],
    ['Nota, vă rog.', 'Nota de plată, vă rog', 'Îmi aduceți nota, vă rog?', 'Nota de plată'],
    ['Mulțumesc mult!', 'Vă mulțumesc foarte mult', 'Mersi mult', 'Mulțumesc foarte mult'],
    ['Cât vă datorez?', 'Cât am de plătit?'],
    ['E cam scump!', 'Este cam scump!'],
    ['Puțin mai ieftin, vă rog?', 'Se poate puțin mai ieftin?'],
    ['La revedere, o zi bună!', 'O zi bună, la revedere'],
  ],
  ru: [
    ['Как у вас дела?', 'Как ваши дела?', 'Как у вас идут дела?'],
    [
      'Всё хорошо, спасибо.',
      'Спасибо, всё хорошо',
      'Всё в порядке, спасибо',
      'Спасибо, всё в порядке',
    ],
    ['Как вас зовут?', 'Как ваше имя?', 'Скажите, как вас зовут?'],
    ['Очень приятно.', 'Приятно познакомиться', 'Очень приятно познакомиться'],
    ['До свидания.', 'До встречи', 'До скорой встречи'],
    ['Хорошего дня!', 'Желаю хорошего дня', 'Хорошего вам дня'],
    [
      'Я хотел бы капучино, пожалуйста.',
      'Капучино, пожалуйста',
      'Можно мне капучино?',
      'Мне капучино, пожалуйста',
    ],
    [
      'Счёт, пожалуйста.',
      'Можно счёт?',
      'Принесите счёт, пожалуйста',
      'Можно мне счёт, пожалуйста?',
    ],
    ['Большое спасибо!', 'Спасибо большое', 'Огромное спасибо', 'Спасибо вам большое'],
    ['Можно чёрный чай, пожалуйста?', 'Мне чёрный чай, пожалуйста', 'Чёрный чай, пожалуйста'],
    ['Сколько стоят эти яблоки?', 'Почём эти яблоки?'],
    ['Можно подешевле, пожалуйста?', 'А можно дешевле?', 'Можно немного дешевле?'],
    ['Где здесь вокзал?', 'Подскажите, где вокзал?', 'Где находится вокзал?'],
    ['Как пройти к вокзалу?', 'Как дойти до вокзала?', 'Как пройти до вокзала?'],
  ],
  en: [
    ['Hello!', 'Hi!', 'Hey there!'],
    ['How are you?', 'How are you doing?', "How's it going?"],
    ["What's your name?", 'What is your name?', 'May I ask your name?'],
    ['Nice to meet you.', 'Pleased to meet you.', "It's nice to meet you."],
    [
      'Could I have a coffee, please?',
      'May I have a coffee?',
      "I'd like a coffee, please",
      'A coffee, please',
      'Can I get a coffee?',
      'Can I have a coffee, please?',
    ],
    [
      'Could I get the bill, please?',
      'The bill please',
      'Could I have the check?',
      'May I have the bill?',
      'Check please',
    ],
    ['Thank you very much.', 'Thanks so much', 'Thanks a lot', 'Thank you so much'],
    [
      'Where is the train station?',
      "Where's the railway station?",
      "Where's the train station?",
      'Where is the railway station?',
    ],
    ['How much is this one?', 'How much does this one cost?'],
  ],
  'es-419': [
    ['¿Cómo está usted?', '¿Cómo se encuentra usted?', '¿Cómo está?'],
    ['Muy bien, gracias.', 'Gracias, muy bien'],
    ['Mucho gusto.', 'Un gusto conocerle.', 'Es un placer conocerle.'],
    ['La cuenta, por favor.', '¿Me trae la cuenta?', '¿Me da la cuenta, por favor?'],
    ['Muchas gracias.', 'Muchísimas gracias', 'Mil gracias'],
  ],
  'es-ES': [
    ['¿Qué tal?', '¿Cómo estás?'],
    ['La cuenta, por favor.', '¿Me trae la cuenta, por favor?'],
    ['Muchas gracias.', 'Muchísimas gracias', 'Mil gracias'],
  ],
  fr: [
    ['Bonjour !', 'Bien le bonjour !'],
    ['Comment allez-vous ?', 'Comment vous allez ?'],
    ['Je vais bien, merci.', 'Merci, je vais bien', 'Ça va bien, merci'],
    ['Merci beaucoup !', 'Un grand merci', 'Merci infiniment'],
  ],
  de: [
    ['Wie geht es Ihnen?', 'Wie geht’s Ihnen?'],
    ['Vielen Dank!', 'Danke schön!', 'Herzlichen Dank!'],
  ],
  it: [
    ['Grazie mille!', 'Mille grazie', 'Grazie tante'],
    ['Come sta?', 'Come va?'],
  ],
  'pt-BR': [['Tudo bem com você?', 'Como você está?']],
  'pt-PT': [['Está tudo bem consigo?', 'Como está?']],
  ht: [
    ['Kijan ou ye?', 'Kòman ou ye?'],
    ['Mèsi anpil!', 'Mèsi anpil anpil!'],
  ],
  'ar-levant': [
    ['كيفك اليوم؟', 'كيف حالك اليوم؟'],
    ['قديش هاد؟', 'بقديش هاد؟'],
  ],
  ary: [
    ['بشحال هادا؟', 'شحال هادا؟', 'بشحال هاد الشي؟'],
    ['لاباس؟', 'لا باس؟'],
  ],
  arz: [
    ['إزيك؟', 'عامل إيه؟'],
    ['التفاح بكام؟', 'بكام التفاح؟'],
  ],
  arb: [
    ['كيف حالك؟', 'كيف حالك اليوم؟'],
    ['شكراً جزيلاً.', 'شكرا لك كثيرا'],
  ],
  cmn: [
    ['你好吗？', '你还好吗？'],
    ['这个怎么卖？', '这个多少钱？'],
  ],
  yue: [['多謝你呀！', '多謝你啊！']],
  ja: [
    ['これはいくらですか', 'これ、いくらですか'],
    ['おはようございます', 'お早うございます'],
  ],
  ko: [['감사합니다!', '고맙습니다!']],
  el: [['Ευχαριστώ πολύ!', 'Ευχαριστώ πάρα πολύ!']],
  da: [['Mange tak!', 'Tusind tak!']],
  sv: [['Tack så mycket!', 'Tusen tack!']],
  uk: [['Добрий день!', 'Доброго дня!']],
  he: [
    ['תודה רבה!', 'המון תודה!'],
    ['נעים להכיר.', 'נעים מאוד'],
    ['מה שלומך?', 'מה נשמע?'],
  ],
  hi: [['बहुत धन्यवाद!', 'बहुत बहुत धन्यवाद!']],
  rw: [['Murakoze cyane!', 'Murakoze cyane rwose!']],
  sw: [
    ['Jina lako nani?', 'Unaitwa nani?', 'Jina lako ni nani?'],
    ['Naomba chai, tafadhali.', 'Ningependa chai, tafadhali.'],
  ],
  ln: [
    ['Nkombo na yo nani?', 'Kombo na yo nani?'],
    ['Nazali malamu, melesi.', 'Nazali malamu, matondi.'],
  ],
  vi: [
    ['Chị tên là gì ạ?', 'Chị tên gì ạ?'],
    ['Tôi khỏe, cảm ơn chị.', 'Tôi khoẻ, cám ơn chị.'],
  ],
};

/** Unambiguous transcription conventions. Each rule is applied to the entire
 * approved line at build time. Runtime grading compares whole lines only. */
const replacements: Record<string, readonly [RegExp, string][]> = {
  ru: [
    [/ё/gu, 'е'],
    [/^я хотел бы /u, 'я хотела бы '],
    [/^я хотела бы /u, 'я хотел бы '],
  ],
  ro: [
    [/ș/gu, 'ş'],
    [/ț/gu, 'ţ'],
    [/^aș vrea /u, 'aș dori '],
    [/^aș dori /u, 'aș vrea '],
    [/^e /u, 'este '],
    [/^este /u, 'e '],
    [/^îmi puteți /u, 'puteți să îmi '],
    [/^puteți să îmi /u, 'îmi puteți '],
  ],
  en: [
    [/\bi'm\b/g, 'i am'],
    [/\bi'd like\b/g, 'i would like'],
    [/\bwhere's\b/g, 'where is'],
    [/\bwhat's\b/g, 'what is'],
    [/\bcan't\b/g, 'cannot'],
    [/^why don't we /, 'why do we not '],
    [/(?<!why )\bdon't\b/g, 'do not'],
    [/^could i have /, 'could i get '],
    [/^could i get /, 'could i have '],
  ],
  vi: [
    [/cảm ơn/gu, 'cám ơn'],
    [/khỏe/gu, 'khoẻ'],
  ],
  fr: [
    [/^je voudrais /u, "j'aimerais "],
    [/^j'aimerais /u, 'je voudrais '],
    [/s'il vous plaît$/u, 'svp'],
  ],
  de: [
    [/\bgerne\b/g, 'gern'],
    [/\bgern\b/g, 'gerne'],
    [/\bgeht es\b/g, "geht's"],
  ],
};
const numbers: Record<string, string> = {
  ru: 'два три четыре пять шесть семь восемь девять десять',
  ro: 'doi trei patru cinci șase șapte opt nouă zece',
  en: 'two three four five six seven eight nine ten',
  es: 'dos tres cuatro cinco seis siete ocho nueve diez',
  fr: 'deux trois quatre cinq six sept huit neuf dix',
  de: 'zwei drei vier fünf sechs sieben acht neun zehn',
  it: 'due tre quattro cinque sei sette otto nove dieci',
  pt: 'dois três quatro cinco seis sete oito nove dez',
  da: 'to tre fire fem seks syv otte ni ti',
  sv: 'två tre fyra fem sex sju åtta nio tio',
  uk: 'два три чотири п’ять шість сім вісім дев’ять десять',
};

export function alternatives(variety: string, text: string): string[] {
  // Fill-in prompts cannot define a complete alternate answer.
  if (/…|\.\.\./u.test(text)) return [];
  const key = spokenKey(text);
  const forms = new Set<string>();
  for (const group of lines[variety] ?? []) {
    const aliases = group.map(spokenKey);
    if (aliases.includes(key)) for (const alias of aliases) forms.add(alias);
  }
  forms.add(key);
  const lang = variety.split('-')[0]!;
  const numeric = new Map(
    (numbers[lang]?.split(' ') ?? []).map((n, i) => [spokenKey(n), String(i + 2)]),
  );
  if (lang === 'ru') numeric.set('две', '2');
  if (lang === 'ro') numeric.set('două', '2');
  if (lang === 'pt') numeric.set('duas', '2');
  for (const form of [...forms]) {
    const words = form.split(' ');
    if (lang === 'en' && /\bat six (fifteen|thirty)$/.test(form)) {
      forms.add(
        form.replace(/six (fifteen|thirty)$/, (_, minute) =>
          minute === 'fifteen' ? '6:15' : '6:30',
        ),
      );
    } else if (words.filter((w) => numeric.has(w)).length === 1) {
      forms.add(words.map((w) => numeric.get(w) ?? w).join(' '));
    }
    for (const [pattern, value] of replacements[lang] ?? [])
      forms.add(form.replace(pattern, value));
  }
  if (lang === 'ru') for (const form of [...forms]) forms.add(form.replaceAll('ё', 'е'));
  if (lang === 'ro')
    for (const form of [...forms]) forms.add(form.replaceAll('ș', 'ş').replaceAll('ț', 'ţ'));
  forms.delete(key);
  return [...forms].filter(Boolean).sort();
}

interface Line {
  speaker: string;
  text: string;
  meanings: Record<string, { meaning: string; note: string | null }>;
  forms: { scheme: string | null; text: string }[];
}
export interface AnswerChapter {
  key: string;
  targetVarietyId: string;
  missions: { key: string; expressions: Line[] }[];
}

export function compileCourseAnswers(chapters: AnswerChapter[]) {
  const accept: Record<string, string[]> = {};
  const help: Record<string, [string, string, string?, string?, string?]> = {};
  const ambiguous = new Set<string>();
  for (const ch of chapters)
    for (const m of ch.missions) {
      const id = curriculumUuid('mission', ch.key + ':' + m.key);
      for (const [i, line] of m.expressions.entries()) {
        if (line.speaker === 'learner') {
          const forms = alternatives(ch.targetVarietyId, line.text);
          if (forms.length) accept[ch.targetVarietyId + '|' + spokenKey(line.text)] = forms;
          continue;
        }
        if (line.speaker !== 'character' || !line.text || /…|\.\.\./u.test(line.text)) continue;
        // The hint for a scripted exchange is scoped to this mission and exact
        // previous line. Never guess from a possibly ambiguous shared gloss.
        const next = m.expressions[i + 1];
        for (const [source, tr] of Object.entries(line.meanings)) {
          if (!tr.meaning || tr.meaning.length > 300) continue;
          const key = [id, ch.targetVarietyId, source, line.text].join('|');
          if (ambiguous.has(key)) continue;
          if (help[key]) {
            ambiguous.add(key);
            delete help[key];
            continue;
          }
          const entry: [string, string, string?, string?, string?] = [
            tr.meaning,
            tr.note && tr.note.length <= 290 ? tr.note : '',
          ];
          const reply = next?.meanings[source]?.meaning;
          if (
            next?.speaker === 'learner' &&
            reply &&
            next.text &&
            !/…|\.\.\./u.test(next.text) &&
            next.text.length <= 300 &&
            reply.length <= 300
          ) {
            entry.push(next.text, reply);
            const reading = next.forms.find((f) => !!f.scheme)?.text;
            if (reading && reading.length <= 300) entry.push(reading);
          }
          help[key] = entry;
        }
      }
    }
  return { accept, help };
}

// Stable for both the alphabetically read bundle and catalog-order exports.
// One entry per line keeps review diffs local when a lesson changes.
export function answerDocument(bank: ReturnType<typeof compileCourseAnswers>): string {
  const lines = (data: Record<string, unknown>) =>
    Object.keys(data)
      .sort()
      .map((key) => '  ' + JSON.stringify(key) + ':' + JSON.stringify(data[key]))
      .join(',\n');
  return (
    '{\n "accept": {\n' +
    lines(bank.accept) +
    '\n },\n "help": {\n' +
    lines(bank.help) +
    '\n }\n}\n'
  );
}
