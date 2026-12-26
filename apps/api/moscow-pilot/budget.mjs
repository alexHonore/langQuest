// Only the private service binding can authorize a paid attempt. The token
// travels in memory to the verifier and never into storage or AI prompts.
export function identity(request, env) {
  const bearer = request.headers.get('authorization');
  return {
    token: bearer?.match(/^Bearer (\S+)$/i)?.[1] ?? '',
    installation: request.headers.get('x-installation-id') ?? '',
    preview: !bearer && !!env.PILOT_ORIGIN && request.headers.get('origin') === env.PILOT_ORIGIN,
  };
}

export class Refused extends Error {
  constructor(status, details) {
    super('budget');
    this.status = status;
    this.details = details;
  }
  response(headers) {
    return Response.json(
      {
        ok: false,
        error: {
          code: this.status === 429 ? 'rate_limited' : 'unavailable',
          details: this.details,
        },
      },
      { status: this.status, headers },
    );
  }
}

// The allowance all learners share used to be taken first, so a request with
// no valid sign-in used a place before it was refused: a few dozen of them
// stopped the conversations of every learner until the next day. Now a place
// is only taken by a caller who is verified and charged. The first look
// keeps a learner from being charged for an attempt the allowance refuses.
// Returns false when the shared allowance is spent.
export async function admit(env, actor, gate, kind, task, units, route) {
  if (!actor?.token && !actor?.preview) throw new Refused(401);
  const place = 'https://internal' + kind;
  if (!(await gate.fetch(place + '?peek')).ok) return false;
  await reserve(env, actor, task, units, route);
  return (await gate.fetch(place)).ok;
}

// `route` names who is asked when a task can go to more than one provider or
// model ('openrouter' for a reply asked of OpenRouter, 'live' for a voice
// asked of the lighter voice model): the API prices and records the attempt
// by it. Left out, and on an API that does not know the value yet, the task
// is priced as it always was.
export async function reserve(env, actor, task, units, route) {
  if (!actor?.token && !actor?.preview) throw new Refused(401);
  const serial = env.QUOTA.get(env.QUOTA.idFromName('monthly-reservations'));
  const result = await serial.fetch('https://internal/reserve', {
    method: 'POST',
    body: JSON.stringify({ ...actor, task, units, route }),
  });
  if (result.status !== 204) {
    const denial = await result.json().catch(() => ({}));
    throw new Refused(
      [401, 403, 429].includes(result.status) ? result.status : 503,
      denial.details,
    );
  }
}
