import { describe, expect, it } from 'vitest';
import { CREATION_TTS_DEFAULT, type ModelProfile } from '@langquest/contracts';
import type { Row } from '@langquest/db/types';
import { creationSettings } from './development-models';
import { bundleLines, clipName } from '../synthesize-bundle-audio';

function shared(task: ModelProfile['task'], creationModel: string, enabled = true) {
  const id = crypto.randomUUID();
  const override: ModelProfile = {
    id,
    task,
    targetVariety: null,
    sourceLanguage: null,
    primaryModel: creationModel,
    provider: 'openrouter',
    fallbackModels: [],
    params: {},
    enabled,
    version: 5,
    latencyClass: 'batch',
    dailyBudgetUsd: null,
    benchmarkStatus: 'passing',
    updatedAt: new Date().toISOString(),
  };
  return {
    id,
    task,
    primary_model: 'example/learner-only',
    enabled: true,
    version: 3,
    fallback_models: [],
    target_variety_id: null,
    source_language_code: null,
    provider: 'openrouter',
    params: {},
    latency_class: 'interactive',
    benchmark_status: 'passing',
    daily_budget_usd: null,
    updated_at: override.updatedAt,
    created_at: override.updatedAt,
    updated_by: null,
    capabilities: { studioDevelopment: override },
  } as Row<'ai_model_profiles'>;
}

describe('authoring models', () => {
  it('loads only independently enabled creation overrides, even when the learner row is disabled', () => {
    const text = shared('source_explanation', 'example/author');
    const tts = shared('speech_synthesis', 'google/gemini-3.8-flash-lite-tts');
    tts.enabled = false;
    const config = creationSettings([text, tts]);
    expect(config.voiceModel).toBe('google/gemini-3.8-flash-lite-tts');
    const lookup = {
      task: 'source_explanation',
      targetVariety: 'fr',
      sourceLanguage: 'en',
    } as const;
    expect(config.profiles.resolve(lookup).primaryModel).toBe('example/author');
    const reset = creationSettings([
      shared('source_explanation', 'example/author', false),
      shared('speech_synthesis', 'google/gemini-3.8-flash-lite-tts', false),
    ]);
    expect(reset.voiceModel).toBe(CREATION_TTS_DEFAULT);
    expect(reset.profiles.resolve(lookup).primaryModel).not.toContain('example/');
    expect(
      creationSettings([{ ...text, target_variety_id: 'fr' }]).profiles.resolve(lookup)
        .primaryModel,
    ).not.toContain('example/');
  });

  it('changing generation models preserves the cast and differentiates cached clips', () => {
    const chapters = [
      {
        courseTrackId: 'french',
        characters: [{ key: 'a' }],
        missions: [
          {
            characterKey: 'a',
            expressions: [
              { id: 'one', text: 'Bonjour', speaker: 'character' },
              { id: 'two', text: 'Bonjour', speaker: 'learner' },
            ],
          },
        ],
      },
    ];
    const originals = bundleLines(chapters);
    const updated = bundleLines(chapters, undefined, 'google/gemini-3.8-flash-lite-tts');
    expect(updated.map((l) => l.voice.voice)).toEqual(originals.map((l) => l.voice.voice));
    expect(new Set(updated.map((l) => l.voice.voice)).size).toBe(2);
    expect(clipName(updated[0]!.voice, 'Bonjour')).not.toBe(
      clipName(originals[0]!.voice, 'Bonjour'),
    );
  });
});
