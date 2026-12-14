import { describe, expect, it, vi } from 'vitest';
import { ModelProfileRegistry } from '@langquest/ai/profiles';
import { ctxFor } from '@langquest/ai/test-support/fakes';
import { createEdgeCache } from '../../services/cache';
import { ANSWER_TTL_SECONDS, verifiedAnswers } from '../../services/verified-answers';

describe('high confidence answer reuse', () => {
  it('only stores opaque keys and confidence and invalidates by learner, content, language, model and expiry', async () => {
    const edge = createEdgeCache({ cache: null });
    const save = vi.spyOn(edge, 'put');
    const profiles = new ModelProfileRegistry();
    const make = (id: string) => verifiedAnswers(edge, profiles, 'test-salt', id, () => {});
    const a = make('student-one'),
      b = make('student-two');
    const input = {
      language: ctxFor('english', 'fr'),
      references: [{ text: 'Good morning', intentId: 'greeting' }],
      utterance: 'well hello there',
    };
    const key = a.key(input)!;
    expect(key).toMatch(/^verified-answer:[0-9a-f]{64}$/);
    expect(a.key({ ...input, utteranceConfidence: 0.24 })).toBeNull();
    expect(a.key({ ...input, references: [{ text: 'Good morning' }] })).toBeNull();
    a.put(key, 0.7);
    expect(await a.get(key)).toBeNull();
    a.put(key, 0.96);
    expect(save).toHaveBeenCalledExactlyOnceWith(key, '0.96', ANSWER_TTL_SECONDS);
    expect(await a.get(key)).toBe(0.96);
    expect(await b.get(b.key(input)!)).toBeNull();
    expect(a.key({ ...input, language: ctxFor('french', 'en') })).not.toBe(key);
    expect(
      a.key({ ...input, references: [{ text: 'Good evening', intentId: 'greeting' }] }),
    ).not.toBe(key);
    expect(
      a.key({ ...input, references: [{ text: 'Good morning', intentId: 'greeting-two' }] }),
    ).not.toBe(key);
    expect(a.key({ ...input, utterance: 'well goodbye' })).not.toBe(key);
    const original = profiles.resolve({
      task: 'meaning_assessment',
      targetVariety: 'en',
      sourceLanguage: 'fr',
    });
    profiles.upsert({ ...original, version: original.version + 1 });
    expect(a.key(input)).not.toBe(key);
    profiles.upsert({ ...original, primaryModel: 'example/new' });
    expect(a.key(input)).not.toBe(key);
    const clock = vi
      .spyOn(Date, 'now')
      .mockReturnValue(Date.now() + (ANSWER_TTL_SECONDS + 2) * 1000);
    try {
      expect(await a.get(key)).toBeNull();
    } finally {
      clock.mockRestore();
    }
  });

  it('bounds isolate storage and degrades to misses on cache outages', async () => {
    const edge = createEdgeCache({
      cache: {
        match: async () => {
          throw Error('offline');
        },
        put: async () => {
          throw Error('offline');
        },
        delete: async () => false,
      },
    });
    for (let i = 1; i <= 5; i++) await edge.put('clip' + i, 'a'.repeat(1024 * 1024), 100);
    expect(await edge.get('clip1')).toBeNull();
    expect((await edge.get('clip5'))?.body.length).toBe(1024 * 1024);
  });
});
