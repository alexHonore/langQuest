import { z } from 'zod';

// USD, UTC calendar months. Null means there is no limit at this scope.
// A zero ceiling explicitly pauses new paid requests.
const amount = z.number().min(0).max(1_000_000).multipleOf(0.01);
const deviceKey = z.string().regex(/^[0-9a-f]{32}$/);
export const SpendRuleSchema = z
  .strictObject({
    capUsd: amount.nullable(),
    maxRequests: z.number().int().min(0).max(1000000000).nullish(),
    alertUsd: amount.positive().nullable(),
  })
  .refine(
    (r) => r.alertUsd === null || r.capUsd === null || r.capUsd === 0 || r.alertUsd <= r.capUsd,
    'Alert exceeds cap',
  );
export type SpendRule = z.infer<typeof SpendRuleSchema>;

export const SpendPolicySchema = z
  .strictObject({
    global: SpendRuleSchema,
    account: SpendRuleSchema,
    device: SpendRuleSchema,
    economyUsd: amount.nullable(),
    users: z.record(z.uuid(), SpendRuleSchema),
    devices: z.record(deviceKey, SpendRuleSchema),
  })
  .refine(
    (p) =>
      p.account.capUsd === null ||
      p.account.capUsd === 0 ||
      p.economyUsd === null ||
      p.economyUsd <= p.account.capUsd,
    'Economy threshold exceeds account cap',
  );
export type SpendPolicy = z.infer<typeof SpendPolicySchema>;

export const SpendingUpdateSchema = z.strictObject({
  revision: z.uuid().nullable(),
  policy: SpendPolicySchema,
});
export type SpendingUpdate = z.infer<typeof SpendingUpdateSchema>;

const totals = z.object({
  usd: z.number().nonnegative(),
  requests: z.number().int().nonnegative(),
  unpriced: z.number().int().nonnegative(),
});
export const DeviceAccessUpdateSchema = z.strictObject({
  blocked: z.boolean(),
  revision: z.uuid().nullable(),
});
export const DeviceAccessSavedSchema = z.object({ blocked: z.boolean(), revision: z.uuid() });
export const DeviceIdSchema = deviceKey;
const day = totals.extend({ date: z.iso.date() });
export const SpendingReportSchema = SpendingUpdateSchema.extend({
  month: z.string().regex(/^\d{4}-\d{2}$/),
  canEdit: z.boolean(),
  totals,
  days: z.array(day).default([]),
  users: z.array(totals.extend({ id: z.uuid(), name: z.string().nullable(), staff: z.boolean() })),
  devices: z.array(
    totals.extend({
      id: deviceKey,
      platform: z.string(),
      blocked: z.boolean().default(false),
      accessRevision: z.uuid().nullable().default(null),
      lastRequestAt: z.string().nullable().default(null),
      days: z.array(day).default([]),
      models: z.array(totals.extend({ model: z.string() })).default([]),
      accounts: z.array(totals.extend({ id: z.uuid() })),
    }),
  ),
  unassigned: totals,
});
export type SpendingReport = z.infer<typeof SpendingReportSchema>;
export const SpendingSavedSchema = z.object({ revision: z.uuid() });
export function hasUsageLimit(rule: SpendRule | null | undefined): rule is SpendRule {
  return rule?.maxRequests != null || rule?.capUsd != null;
}
export function spendStatus(usd: number, rule: SpendRule, requests = 0): 'paused' | 'alert' | 'ok' {
  if (
    (rule.maxRequests != null && requests >= rule.maxRequests) ||
    (rule.capUsd !== null && usd >= rule.capUsd)
  )
    return 'paused';
  return rule.alertUsd !== null && usd >= rule.alertUsd ? 'alert' : 'ok';
}
