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

export async function reserve(env, actor, task, units) {
  if (!actor?.token && !actor?.preview) throw new Refused(401);
  const serial = env.QUOTA.get(env.QUOTA.idFromName('monthly-reservations'));
  const result = await serial.fetch('https://internal/reserve', {
    method: 'POST',
    body: JSON.stringify({ ...actor, task, units }),
  });
  if (result.status !== 204) {
    const denial = await result.json().catch(() => ({}));
    throw new Refused(
      [401, 403, 429].includes(result.status) ? result.status : 503,
      denial.details,
    );
  }
}
