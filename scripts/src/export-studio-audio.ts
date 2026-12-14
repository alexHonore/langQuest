/** Offline input for the authenticated Studio audio planner. No speech synthesis or credentials.
 * First run Flutter's tool/narration_texts_test.dart. One compressed block per course keeps
 * the Worker from parsing thousands of unrelated utterances on every learner request. */
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { gzipSync } from 'node:zlib';
import { repoRoot } from './lib/io';
import { voiceForLine, type BundleVoice } from './lib/bundle-voices';
import { NARRATOR_VOICES } from './synthesize-narration';
import type { StudioTrackBlock, StudioCatalogFile } from '@langquest/contracts';

const root = repoRoot();
const path = (name: string) => resolve(root, 'apps/mobile_flutter', name);
const load = (name: string) => JSON.parse(readFileSync(path(name), 'utf8'));
const fingerprint = (name: string) =>
  createHash('sha256')
    .update(readFileSync(path(name)))
    .digest('hex')
    .slice(0, 12);
const prompts = load('build/studio_lessons.json');
const catalogs = load('assets/content/catalog.json');
const data: StudioCatalogFile = { tracks: [], blocks: {}, cast: {} };
function cast(v: BundleVoice) {
  data.cast[v.id] = { voice: v.voice, instructions: v.instructions ?? '', label: v.label };
  return v.id;
}
for (const v of Object.values(NARRATOR_VOICES)) cast(v);
let clips = 0,
  lessons = 0;
for (const { id, names, targetVarietyId } of catalogs.tracks) {
  const chapters = 'assets/content/chapters/' + id + '.json';
  const voices = 'assets/content/voices/' + id + '.json';
  const published = load(voices);
  const sources = Object.keys(prompts[id]).sort() as ('en' | 'fr')[];
  const track: StudioCatalogFile['tracks'][number] = { id, names, sources, lessons: [] };
  const block: StudioTrackBlock = {
    variety: targetVarietyId,
    chapters: fingerprint(chapters),
    voices: fingerprint(voices),
    narration: {},
    lines: [],
    mix: {},
  };
  for (const source of sources) {
    const narration = 'assets/content/narration/' + source + '/' + id + '.json';
    const mix = prompts[id][source]._mix as string[];
    block.mix[source] = [...mix];
    if (existsSync(path(narration))) {
      const mapped = load(narration).clips;
      block.narration[source] = fingerprint(narration);
      // An exact fingerprint permits the API to skip downloading a full manifest.
      for (const lesson of Object.values(prompts[id][source]) as {
        questions: string[];
        narration: string[];
      }[]) {
        if (Array.isArray(lesson)) continue;
        if ([...lesson.questions, ...lesson.narration, ...mix].some((t) => !mapped[t]))
          delete block.narration[source];
      }
    }
  }
  for (const chapter of load(chapters).chapters) {
    for (const [i, mission] of chapter.missions.entries()) {
      const key = chapter.key + ':' + mission.key;
      const character = chapter.characters.find(
        (c: { key: string }) => c.key === mission.characterKey,
      );
      const lesson: StudioTrackBlock['lines'][number] = { prompts: {}, dialogue: [] };
      for (const source of sources) {
        const set = prompts[id][source][key];
        if (!set) throw new Error('Missing prompts for ' + key);
        const t = mission.titles[source];
        if (block.mix[source]?.includes(t)) {
          set.narration.push(t);
          block.mix[source] = block.mix[source]!.filter((value) => value !== t);
        }
        lesson.prompts[source] = set;
      }
      for (const exp of mission.expressions) {
        const v = voiceForLine(
          id,
          exp.speaker === 'character' ? 'character' : 'learner',
          character?.voice ?? null,
        );
        if (!v) throw new Error('No voice for ' + id);
        lesson.dialogue.push([exp.id, exp.text, cast(v), !!published.lines[exp.id]?.file]);
        clips++;
      }
      const en = mission.titles.en ?? mission.titles.fr ?? mission.situation;
      track.lessons.push({
        id: key,
        chapter: chapter.chapterIndex,
        number: i + 1,
        en,
        fr: mission.titles.fr ?? en,
      });
      block.lines.push(lesson);
      lessons++;
    }
  }
  data.tracks.push(track);
  data.blocks[id] = gzipSync(JSON.stringify(block), { level: 9 }).toString('base64');
}
const dest = resolve(root, 'apps/api/src/services/studio-audio-catalog.json');
const contents = JSON.stringify(data, null, 1) + '\n';
if (process.argv.includes('--check')) {
  if (readFileSync(dest, 'utf8') !== contents) throw new Error('Refresh the Studio audio catalog');
} else writeFileSync(dest, contents);
console.log(
  data.tracks.length +
    ' courses, ' +
    lessons +
    ' lessons, ' +
    clips +
    ' dialogue lines, ' +
    contents.length +
    ' bytes',
);
