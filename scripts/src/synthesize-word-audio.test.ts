import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import { repoRoot } from './lib/io';
import { BUNDLE_VOICES } from './lib/bundle-voices';
import { listenPrompt } from './synthesize-bundle-audio';
import { SCENE_WORDS, WORD_BANK, accentNotes, bankWords, maxWordSeconds, takePrompt, wordClipsDart, wordLines, wordPrompt } from './synthesize-word-audio';

const read = (path: string): string => readFileSync(resolve(repoRoot(), path), 'utf8');

describe('synthesize-word-audio', () => {
  const words = bankWords(read(WORD_BANK), read(SCENE_WORDS));

  it('reads every deck, reply chunk and feminine form of the word bank', () => {
    const russian = words.get('russian')!;
    expect(russian).toContain('Меня');
    expect(russian).toContain('Меня зовут');
    expect(russian).toContain('Сколько стоят'); // a reply chunk
    expect(russian).toContain('Соседка'); // a feminine form
    expect(russian).toContain('Добрый день');
    expect(words.get('spanish-spain')).toContain('Vecina'); // `('spanish-latin-american' || 'spanish-spain', …)`
    expect(words.get('chinese-simplified')).toContain('拿铁');
    expect(words.get('lingala')).toContain('S’il vous plaît');
    for (const track of words.keys()) expect(BUNDLE_VOICES[track], track).toBeDefined();
    expect([...words.values()].reduce((n, w) => n + w.size, 0)).toBeGreaterThan(1400);
  });

  it('asks for the word alone, with the variety as director notes the voice does not read', () => {
    const [line] = wordLines(new Map([['chinese-simplified', new Set(['拿铁'])]]), 'google/gemini-3.8-flash-tts');
    expect(line!.voice.id).toBe('chinese-mandarin-puck'); // the learner voice, shared with Mandarin
    expect(line!.prompt).toBe(wordPrompt(line!.voice, '拿铁'));
    expect(line!.prompt).toBe(`${accentNotes('chinese-simplified')}\n拿铁`);
    expect(line!.prompt).toMatch(/^### DIRECTOR'S NOTES\nAccent: standard Mandarin Chinese.*\n### TRANSCRIPT\n拿铁$/);
  });

  it('asks a retake otherwise, and tells the listener the variety', () => {
    const [line] = wordLines(new Map([['german', new Set(['Name'])]]), 'google/gemini-3.8-flash-tts');
    expect(line!.variety).toMatch(/German/);
    expect(takePrompt(line!, 1)).toBe(line!.prompt);
    expect(takePrompt(line!, 2)).toBe(`[${line!.variety}] Name`);
    expect(takePrompt(line!, 3)).toBe('Name');
    expect(takePrompt(line!, 4)).toBe(line!.prompt);
    expect(listenPrompt('Name', line!.variety)).toContain(`meant to be in ${line!.variety}`);
    expect(listenPrompt('Name')).not.toContain('meant to be in');
  });

  it('turns down a take long enough to hold more than the word', () => {
    expect(maxWordSeconds('Меня')).toBeLessThan(3);
    expect(maxWordSeconds('В одну сторону')).toBeLessThan(4);
    expect(maxWordSeconds('美式咖啡')).toBeGreaterThan(3);
  });

  it('writes a Dart map with escaped literals', () => {
    const dart = wordClipsDart(new Map([['lingala', new Map([['Na ngai', 'assets/sounds/words/a.mp3'], ["l'eau $x", 'assets/sounds/words/b.mp3']])]]));
    expect(dart).toContain("  'lingala': {\n    'l\\'eau \\$x': 'assets/sounds/words/b.mp3',\n    'Na ngai': 'assets/sounds/words/a.mp3',\n  },");
  });
});
