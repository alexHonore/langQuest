import { PricingTable } from '@langquest/ai/openrouter/pricing';
import { sha256Hex } from '@langquest/telemetry/privacy';
import { ApiProblem } from '../http/envelope';
import type { SharedServices } from '../services/context';
import { resolveRoles, TokenError, type TokenVerifier } from '../middleware/auth';
import { createLogger } from '../middleware/logging';
import { aiBudgetLimits, assertAiAvailable, learnerAiBudget } from './ai-budget';
import { deviceAccess } from './device-access';
import { identifyInstallation } from './installation';

type Reservation = {
  token: string;
  installation: string;
  preview: boolean;
  task: 'chat' | 'voice' | 'speech' | 'usage';
  units: number;
  /**
   * Who is asked. For a chat reply: `openrouter` when the game Worker asks OpenRouter; left out, Cloudflare's model.
   * For a voice: `live` when it asks the lighter voice model (a resident's own reply); left out, the model of the
   * stored clips.
   */
  route?: string;
};

const prices = new PricingTable();
const log = createLogger('warn', { service: 'moscow-budget' });

// The game Worker supplies lengths only. Never forward a prompt, an audio
// sample or a client-selected price. Estimate speech as in Studio's clipPrice.
function estimate(task: Reservation['task'], units: number, route?: string) {
  if (!Number.isSafeInteger(units) || units <= 0 || units > 660000) throw Error('invalid length');
  switch (task) {
    case 'chat':
      // Approximate two Russian characters per input token and budget the
      // full 210-token reply. Rates in USD per million input/output tokens.
      if (route === 'openrouter') {
        // The model the game Worker asks first (`first.model` in its worker.mjs).
        const model = 'openai/gpt-6-luna';
        const cost = prices.estimateChat(model, Math.ceil(units / 2), 210);
        if (!cost) throw Error('unknown chat model');
        return {
          task: 'character_dialogue',
          provider: 'openrouter',
          model,
          estimated_cost_usd: cost,
        } as const;
      }
      return {
        task: 'character_dialogue',
        provider: 'cloudflare',
        model: '@cf/meta/llama-3.3-70b-instruct-fp8-fast',
        estimated_cost_usd: (Math.ceil(units / 2) * 0.293 + 210 * 2.253) / 1e6,
      } as const;
    case 'voice':
      // Mono 16-bit 16kHz WAV, base64 length. Round up to a full second.
      return {
        task: 'speech_recognition',
        provider: 'cloudflare',
        model: '@cf/openai/whisper-large-v3-turbo',
        estimated_cost_usd: (Math.ceil((units * 0.75) / 32000) * 0.0005) / 60,
      } as const;
    case 'speech': {
      // The two models of the game Worker's speech.mjs: `live` for a resident's own reply, `model` for every stored
      // clip and for the safety net of a reply.
      const model =
        route === 'live' ? 'google/gemini-3.8-flash-lite-tts' : 'google/gemini-3.8-flash-tts';
      // One length estimate for both. The lighter model speaks a little slower (57 characters took it 3.60 to
      // 4.32 s against 2.91 to 3.56 s, four tries each on 2026-12-26), and this still counts more than its longest
      // clip of that test: 4.83 s, priced $0.00081 where the dearest was billed $0.00066.
      const cost = prices.estimateSpeech(
        model,
        units + 120,
        Math.ceil(Math.max(1.5, units / 13 + 0.45) * 25),
      );
      if (!cost) throw Error('unknown speech model');
      return {
        task: 'speech_synthesis',
        provider: 'openrouter',
        model,
        estimated_cost_usd: cost,
      } as const;
    }
    default:
      throw Error('unknown task');
  }
}

// Invoked serially by the game's budget Durable Object. This is an append-only
// charge for an authorized provider attempt, including a malformed response.
export async function reserveMoscow(
  shared: SharedServices,
  verifier: TokenVerifier,
  request: Reservation,
) {
  try {
    const { service, config } = shared;
    const { token, installation, task, units, route } = request;
    const actor = token ? await verifier.verify(token) : null;
    if (!actor && !request.preview) return { status: 401 };
    // All anonymous, isolated preview traffic shares a single device limit.
    const tag = actor
      ? identifyInstallation(
          { ...actor, accessToken: token, roles: [], tokenRole: actor.role },
          installation,
          'flutter-web',
        )!
      : {
          installation: sha256Hex('moscow:isolated-preview').slice(0, 32),
          platform: 'moscow-preview',
        };
    if ((await deviceAccess(service, tag.installation)).blocked) return { status: 403 };
    const userId = actor?.userId ?? null;
    const staff = userId ? (await resolveRoles(service, userId)).length > 0 : false;
    const charge = task === 'usage' ? null : estimate(task, units, route);
    const budget = await learnerAiBudget({
      service,
      log,
      userId,
      staff,
      device: tag.installation,
      limits: aiBudgetLimits(config.env),
      reserveUsd: charge?.estimated_cost_usd ?? 0,
      measure: task === 'usage',
    });
    assertAiAvailable(budget);
    if (!charge)
      return { status: 200, percent: budget.percent ?? null, resumesAt: budget.resumesAt };
    const { error } = await service.from('ai_requests').insert({
      ...charge,
      user_id: userId,
      trace_id: crypto.randomUUID(),
      success: true,
      redacted_log: { ...tag, purpose: 'moscow', stage: 'authorized_attempt' },
    });
    return { status: error ? 503 : 204 };
  } catch (error) {
    if (error instanceof ApiProblem && error.code === 'rate_limited') {
      const details = error.details;
      if (
        request.task === 'usage' &&
        details &&
        typeof details === 'object' &&
        'reason' in details &&
        details.reason === 'ai_monthly_rest' &&
        'resumesAt' in details &&
        typeof details.resumesAt === 'string'
      )
        return { status: 200, percent: 100, resumesAt: details.resumesAt };
      return { status: 429, details: error.details };
    }
    if (error instanceof TokenError && error.reason !== 'provider_unavailable')
      return { status: 401 };
    return { status: 503 };
  }
}
