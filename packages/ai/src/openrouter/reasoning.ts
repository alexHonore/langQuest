/**
 * Which models take which `reasoning.effort`, and how a request is narrowed so the value never reaches a model that
 * refuses it.
 *
 * A model that thinks before it answers does so by default (GPT 6 Luna and Claude Haiku 5.5 at "medium"): the first
 * word of a call reply then waits about two seconds for a few hundred hidden tokens. `none` removes that wait.
 * OpenRouter's catalog marks some models as `mandatory` thinkers (Claude Sonnet 5.5, Gemini 3.8 Flash): they reject
 * `none`, and OpenRouter then tries the next model of the request's `models` list. So the value may only ride with
 * models that accept it.
 *
 * Every pair below was sent to the live API as `reasoning: { effort }` and answered, also with a strict JSON schema
 * and as a stream (2026-12-25). Add a pair only after trying it there.
 */
import type { ReasoningEffort } from '@langquest/contracts';

const ACCEPTED: Readonly<Record<string, readonly ReasoningEffort[]>> = {
  'openai/gpt-6-luna': ['none'],
  'anthropic/claude-haiku-5.5': ['none'],
};

/** Whether `model` is known to answer a request that carries `reasoning: { effort }`. */
export const acceptsReasoningEffort = (model: string, effort: ReasoningEffort): boolean => ACCEPTED[model]?.includes(effort) ?? false;

/**
 * How many models at the head of `models` accept `effort`: the request that carries the value names only those.
 * Zero when the first model does not accept it: the value is then left out and the model keeps its own default.
 */
export function modelsAccepting(models: readonly string[], effort: ReasoningEffort): number {
  let n = 0;
  while (n < models.length && acceptsReasoningEffort(models[n]!, effort)) n += 1;
  return n;
}
