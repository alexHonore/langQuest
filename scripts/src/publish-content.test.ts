import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import audioRepairs from '../../apps/mobile_flutter/assets/audio/repairs.json';
import { describe, expect, it } from 'vitest';
import { IMMUTABLE, contentObjectName, indexDocument, planRelease, preserveStudioAudio } from './publish-content';
import { repoRoot } from './lib/io';

describe('publish-content', () => {
  const { objects, index } = planRelease(repoRoot());

  it('keeps Studio narration and updated voices across unrelated releases, rejects conflicting edits', () => {
    const voices = 'content/voices/japanese.json';
    const narration = 'content/narration/en/japanese.json';
    const files = { ...index, [voices]: 'content/voices/japanese.new.json', [narration]: 'content/narration/en/japanese.new.json' };
    const live = { files, studioAudioBases: { [voices]:index[voices]!, [narration]:'' } };
    const doc = JSON.parse(preserveStudioAudio(index, live, new Date()));
    expect(doc.files[voices]).toBe(files[voices]);
    expect(doc.files[narration]).toBe(files[narration]);
    expect(doc.studioAudioBases).toEqual(live.studioAudioBases);
    expect(() => preserveStudioAudio({ ...index, [voices]:'other.json' }, live, new Date())).toThrow(/Merge/);
    expect(() => preserveStudioAudio({ ...index, 'content/chapters/japanese.json':'other.json' }, live, new Date())).toThrow(/Merge/);
  });

  it('names each content file by what it holds, and lists it in the index the app reads', () => {
    expect(contentObjectName('content/catalog.json', Buffer.from('a'))).toMatch(/^content\/catalog\.[0-9a-f]{12}\.json$/);
    expect(contentObjectName('content/catalog.json', Buffer.from('a'))).toBe(contentObjectName('content/catalog.json', Buffer.from('a')));
    expect(contentObjectName('content/catalog.json', Buffer.from('a'))).not.toBe(contentObjectName('content/catalog.json', Buffer.from('b')));
    for (const key of ['content/catalog.json', 'content/skills.json', 'content/cast.json', 'content/examples.json', 'content/chapters/spanish-spain.json', 'content/voices/spanish-spain.json']) {
      expect(index[key], key).toMatch(/\.[0-9a-f]{12}\.json$/);
    }
    // The file every course's voices are split from is not one the app reads.
    expect(Object.keys(index)).not.toContain('content/voices.json');
    expect(Object.keys(index).filter((k) => k.startsWith('content/chapters/'))).toHaveLength(30);
  });

  it('publishes the cleaned recording under the hash of its bytes and leaves the previous object out of new releases', () => {
    const byName = new Map(objects.map((object) => [object.name, object]));
    for (const [old, repair] of Object.entries(audioRepairs)) {
      const object = byName.get(`audio/${repair.file}`);
      expect(object, old).toBeDefined();
      const digest = createHash('sha256').update(readFileSync(object!.path)).digest('hex');
      expect(repair.file).toMatch(new RegExp(`\\.${digest.slice(0, 12)}\\.mp3$`));
      expect(byName.has(`audio/${old}`)).toBe(false);
    }
  });

  it('publishes the clips under their own names, and everything for good (the index aside)', () => {
    const clips = objects.filter((o) => o.name.startsWith('audio/'));
    expect(clips.length).toBeGreaterThan(2000);
    expect(clips.every((o) => /^audio\/(?:lines|tatoeba|narration)\/(?:clean\/)?[^/]+\.mp3$/.test(o.name) && o.contentType === 'audio/mpeg')).toBe(true);
    expect(objects.every((o) => o.cacheControl === IMMUTABLE)).toBe(true);
    expect(new Set(objects.map((o) => o.name)).size).toBe(objects.length);
    const doc = JSON.parse(indexDocument(index, new Date('2026-11-12T00:00:00Z'))) as { schemaVersion: number; files: Record<string, string> };
    expect(doc.schemaVersion).toBe(1);
    expect(doc.files).toEqual(index);
  });
});
