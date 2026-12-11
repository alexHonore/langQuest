/**
 * Per-learner monthly AI budget (owner's rule of 2026-12-11: a learner on the app two hours a day for a month should
 * cost about $10 of AI calls at most, "the less the better"). The learner's estimated spend since the start of the
 * month (UTC) is read from the `ai_requests` ledger (`ai_spend_this_month`, migration 172) and cached per isolate for a
 * minute:
 * - below the soft limit, every AI route runs as configured;
 * - from the soft limit, the economy route: dialect courses' calls and evaluations take the global, cheaper models
 *   instead of their stronger variety defaults (`economise`);
 * - from the cap, the optional AI features rest until the 1st of next month (UTC): new live calls, and pronunciation
 *   reports (and the older per-take feedback). A call already started finishes; takes are still checked for meaning
 *   (cheap speech-to-text), and narration still plays (its audio is cached and shared between learners).
 * The learner is never shown an amount or a meter (CONVENTIONS §6): a resting feature answers `rate_limited` with
 * `details.reason = 'ai_monthly_rest'` and the date it comes back. Staff are not limited. Reading the spend fails open
 * (normal route): the budget guards cost, it must never take the app down.
 */
import type { ModelProfileRegistry } from '@langquest/ai';
import type { DbClient } from '@langquest/db/client';
import { ApiProblem } from '../http/envelope';
import type { Logger } from '../middleware/logging';

export type AiBudgetMode = 'normal' | 'economy' | 'resting';

export interface AiBudget {
  mode: AiBudgetMode;
  /** When a resting learner's AI comes back: the first instant of next month (UTC). */
  resumesAt: string;
}

export interface AiBudgetLimits {
  /** From this monthly spend (USD), the economy route. */
  softUsd: number;
  /** From this monthly spend (USD), the optional AI features rest until next month. */
  capUsd: number;
}

export const AI_LEARNER_SOFT_USD_DEFAULT = 5;
export const AI_LEARNER_CAP_USD_DEFAULT = 10;

/** Tasks whose variety-scoped defaults use a stronger (dearer) model than the global route. */
const ECONOMY_TASKS = new Set(['character_dialogue', 'learner_evaluation']);

const CACHE_TTL_MS = 60_000;
const CACHE_MAX_USERS = 5_000;
const spendCache = new Map<string, { at: number; month: string; spentUsd: number }>();

export const monthOf = (now: Date): string => now.toISOString().slice(0, 7);

export const nextMonthStart = (now: Date): string => new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 1)).toISOString();

export function aiBudgetLimits(env: { AI_LEARNER_SOFT_USD?: number; AI_LEARNER_CAP_USD?: number }): AiBudgetLimits {
  const capUsd = env.AI_LEARNER_CAP_USD ?? AI_LEARNER_CAP_USD_DEFAULT;
  return { softUsd: Math.min(env.AI_LEARNER_SOFT_USD ?? AI_LEARNER_SOFT_USD_DEFAULT, capUsd), capUsd };
}

export function budgetModeFor(spentUsd: number, limits: AiBudgetLimits): AiBudgetMode {
  if (spentUsd >= limits.capUsd) return 'resting';
  if (spentUsd >= limits.softUsd) return 'economy';
  return 'normal';
}

/** The learner's estimated AI spend this month (USD); 0 when it cannot be read (fails open, logged). */
export async function monthSpendUsd(service: DbClient, log: Logger, userId: string, now: Date): Promise<number> {
  const month = monthOf(now);
  const hit = spendCache.get(userId);
  if (hit && hit.month === month && now.getTime() - hit.at < CACHE_TTL_MS) return hit.spentUsd;
  try {
    const res = await service.rpc('ai_spend_this_month', { p_user_id: userId });
    if (res.error) throw new Error(res.error.message);
    const spentUsd = Number(res.data ?? 0);
    if (!Number.isFinite(spentUsd) || spentUsd < 0) throw new Error(`unexpected spend ${String(res.data)}`);
    if (spendCache.size >= CACHE_MAX_USERS) spendCache.clear();
    spendCache.set(userId, { at: now.getTime(), month, spentUsd });
    return spentUsd;
  } catch (error) {
    log.warn('ai.budget_read_failed', { error: error instanceof Error ? error.message : String(error) });
    return 0;
  }
}

/** The budget of the request's learner: normal without one (public requests) and for staff. */
export async function learnerAiBudget(deps: { service: DbClient; log: Logger; userId: string | null; staff: boolean; limits: AiBudgetLimits; now?: Date }): Promise<AiBudget> {
  const now = deps.now ?? new Date();
  const resumesAt = nextMonthStart(now);
  if (!deps.userId || deps.staff) return { mode: 'normal', resumesAt };
  const spentUsd = await monthSpendUsd(deps.service, deps.log, deps.userId, now);
  const mode = budgetModeFor(spentUsd, deps.limits);
  if (mode !== 'normal') deps.log.info('ai.budget_mode', { mode });
  return { mode, resumesAt };
}

/** Throws the neutral `rate_limited` answer of a resting optional AI feature. */
export function assertAiAvailable(budget: AiBudget): void {
  if (budget.mode !== 'resting') return;
  throw new ApiProblem('rate_limited', 'LangQuest’s AI is resting on this account until next month. Everything else works as usual.', {
    reason: 'ai_monthly_rest',
    resumesAt: budget.resumesAt,
  });
}

/** The economy route: variety-scoped calls and evaluations (dialects: a stronger, dearer model) take the global route. */
export function economise(profiles: ModelProfileRegistry): void {
  for (const p of profiles.list()) {
    if (ECONOMY_TASKS.has(p.task) && p.targetVariety !== null) profiles.remove(p.task, p.targetVariety, p.sourceLanguage);
  }
}

/** Tests: forget the cached spends. */
export const resetAiBudgetCache = (): void => spendCache.clear();
