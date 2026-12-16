// Named RPC entrypoint. Only a Worker with the service binding can call it.
// Keep the Cloudflare runtime import separate from the ordinary Hono/Node app.
import { WorkerEntrypoint } from 'cloudflare:workers';
import { getApp } from './index';
import { reserveMoscow } from './lib/moscow-budget';
export { default } from './index';

export class MoscowBudget extends WorkerEntrypoint {
  reserve(request) {
    const { shared, verifier } = getApp(this.env);
    return reserveMoscow(shared, verifier, request);
  }
}
