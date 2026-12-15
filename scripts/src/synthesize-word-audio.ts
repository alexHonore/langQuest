#!/usr/bin/env tsx
/**
 * synthesize-word-audio — a natural AI recording of every illustrated word of the Flutter app's adventure lessons.
 *
 * The beginner word cards (`lib/features/adventure/word_bank.dart`: `sceneVocabulary`, `replyVocabulary`, and the
 * feminine forms of `scene_words.dart`) are short chunks such as «Меня» or «Меня зовут». Few of them are a whole course
 * line, so the line clips of `synthesize-bundle-audio` rarely cover them; without a clip of their own they fell back to
 * the device's voice, and a device without one for the course's variety stayed silent.
 *
 * Each word is read once by the course's learner voice (`lib/bundle-voices.ts`, the voice of the learner's lines and of
 * the cut beginner clips). A word alone after the course lines' plain-language instructions is often read together with
 * them («Speak in natural standard Russian… Бассейн»), so the variety is given as director's notes ({@link wordPrompt}),
 * which the voice reads less often. When it still reads them, or says a word spelled like an English one the English
 * way («Name», «Glace»), the next takes ask otherwise ({@link takePrompt}: a short `[variety]` tag, then the word
 * alone). A take is kept only when it is short enough to be the word alone ({@link maxWordSeconds}) and the stronger
 * listening model, told the variety, hears the word, nothing else, said naturally; saved as
 * `apps/mobile_flutter/assets/sounds/words/<voice>-<sha>.mp3` and mapped in
 * `apps/mobile_flutter/lib/features/adventure/word_clips.g.dart`. The clips are bundled with the app (small, offline).
 *
 * Google's Gemini API first (its daily quota is small: 100 voice requests per model), OpenRouter when Google refuses
 * (`--provider google` never spends on OpenRouter). Progressive: a take is written to a temporary file and becomes the
 * word's clip only once it passes the checks, so every clip on disk is checked, and a later run (after a quota, an
 * error or an interruption) makes only the words still without one. A word gets a new clip only when its text or
 * voice changes.
 *
 * `--recheck` listens again to the clips already made and retakes those the listener now turns down (made before it
 * was told the variety), keeping the old clip when no retake passes.
 *
 * Usage: pnpm --filter @langquest/scripts synthesize-word-audio [-- --track russian] [-- --limit 5] [-- --dry-run]
 */
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, readdirSync, renameSync, rmSync } from 'node:fs';
import { resolve } from 'node:path';
import { flagBool, flagNumber, flagString, isDirectRun, runCli, type CliIo, type CliSpec, type ParsedArgs } from './lib/cli';
import { repoRoot, writeTextFileSync } from './lib/io';
import { BUNDLE_VOICES, SHARED_VOICES, VOICE_INSTRUCTIONS, type BundleVoice } from './lib/bundle-voices';
import { loadCreationSettings } from './lib/development-models';
import { Providers, SECOND_LISTENER_MODEL, clipName, googlePace, listen, synthesize } from './synthesize-bundle-audio';

export const WORDS_DIR = 'apps/mobile_flutter/assets/sounds/words';
export const WORD_BANK = 'apps/mobile_flutter/lib/features/adventure/word_bank.dart';
export const SCENE_WORDS = 'apps/mobile_flutter/lib/features/adventure/scene_words.dart';
export const WORD_CLIPS = 'apps/mobile_flutter/lib/features/adventure/word_clips.g.dart';

export const spec: CliSpec = {
  name: 'synthesize-word-audio',
  summary: 'Record every illustrated word of the adventure lessons with the course learner voice into the Flutter assets.',
  flags: [
    { name: 'track', type: 'string', description: 'Only this course track (or several, comma-separated).' },
    { name: 'limit', type: 'number', description: 'Synthesize at most this many new clips.', default: 0 },
    { name: 'concurrency', type: 'number', description: 'Parallel requests.', default: 4 },
    { name: 'no-verify', type: 'boolean', description: 'Keep clips without the listening check.', default: false },
    { name: 'attempts', type: 'number', description: 'Takes tried per clip before giving up.', default: 3 },
    { name: 'provider', type: 'string', description: 'auto (Google, then OpenRouter when Google refuses; default), google or openrouter.', default: 'auto' },
    { name: 'google-rpm', type: 'number', description: "Voice requests per minute on Google's API.", default: 10 },
    {
      name: 'recheck',
      type: 'boolean',
      description: 'Listen again to the clips already made (the listener told the variety); retake those it turns down, keeping the old clip when no retake passes.',
      default: false,
    },
    { name: 'map-only', type: 'boolean', description: 'Only rewrite word_clips.g.dart from the clips on disk (e.g. while another run records).', default: false },
  ],
  examples: ['synthesize-word-audio -- --dry-run', 'synthesize-word-audio -- --track russian --limit 3'],
};

