import { MEANING_PROMPT_TEMPLATE, type VerifiedAnswerCache } from '@langquest/ai/semantic/meaning';
import type { ModelProfileRegistry } from '@langquest/ai/profiles';
import { hmacSha256Hex } from '@langquest/telemetry/privacy';
import type { EdgeCache } from './cache';

export const ANSWER_TTL_SECONDS = 86_400;

/**
 * Only a number (positive verdict confidence) is stored. A new take still has
 * to pass audio screening and transcription. Bind the lookup to the actual
 * lesson, learner and model configuration, not just to a phrase or a session.
 */
export function verifiedAnswers(
  cache: EdgeCache,
  profiles: ModelProfileRegistry,
  salt: string,
  userId: string,
  waitUntil: (work: Promise<unknown>) => void,
): VerifiedAnswerCache {
  const secret = hmacSha256Hex(salt, 'langquest:answer-reuse:v1');
  return {
    key(input) {
      const { language, references, utterance, utteranceConfidence } = input;
      if (
        references.length !== 1 ||
        !references[0]?.intentId ||
        !utterance.trim() ||
        (utteranceConfidence != null && utteranceConfidence < 0.6)
      )
        return null;
      const { targetVariety, targetTrack, sourceLanguage, regionalPreference } = language;
      const profile = profiles.find({ task: 'meaning_assessment', targetVariety, sourceLanguage });
      if (!profile) return null;
      const fields = JSON.stringify([
        userId,
        targetTrack,
        targetVariety,
        sourceLanguage,
        regionalPreference ?? null,
        references[0].intentId,
        references[0].text,
        input.intentDescription ?? null,
        utterance.normalize('NFC').trim(),
        MEANING_PROMPT_TEMPLATE.version,
        profile.id,
        profile.version,
        profile.provider,
        profile.primaryModel,
        profile.fallbackModels,
        profile.params,
      ]);
      return 'verified-answer:' + hmacSha256Hex(secret, fields);
    },
    async get(key) {
      const hit = await cache.get(key);
      const confidence = Number(hit?.body);
      return confidence >= 0.95 && confidence <= 1 ? confidence : null;
    },
    put(key, confidence) {
      if (confidence >= 0.95 && confidence <= 1) {
        waitUntil(cache.put(key, String(confidence), ANSWER_TTL_SECONDS).catch(() => undefined));
      }
    },
  };
}
