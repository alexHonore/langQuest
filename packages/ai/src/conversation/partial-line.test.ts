import { describe, expect, it } from 'vitest';
import { firstStringField } from './partial-line';

const reply = JSON.stringify({ text: 'Привет! Как дела?', transliteration: 'Privet! Kak dela?', sourceGloss: 'Salut ! Ça va ?', expression: 'greeting' });

describe('firstStringField', () => {
  it('gives the line exactly when its closing quote is written, and not before', () => {
    const closing = reply.indexOf('"', reply.indexOf('Привет'));
    for (let end = 0; end <= reply.length; end += 1) {
      const got = firstStringField(reply.slice(0, end), 'text');
      expect(got, `after ${end} characters`).toBe(end > closing ? 'Привет! Как дела?' : null);
    }
  });

  it('reads the escapes a model writes: quotes, line breaks, unicode, a backslash before the closing quote', () => {
    expect(firstStringField('{"text":"Она сказала: \\"да\\"."', 'text')).toBe('Она сказала: "да".');
    expect(firstStringField('{"text":"раз\\nдва"', 'text')).toBe('раз\nдва');
    expect(firstStringField('{"text":"\\u041f\\u0440\\u0438\\u0432\\u0435\\u0442"', 'text')).toBe('Привет');
    expect(firstStringField('{"text":"путь C:\\\\"', 'text')).toBe('путь C:\\');
    // The quote after an odd backslash is part of the text: the string is not finished.
    expect(firstStringField('{"text":"кавычка \\"', 'text')).toBeNull();
  });

  it('accepts spaces and line breaks around the field, and text before the object (a fence)', () => {
    expect(firstStringField('{\n  "text" : "Да."\n', 'text')).toBe('Да.');
    expect(firstStringField('```json\n{"text":"Да.",', 'text')).toBe('Да.');
  });

  it('gives the same value the finished reply parses to', () => {
    for (const line of ['Сколько это стоит?', 'Он сказал «привет» и "пока".', 'Таб\tи\nперенос', 'emoji 🙂 и ё', '\\ и /']) {
      const written = JSON.stringify({ text: line, transliteration: null });
      expect(firstStringField(written, 'text')).toBe((JSON.parse(written) as { text: string }).text);
    }
  });

  it('answers null when the object starts with another field, has no string there, or is not an object', () => {
    expect(firstStringField('{"transliteration":"Privet","text":"Привет"}', 'text')).toBeNull();
    expect(firstStringField('{"text":null,"x":"y"}', 'text')).toBeNull();
    expect(firstStringField('{"text":42}', 'text')).toBeNull();
    expect(firstStringField('{"text"', 'text')).toBeNull();
    expect(firstStringField('{"text":', 'text')).toBeNull();
    expect(firstStringField('', 'text')).toBeNull();
    expect(firstStringField('Привет!', 'text')).toBeNull();
    expect(firstStringField('["text","Привет"]', 'text')).toBeNull();
  });

  it('does not take a string with a raw line break for a finished line (the final parse would refuse it)', () => {
    expect(firstStringField('{"text":"раз\nдва"', 'text')).toBeNull();
  });
});