/** A Dart string literal's value ('…' or "…", with backslash escapes). */
function dartString(literal: string): string {
  const body = literal.slice(1, -1);
  return body.replace(/\\(u\{[0-9a-fA-F]+\}|u[0-9a-fA-F]{4}|.)/g, (_, e: string) => {
    if (e.startsWith('u{')) return String.fromCodePoint(parseInt(e.slice(2, -1), 16));
    if (e.length === 5 && e.startsWith('u')) return String.fromCodePoint(parseInt(e.slice(1), 16));
    return ({ n: '\n', t: '\t' } as Record<string, string>)[e] ?? e;
  });
}

const STRING = String.raw`'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*"`;
const SCENE_WORD = new RegExp(String.raw`SceneWord\(WordIdea\.\w+,\s*(${STRING})`, 'g');

/** The body of a top-level `const name = …{ … };` declaration. */
function declaration(source: string, name: string): string {
  const start = source.indexOf(`const ${name} `);
  if (start < 0) throw new Error(`${name} not found`);
  const end = source.indexOf('\n};', start);
  return source.slice(start, end);
}

/** Every word text of the bank, per bank track (`'russian': {` / `'russian': [` at two spaces). */
export function bankWords(wordBank: string, sceneWords: string): Map<string, Set<string>> {
  const words = new Map<string, Set<string>>();
  const add = (track: string, text: string): void => {
    if (!words.has(track)) words.set(track, new Set());
    words.get(track)!.add(text);
  };
  for (const name of ['sceneVocabulary', 'replyVocabulary']) {
    const parts = declaration(wordBank, name).split(/\n {2}'([a-z-]+)': [[{]/);
    for (let i = 1; i < parts.length; i += 2) {
      for (const m of parts[i + 1]!.matchAll(SCENE_WORD)) add(parts[i]!, dartString(m[1]!));
    }
  }
  // The feminine forms (`_inflect`): `('russian', WordIdea.x) => const SceneWord(WordIdea.y, 'Новая', …)`.
  const inflection = new RegExp(String.raw`\(((?:'[a-z-]+'(?:\s*\|\|\s*)?)+),\s*WordIdea\.\w+\)\s*=>\s*const\s+SceneWord\(WordIdea\.\w+,\s*(${STRING})`, 'g');
  for (const m of sceneWords.matchAll(inflection)) {
    for (const t of m[1]!.matchAll(/'([a-z-]+)'/g)) add(t[1]!, dartString(m[2]!));
  }
  return words;
}

export interface Word {
  trackId: string;
  text: string;
  voice: BundleVoice;
  /** The variety the word is said in (`VOICE_INSTRUCTIONS`): asked of the voice, and told to the listener. */
  variety: string;
  prompt: string;
}

/** The variety, as director's notes: part of the voice's identity (and so of the clip's name). */
export const accentNotes = (trackId: string): string => `### DIRECTOR'S NOTES\nAccent: ${varietyOf(trackId)}.\n### TRANSCRIPT`;

export function varietyOf(trackId: string): string {
  const variety = VOICE_INSTRUCTIONS[SHARED_VOICES[trackId] ?? trackId] ?? VOICE_INSTRUCTIONS[trackId];
  if (!variety) throw new Error(`No variety for ${trackId}`);
  return variety;
}

/** What the voice is asked: the notes, then the word alone. */
export const wordPrompt = (voice: BundleVoice, text: string): string => `${voice.instructions}\n${text}`;

/** What take [attempt] (from 1) asks: the director's notes, then a `[variety]` tag (rarely read aloud, and it keeps
 * «Name» German), then the word alone (never read aloud, but in the voice's own guess at the language); and again.
 * The clip's name does not depend on it: only the voice's notes are part of its identity. */
export function takePrompt(word: Pick<Word, 'text' | 'variety' | 'prompt'>, attempt: number): string {
  const prompts = [word.prompt, `[${word.variety}] ${word.text}`, word.text];
  return prompts[(attempt - 1) % prompts.length]!;
}

/** The longest a clip of [text] may be (with the encoder's 0.37 s of padding): any instructions read aloud exceed it. */
export function maxWordSeconds(text: string): number {
  let weight = 0;
  for (const ch of text) weight += /[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/u.test(ch) ? 0.32 : /\s/u.test(ch) ? 0.05 : 0.12;
  return 2 + weight;
}

/** The listener's lowest naturalness rating kept for a word (lines need 8). */
export const WORD_NATURALNESS = 6;

const seconds = (file: string): number =>
  Number(execFileSync('ffprobe', ['-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', file]).toString().trim());

/** The words with the voice that reads them: the course's learner voice. */
export function wordLines(words: Map<string, Set<string>>, model: string, onlyTrack?: string): Word[] {
  const lines: Word[] = [];
  for (const [trackId, texts] of [...words].sort(([a], [b]) => a.localeCompare(b))) {
    if (onlyTrack && trackId !== onlyTrack) continue;
    const learner = BUNDLE_VOICES[trackId]?.learner;
    if (!learner) throw new Error(`No bundle voice for ${trackId}`);
    const voice = { ...learner, model, instructions: accentNotes(trackId) };
    const variety = varietyOf(trackId);
    for (const text of [...texts].sort()) lines.push({ trackId, text, voice, variety, prompt: wordPrompt(voice, text) });
  }
  return lines;
}

const dartLiteral = (s: string): string => `'${s.replace(/\\/g, '\\\\').replace(/'/g, "\\'").replace(/\$/g, '\\$')}'`;

/** The generated Dart map: track → word text → bundled clip. */
export function wordClipsDart(map: Map<string, Map<string, string>>): string {
  const out = [
    '// GENERATED by scripts/src/synthesize-word-audio.ts. Do not edit by hand.',
    '// Each illustrated word of the adventure lessons (word_bank.dart), read by the course learner voice (Gemini TTS,',
    '// synthetic) and checked by a listening model. Bundled under assets/sounds/words/.',
    '',
    'const wordClips = <String, Map<String, String>>{',
  ];
  for (const [track, words] of [...map].sort(([a], [b]) => a.localeCompare(b))) {
    out.push(`  ${dartLiteral(track)}: {`);
    for (const [text, file] of [...words].sort(([a], [b]) => a.localeCompare(b))) out.push(`    ${dartLiteral(text)}: ${dartLiteral(file)},`);
    out.push('  },');
  }
  out.push('};', '');
  return out.join('\n');
}

export async function main(args: ParsedArgs, io: CliIo): Promise<number> {
  const root = repoRoot();
  const only = flagString(args, 'track');
  const tracks = only ? new Set(only.split(',').map((t) => t.trim())) : undefined;
  const recheck = flagBool(args, 'recheck');
  const { voiceModel } = await loadCreationSettings();
  const words = bankWords(readFileSync(resolve(root, WORD_BANK), 'utf8'), readFileSync(resolve(root, SCENE_WORDS), 'utf8'));
  const all = wordLines(words, voiceModel);
  const lines = tracks ? all.filter((l) => tracks.has(l.trackId)) : all;
  const dir = resolve(root, WORDS_DIR);
  const todo = new Map<string, Word>();
  for (const l of lines) {
    const name = clipName(l.voice, l.text);
    if (existsSync(resolve(dir, name)) === recheck && !todo.has(name)) todo.set(name, l);
  }
  io.log(`${lines.length} words, ${todo.size} clips to ${recheck ? 'check again' : 'synthesize'} (${[...todo.values()].reduce((n, l) => n + l.text.length, 0)} characters)`);
  if (args.dryRun) return 0;
  if (flagBool(args, 'map-only')) return writeMap(root, all, io);
  const mode = flagString(args, 'provider') ?? 'auto';
  if (mode !== 'auto' && mode !== 'google' && mode !== 'openrouter') {
    io.error(`--provider must be auto, google or openrouter (got ${mode})`);
    return 2;
  }
  const providers = new Providers(mode);
  googlePace.voiceRpm = flagNumber(args, 'google-rpm') ?? 10;
  mkdirSync(dir, { recursive: true });
  const limit = flagNumber(args, 'limit') ?? 0;
  const verify = !flagBool(args, 'no-verify');
  const attempts = Math.max(1, flagNumber(args, 'attempts') ?? 3);
  const queue = [...todo.entries()].slice(0, limit > 0 ? limit : undefined);
  let failed = 0;
  const rechecked = { sound: 0, replaced: 0, keptOld: 0 };
  const workers = Array.from({ length: Math.max(1, flagNumber(args, 'concurrency') ?? 4) }, async () => {
    for (let next = queue.shift(); next; next = queue.shift()) {
      const [name, line] = next;
      const clip = resolve(dir, name);
      // Not an .mp3 until kept: an interrupted run leaves no unchecked clip behind.
      const out = `${clip}.take`;
      try {
        if (recheck) {
          const heard = await listen(clip, line.text, providers, SECOND_LISTENER_MODEL, WORD_NATURALNESS, line.variety);
          if (heard.ok) {
            rechecked.sound += 1;
            continue;
          }
          io.log(`  recheck ${line.trackId} ${name}  ${line.text}  (${heard.note})`);
        }
        let kept = false;
        for (let attempt = 1; attempt <= attempts && !kept; attempt++) {
          await synthesize({ ...line, prompt: takePrompt(line, attempt) }, `${out}.mp3`, providers);
          renameSync(`${out}.mp3`, out);
          if (!verify) {
            renameSync(out, clip);
            kept = true;
            break;
          }
          const length = seconds(out);
          if (length > maxWordSeconds(line.text)) {
            io.log(`  retry ${line.trackId} ${name}  ${line.text}  (${length.toFixed(1)} s: more than the word)`);
            continue;
          }
          // The light listener missed instructions read aloud before a single word: the stronger one hears it. It rates
          // a word said alone a little less natural than a conversational line (7/10 for a clean «Билет»).
          const heard = await listen(out, line.text, providers, SECOND_LISTENER_MODEL, WORD_NATURALNESS, line.variety);
          kept = heard.ok;
          if (kept) renameSync(out, clip);
          io.log(`  ${kept ? 'kept' : 'retry'} ${line.trackId} ${name}  ${line.text}  (${heard.note})`);
        }
        if (recheck) rechecked[kept ? 'replaced' : 'keptOld'] += 1;
        if (!kept && recheck) io.log(`  kept the old clip of ${line.trackId} «${line.text}»: no retake passed`);
        else if (!kept) throw new Error('no take passed the listening check');
      } catch (error) {
        failed += 1;
        rmSync(out, { force: true });
        rmSync(`${out}.mp3`, { force: true });
        io.error(`  ${line.trackId} «${line.text}»: ${(error as Error).message}`);
      }
    }
  });
  await Promise.all(workers);
  if (recheck) io.log(`rechecked: ${rechecked.sound} sound, ${rechecked.replaced} replaced, ${rechecked.keptOld} turned down but kept (no retake passed)`);
  if (todo.size) {
    io.log(`requests served: Google ${providers.used.google}, OpenRouter ${providers.used.openrouter}`);
    for (const e of providers.googleErrors) io.log(`  Google said: ${e}`);
  }

  if (!tracks && !limit && !failed && !recheck) {
    const used = new Set(all.map((l) => clipName(l.voice, l.text)));
    for (const f of readdirSync(dir)) if (f.endsWith('.mp3') && !used.has(f)) rmSync(resolve(dir, f));
  }
  writeMap(root, all, io);
  if (failed) io.log(`${failed} failed`);
  return failed ? 1 : 0;
}

/** Writes the map of every word whose clip is on disk (every `.mp3` there passed the checks; takes are not `.mp3`). */
function writeMap(root: string, all: Word[], io: CliIo): number {
  const dir = resolve(root, WORDS_DIR);
  const map = new Map<string, Map<string, string>>();
  for (const l of all) {
    const name = clipName(l.voice, l.text);
    if (!existsSync(resolve(dir, name))) continue;
    if (!map.has(l.trackId)) map.set(l.trackId, new Map());
    map.get(l.trackId)!.set(l.text, `assets/sounds/words/${name}`);
  }
  writeTextFileSync(resolve(root, WORD_CLIPS), wordClipsDart(map));
  const missing = all.filter((l) => !map.get(l.trackId)?.has(l.text));
  io.log(`wrote ${WORD_CLIPS}: ${all.length - missing.length} of ${all.length} words recorded`);
  for (const l of missing.slice(0, 20)) io.log(`  missing: ${l.trackId} «${l.text}»`);
  return 0;
}

if (isDirectRun(import.meta.url)) {
  runCli(spec, process.argv.slice(2), main).then((code) => {
    process.exitCode = code;
  });
}
