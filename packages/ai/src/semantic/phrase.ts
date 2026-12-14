/** Whole-line keys used both by the course compiler and during speech checks.
 * Keep word boundaries, accents and decimal separators. Never fold numbers,
 * names or negation into placeholders. */
export function spokenKey(value: string): string {
  return value
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[’ʼ‘]/gu, "'")
    .replace(/[.!?,:](?!\p{N})|[。，！？¿¡…؛؟،。、“”«»"]/gu, ' ')
    .replace(/\s+/gu, ' ')
    .trim();
}

/** Contrast pairs are whole tokens, never substring rules. Only the same
 * surrounding sentence with exactly one opposing word is a known mistake. */
const opposites: Record<string, readonly string[]> = {
  en: [
    'with without',
    'left right',
    'before after',
    'hot cold',
    'coffee tea',
    'yes no',
    'can cannot',
    'today tomorrow',
    'more less',
    'buy sell',
  ],
  fr: [
    'avec sans',
    'gauche droite',
    'avant après',
    'café thé',
    'oui non',
    'chaud froid',
    'plus moins',
  ],
  es: [
    'con sin',
    'izquierda derecha',
    'antes después',
    'café té',
    'sí no',
    'caliente frío',
    'hoy mañana',
  ],
  pt: ['com sem', 'esquerda direita', 'antes depois', 'café chá', 'sim não'],
  ro: [
    'cu fără',
    'stânga dreapta',
    'înainte după',
    'cafea ceai',
    'da nu',
    'azi mâine',
    'cald rece',
  ],
  ru: [
    'с без',
    'налево направо',
    'слева справа',
    'после до',
    'кофе чай',
    'да нет',
    'сегодня завтра',
    'больше меньше',
  ],
  de: ['mit ohne', 'links rechts', 'vor nach', 'kaffee tee', 'ja nein'],
  it: ['con senza', 'sinistra destra', 'prima dopo', 'caffè tè', 'sì no'],
  ar: ['مع بدون', 'يمين يسار', 'قهوه شاي', 'نعم لا'],
  uk: ['з без', 'ліворуч праворуч', 'так ні', 'сьогодні завтра'],
};
const quantities: Record<string, string> = {
  en: 'one two three four five six seven eight nine ten eleven twelve twenty thirty fifty',
  es: 'uno dos tres cuatro cinco seis siete ocho nueve diez once doce veinte treinta cincuenta',
  fr: 'un deux trois quatre cinq six sept huit neuf dix onze douze vingt trente cinquante',
  ro: 'un doi trei patru cinci șase șapte opt nouă zece unsprezece doisprezece douăzeci treizeci cincizeci',
  ru: 'один два три четыре пять шесть семь восемь девять десять одиннадцать двенадцать двадцать тридцать пятьдесят',
  de: 'eins zwei drei vier fünf sechs sieben acht neun zehn elf zwölf zwanzig dreißig fünfzig',
  pt: 'um dois três quatro cinco seis sete oito nove dez onze doze vinte trinta cinquenta',
  it: 'uno due tre quattro cinque sei sette otto nove dieci undici dodici venti trenta cinquanta',
};
const amountMap = Object.fromEntries(
  Object.entries(quantities).map(([lang, words]) => [
    lang,
    new Map(
      words
        .split(' ')
        .map((word, i) => [word, String([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 20, 30, 50][i])]),
    ),
  ]),
);
for (const [lang, one, two] of [
  ['ro', 'o', 'două'],
  ['ru', 'одна', 'две'],
  ['fr', 'une', 'deux'],
  ['es', 'una', 'dos'],
  ['pt', 'uma', 'duas'],
  ['it', 'una', 'due'],
] as const) {
  amountMap[lang]?.set(one, '1').set(two, '2');
}

// Do not treat the shorter sentence as an automatic match when it dropped
// a condition, a direction, or a quantity. The model can still accept a synonym.
export function changedConstraint(a: string[], b: string[], lang: string) {
  const measures = amountMap[lang];
  const important = (word: string) =>
    (measures?.has(word) && measures.get(word) !== '1') ||
    opposites[lang]?.some((pair) => pair.split(' ').includes(word));
  const absent = (word: string, other: string[]) =>
    important(word) &&
    !other.includes(word) &&
    !other.some(
      (t) =>
        word.length >= 4 &&
        t.normalize('NFD').replace(/\p{M}/gu, '') === word.normalize('NFD').replace(/\p{M}/gu, ''),
    );
  return a.some((word) => absent(word, b)) || b.some((word) => absent(word, a));
}

export function knownContrast(a: string[], b: string[], lang: string) {
  if (!a.length || a.length !== b.length) return false;
  const diff = a.findIndex((word, i) => word !== b[i]);
  if (diff < 0 || a.some((word, i) => i !== diff && word !== b[i])) return false;
  const x = a[diff]!,
    y = b[diff]!;
  if (opposites[lang]?.some((pair) => pair === x + ' ' + y || pair === y + ' ' + x)) return true;
  const amount = (word: string) =>
    /^[0-9]+$/.test(word) ? word.replace(/^0+(?=\d)/, '') : amountMap[lang]?.get(word);
  const u = amount(x),
    v = amount(y);
  return u !== undefined && v !== undefined && u !== v;
}
