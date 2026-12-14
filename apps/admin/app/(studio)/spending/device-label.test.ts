import { describe, it, expect } from 'vitest';
import { deviceLabel, deviceLabels } from './device-label';

describe('device display names', () => {
  it('uses a stable three-word name and two digits without exposing the device key', () => {
    const id = 'b'.repeat(32);
    const name = deviceLabel(id);
    expect(name).toMatch(/^[A-Z][a-z]+ [A-Z][a-z]+ [A-Z][a-z]+ [0-9]{2}$/);
    expect(name).not.toContain(id);
    expect(deviceLabels([{ id: '0'.repeat(32) }, { id }]).get(id)).toEqual(name);
  });

  it('disambiguates collisions including keys with a shared prefix, independent of sorting', () => {
    const seen = new Map<string, string>();
    for (let i = 0; i < 10000; i++) {
      const id = i.toString(16).padStart(32, '0');
      const label = deviceLabel(id);
      const other = seen.get(label);
      if (other) {
        const names = deviceLabels([{ id }, { id: other }]);
        expect(names.get(id)).not.toEqual(names.get(other));
        expect(deviceLabels([{ id: other }, { id }]).get(id)).toEqual(names.get(id));
        return;
      }
      seen.set(label, id);
    }
    throw Error('Expected a collision in the fixture range');
  });
});
