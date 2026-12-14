import { ModelProfileRegistry } from '@langquest/ai';
import {
  CREATION_TTS_DEFAULT,
  isCreationVoiceModel,
  type ModelProfile,
} from '@langquest/contracts';
import { aiProfilesRepository } from '@langquest/db/repositories/ai-profiles';
import { developmentRows, rowToModelProfile } from '@langquest/db/development-models';
import type { Row } from '@langquest/db/types';
import { resolveServiceDb } from './db';

/** One immutable routing snapshot per generation run. Offline scripts keep the
 * built-ins. A configured hosted run must never quietly use a local database. */
export function creationSettings(rows: Row<'ai_model_profiles'>[]) {
  const overrides = developmentRows(rows)
    .map(rowToModelProfile)
    .filter((p): p is ModelProfile => !!p?.enabled);
  const profiles = new ModelProfileRegistry();
  for (const p of overrides) profiles.upsert(p, 'db');
  const tts = overrides.find(
    (p) => p.task === 'speech_synthesis' && !p.targetVariety && !p.sourceLanguage,
  );
  const voiceModel = tts?.primaryModel ?? CREATION_TTS_DEFAULT;
  if (!isCreationVoiceModel(voiceModel))
    throw new Error('Configured lesson audio model does not support the Gemini cast');
  return { profiles, voiceModel };
}

export async function loadCreationSettings(env = process.env) {
  const hosted = env.LANGQUEST_DB_TARGET === 'hosted';
  if (!hosted && !(env.SUPABASE_URL && env.SUPABASE_SERVICE_ROLE_KEY)) return creationSettings([]);
  const db = resolveServiceDb(env);
  if (hosted && db?.source !== 'env')
    throw new Error('Hosted model settings require SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY');
  if (!db || db.source !== 'env') return creationSettings([]);
  return creationSettings(await aiProfilesRepository(db.client).list());
}
