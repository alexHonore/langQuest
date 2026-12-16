import type { ConversationSessionScope } from '@langquest/contracts';

type Visit = Extract<ConversationSessionScope, { kind: 'moscow' }>;

// Reuse a published adult Russian voice, but keep this encounter separate
// from the roster character's identity, goals and relationship memory.
const cast = {
  olga: {
    name: 'Ольга',
    role: 'Friendly neighbour walking her corgi Рыжик',
    voice: 'ru-retired-music-teacher-galina',
    cues: {
      start: 'Ой, доброе утро!',
      meet: 'Кажется, мы ещё не знакомы.',
      name: 'Ольга. Я живу в соседнем доме.',
      dog: 'Его зовут Рыжик! А я Ольга.',
      how: 'Хорошо, спасибо. А у вас?',
      farewell: 'Взаимно! Ой, извините, я спешу на работу.',
    },
  },
  dima: {
    name: 'Дима',
    role: 'Waiter at a terrace café serving cappuccino and black tea',
    voice: 'ru-taxi-driver-dmitri',
    cues: {
      start: 'Добрый день! Что будете пить?',
      size: 'Вам маленький или большой?',
      serve: 'Пожалуйста, ваш капучино. Что-нибудь ещё?',
      tea: 'Вот ваш чай. Что-нибудь ещё?',
      bill: 'С вас триста рублей.',
    },
  },
  valentina: {
    name: 'Валентина',
    role: 'Fruit seller offering apples for 120 rubles per kilogram and pears. You can bargain down to 100.',
    voice: 'ru-retired-music-teacher-galina',
    cues: {
      start: 'Добрый вечер! Яблочки свежие, сладкие!',
      price: 'Сто двадцать рублей за килограмм.',
      haggle: 'Дорого? Это же наши, домашние!',
      lower: 'Ну ладно, для вас сто рублей.',
      pears: 'Может, ещё груши возьмёте?',
    },
  },
  dmitri: {
    name: 'Дмитрий',
    role: 'Local on his way to the metro. The train station is a ten-minute walk.',
    voice: 'ru-taxi-driver-dmitri',
    cues: {
      start: 'Добрый день! Вам помочь?',
      route: 'Идите прямо, потом до светофора.',
      again: 'Прямо до светофора, там налево, потом направо.',
      slow: 'Конечно. Сначала прямо, потом налево, потом направо.',
      near: 'Нет, недалеко. Десять минут пешком.',
    },
  },
};

/** Only trusted, server-authored lines can enter conversation history. */
export function moscowVisit(scope: Visit) {
  const actor = cast[scope.person];
  const cue = Object.entries(actor.cues).find(([id]) => id === scope.cue)?.[1];
  if (!cue) return null;
  return {
    ...actor,
    cue,
    facts: [
      'You are in Chistye Prudy, Moscow, on an autumn day.',
      actor.role,
      'Converse freely in natural Russian. Accept understandable answers even with small mistakes. If the meaning is unclear, ask for clarification in Russian.',
      ...(scope.person === 'dima' && scope.cue === 'size'
        ? [scope.tea ? 'The customer ordered tea.' : 'The customer ordered cappuccino.']
        : []),
    ],
  };
}
