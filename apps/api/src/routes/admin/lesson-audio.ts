import {
  StudioAudioSelectionSchema,
  StudioAudioStartSchema,
  StudioAudioActionSchema,
} from '@langquest/contracts';
import { type DefineRoute, AI_TIMEOUT_MS } from '../../app';
import { problem, respondOk } from '../../http/envelope';
import { parseBody } from '../../http/validate';
import { library, estimateAudio } from '../../services/studio-audio-plan';
import { currentRun, startRun, advance } from '../../services/studio-audio-run';

export function registerStudioAudio(define: DefineRoute): void {
  define('adminCourseAudio', { role: 'admin' }, async (c) => {
    const s = c.get('services')!;
    const { principal } = s.requireUser();
    const canGenerate = principal.roles.some((role) => role === 'super_admin');
    const { run } = await currentRun(s);
    return respondOk(c, { courses: library.tracks, canGenerate, job: run?.job ?? null });
  });
  define(
    'adminCourseAudioEstimate',
    { role: 'admin', timeoutMs: AI_TIMEOUT_MS, idempotent: false },
    async (c) => {
      const selection = await parseBody(c, StudioAudioSelectionSchema);
      const { estimate } = await estimateAudio(c.get('services')!, selection);
      return respondOk(c, estimate);
    },
  );
  define(
    'adminCourseAudioStart',
    { role: 'admin', timeoutMs: AI_TIMEOUT_MS, idempotent: false },
    async (c) => {
      const s = c.get('services')!;
      const { principal } = s.requireUser();
      if (!principal.roles.includes('super_admin'))
        throw problem.forbidden('Only a super admin can start generation.');
      const { selection, digest } = await parseBody(c, StudioAudioStartSchema);
      return respondOk(c, { job: await startRun(s, selection, digest) });
    },
  );
  define(
    'adminCourseAudioAction',
    { role: 'admin', timeoutMs: AI_TIMEOUT_MS, idempotent: false },
    async (c) => {
      const s = c.get('services')!;
      const { principal } = s.requireUser();
      if (!principal.roles.includes('super_admin'))
        throw problem.forbidden('Only a super admin can manage generation.');
      const action = await parseBody(c, StudioAudioActionSchema);
      return respondOk(c, { job: await advance(s, action) });
    },
  );
}
