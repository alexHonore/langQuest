import assert from 'node:assert/strict';
import test from 'node:test';
import { sign, toLatin, writeSigns } from './shapes.js';

// The same spellings as lib/features/games/moscow/script.dart (script_test).
test('signs are spelt in Latin letters the way the course spells Russian', () => {
  const signs = {
    КАФЕ: 'KAFE',
    'МОЙ ДОМ': 'MOY DOM',
    МЕБЕЛЬ: 'MEBEL',
    ШЛЯПЫ: 'SHLYAPY',
    ПЛАНЕТАРИЙ: 'PLANETARIY',
    ПРЕМЬЕРА: 'PREMYERA',
    АТЕЛЬЕ: 'ATELYE',
    ТЕПЛОХОД: 'TEPLOKHOD',
    'ПРИЧАЛ  3': 'PRICHAL  3',
    М: 'M',
    'Доброе утро!': 'Dobroye utro!',
    'Его зовут Рыжик! А я Ольга.': 'Yego zovut Ryzhik! A ya Olga.',
    'Что-нибудь ещё?': 'Chto-nibud yeshchyo?',
    'Chez Camille': 'Chez Camille',
  };
  for (const [russian, latin] of Object.entries(signs)) assert.equal(toLatin(russian), latin);
});

test('a sign keeps its Cyrillic letters unless the learner reads Latin ones', () => {
  writeSigns(false);
  assert.equal(sign('ВОКЗАЛ'), 'ВОКЗАЛ');
  writeSigns(true);
  assert.equal(sign('ВОКЗАЛ'), 'VOKZAL');
  writeSigns(undefined);
  assert.equal(sign('ВОКЗАЛ'), 'ВОКЗАЛ');
});
