import { z } from 'zod';

export const StudioAudioPartSchema = z.enum(['narration', 'questions', 'dialogue']);
export type StudioAudioPart = z.infer<typeof StudioAudioPartSchema>;
const source = z.enum(['en', 'fr']);
export const StudioAudioCourseSchema = z.object({
  id: z.string(),
  names: z.object({ en: z.string(), fr: z.string() }),
  sources: z.array(source),
  lessons: z.array(
    z.object({
      id: z.string(),
      chapter: z.number(),
      number: z.number(),
      en: z.string(),
      fr: z.string(),
    }),
  ),
});
export type StudioAudioCourse = z.infer<typeof StudioAudioCourseSchema>;
export const StudioAudioSelectionSchema = z.strictObject({
  courses: z.array(z.string().min(1).max(80)).min(1).max(50),
  lessons: z.array(z.string().min(1).max(220)).max(1500),
  sources: z.array(source).max(2),
  parts: z.array(StudioAudioPartSchema).min(1).max(3),
  mode: z.enum(['missing', 'regenerate']),
  limit: z.number().int().positive().max(100000).nullable(),
});
export type StudioAudioSelection = z.infer<typeof StudioAudioSelectionSchema>;
const total = z.number().int().nonnegative();
const usd = z.number().nonnegative();
export const StudioAudioEstimateSchema = z.object({
  digest: z.string().length(64),
  model: z.string(),
  lessons: total,
  unique: total,
  existing: total,
  duplicates: total,
  clips: total,
  characters: total,
  estimateUsd: usd,
  remainingUsd: usd.nullable(),
  remainingCalls: total.nullable(),
  counts: z.object({ narration: total, questions: total, dialogue: total }),
  examples: z.array(z.string()),
});
export type StudioAudioEstimate = z.infer<typeof StudioAudioEstimateSchema>;
export const StudioAudioStartSchema = z.strictObject({
  selection: StudioAudioSelectionSchema,
  digest: z.string().regex(/^[a-f0-9]{64}$/),
  confirmed: z.literal(true),
});
export const StudioAudioActionSchema = z.strictObject({
  id: z.string().uuid(),
  revision: total,
  action: z.enum(['generate', 'review', 'publish', 'discard']),
});
export type StudioAudioAction = z.infer<typeof StudioAudioActionSchema>;
export const StudioAudioJobSchema = z.object({
  id: z.string().uuid(),
  revision: total,
  startedAt: z.string(),
  phase: z.enum(['generating', 'review', 'published', 'discarded']),
  selection: StudioAudioSelectionSchema,
  estimate: StudioAudioEstimateSchema,
  done: total,
  spentUsd: usd,
  failed: total,
  skipped: total,
  latestError: z.string().nullable(),
  samples: z.array(
    z.object({ text: z.string(), url: z.string().url(), part: StudioAudioPartSchema }),
  ),
});
export type StudioAudioJob = z.infer<typeof StudioAudioJobSchema>;
export const StudioAudioStateSchema = z.object({ job: StudioAudioJobSchema.nullable() });
export const StudioAudioCatalogSchema = z.object({
  courses: z.array(StudioAudioCourseSchema),
  canGenerate: z.boolean(),
  job: StudioAudioJobSchema.nullable(),
});
export type StudioAudioCatalog = z.infer<typeof StudioAudioCatalogSchema>;

// Internal format shared by the offline lesson exporter and the Worker.
export type Narrator = 'en' | 'fr';
export interface StudioCatalogFile {
  tracks: StudioAudioCourse[];
  blocks: Record<string, string>;
  cast: Record<string, { voice: string; instructions: string; label: string }>;
}
export type StudioTrackBlock = {
  variety: string;
  chapters: string;
  voices: string;
  narration: Partial<Record<Narrator, string>>;
  mix: Partial<Record<Narrator, string[]>>;
  lines: Array<{
    prompts: Partial<Record<Narrator, { questions: string[]; narration: string[] }>>;
    dialogue: Array<[string, string, string, boolean]>;
  }>;
};
