import {
  AiTaskNameSchema,
  MODEL_TASK_USE,
  ModelProfileSchema,
  type ModelProfile,
} from '@langquest/contracts';
import type { DbClient } from './client';
import type { Insert, Row } from './types';
import { unwrap, unwrapMaybe } from './errors';
import { ProfileConflictError } from './repositories/ai-profiles';

type ProfileRow = Row<'ai_model_profiles'>;

/** Map an `ai_model_profiles` row onto the contracts `ModelProfile`; invalid rows are skipped (logged). */
export function rowToModelProfile(row: Row<'ai_model_profiles'>): ModelProfile | null {
  const parsed = ModelProfileSchema.safeParse({
    id: row.id,
    task: row.task,
    targetVariety: row.target_variety_id,
    sourceLanguage: row.source_language_code,
    provider: row.provider,
    primaryModel: row.primary_model,
    fallbackModels: row.fallback_models,
    params: row.params ?? {},
    latencyClass: row.latency_class,
    enabled: row.enabled,
    version: row.version,
    benchmarkStatus: row.benchmark_status,
    dailyBudgetUsd: row.daily_budget_usd,
    updatedAt: row.updated_at,
  });
  return parsed.success ? parsed.data : null;
}

/**
 * The unique key is (task, variety, source). For dual-use tasks keep a separate,
 * versioned config inside the existing JSON column. The top-level model, approval,
 * enabled flag and version continue to belong exclusively to learner routing.
 * Keep the DB id so job spend can reference the real FK.
 */
export function developmentProfile(row: ProfileRow): ProfileRow | null {
  const task = AiTaskNameSchema.safeParse(row.task);
  if (!task.success) return null;
  if (MODEL_TASK_USE[task.data] === 'development') return row;
  if (MODEL_TASK_USE[task.data] !== 'both') return null;
  const metadata = row.capabilities;
  if (!metadata || typeof metadata !== 'object' || Array.isArray(metadata)) return null;
  const result = ModelProfileSchema.safeParse(metadata.studioDevelopment);
  if (!result.success) return null;
  const p = result.data;
  if (
    p.id !== row.id ||
    p.task !== row.task ||
    p.targetVariety !== row.target_variety_id ||
    p.sourceLanguage !== row.source_language_code
  )
    return null;
  return {
    ...row,
    primary_model: p.primaryModel,
    fallback_models: p.fallbackModels,
    provider: p.provider,
    params: p.params as ProfileRow['params'],
    latency_class: p.latencyClass,
    enabled: p.enabled,
    version: p.version,
    benchmark_status: p.benchmarkStatus,
    daily_budget_usd: p.dailyBudgetUsd,
    updated_at: p.updatedAt,
  };
}

export function developmentRows(rows: ProfileRow[]): ProfileRow[] {
  return rows.map(developmentProfile).filter((row): row is ProfileRow => row !== null);
}

export async function saveDevelopmentProfile(
  db: DbClient,
  raw: ProfileRow | undefined,
  input: Insert<'ai_model_profiles'>,
  defaults: ModelProfile,
): Promise<ProfileRow> {
  if (MODEL_TASK_USE[AiTaskNameSchema.parse(input.task)] !== 'both' || defaults.task !== input.task)
    throw new Error('Invalid shared task');
  const previous = raw && developmentProfile(raw);
  const id = raw?.id ?? crypto.randomUUID();
  const next = ModelProfileSchema.parse({
    id,
    task: input.task,
    targetVariety: input.target_variety_id,
    sourceLanguage: input.source_language_code,
    primaryModel: input.primary_model,
    fallbackModels: input.fallback_models,
    provider: input.provider,
    params: input.params,
    latencyClass: input.latency_class,
    enabled: input.enabled,
    version: (previous?.version ?? 0) + 1,
    benchmarkStatus: input.benchmark_status,
    dailyBudgetUsd: input.daily_budget_usd,
    updatedAt: new Date().toISOString(),
  });
  const metadata = raw?.capabilities ?? {};
  if (typeof metadata !== 'object' || Array.isArray(metadata))
    throw new Error('Invalid profile metadata');
  const capabilities = { ...metadata, studioDevelopment: next } as ProfileRow['capabilities'];
  let saved: ProfileRow | null;
  if (raw) {
    // Compare the independent creation version atomically. A simultaneous learner
    // save updates different columns and cannot clear this configuration.
    const update = db.from('ai_model_profiles').update({ capabilities }).eq('id', id);
    const guarded = previous
      ? update.eq('capabilities->studioDevelopment->>version', String(previous.version))
      : update.is('capabilities->studioDevelopment', null);
    saved = unwrapMaybe(await guarded.select('*').maybeSingle(), 'models.updateDevelopment');
  } else {
    // No learner override existed. The container must never enable one.
    saved = unwrap(
      await db
        .from('ai_model_profiles')
        .insert({
          id,
          task: input.task,
          target_variety_id: next.targetVariety,
          source_language_code: next.sourceLanguage,
          provider: defaults.provider,
          primary_model: defaults.primaryModel,
          fallback_models: defaults.fallbackModels,
          latency_class: defaults.latencyClass,
          params: defaults.params as ProfileRow['params'],
          enabled: false,
          version: 0,
          capabilities,
        })
        .select('*')
        .single(),
      'models.insertDevelopment',
    );
  }
  const projected = saved && developmentProfile(saved);
  if (!projected) throw new ProfileConflictError('Development profile changed');
  return projected;
}
