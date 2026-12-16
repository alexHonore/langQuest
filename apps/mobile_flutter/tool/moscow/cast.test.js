import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import test from 'node:test';
import { Group, MeshBasicMaterial } from 'three';
import { person } from './cast.js';
import { disposeGeometry } from './shapes.js';

const legacy = { skin: 2, hair: 0, color: 0, jacket: 0, hat: 0, glasses: false };
const original = { ...legacy, sex: 'neutral', outfit: 'hoodie', pants: 0, backpack: true };

function model(look, id = 0) {
  const root = new Group();
  const material = new MeshBasicMaterial();
  const shadow = new MeshBasicMaterial();
  const actor = person(root, material, shadow, id, look);
  actor.pose([0, 0, Math.PI, 0.5], 0.2);
  root.updateMatrixWorld();
  const hash = createHash('sha256');
  let meshes = 0;
  actor.frame.traverse((part) => {
    if (!part.isMesh || part.material === shadow) return;
    meshes++;
    hash.update(JSON.stringify(part.matrixWorld.elements));
    for (const key of ['position', 'color']) {
      const data = part.geometry.getAttribute(key).array;
      assert.ok(data.every(Number.isFinite));
      hash.update(data);
    }
  });
  disposeGeometry(actor.frame);
  assert.equal(root.children.length, 0);
  material.dispose();
  shadow.dispose();
  return { meshes, shape: hash.digest('hex') };
}

test('old avatars keep their look and accessories change the player only', () => {
  assert.deepEqual(model(legacy), model(original));
  for (const edit of [{ pants: 2 }, { backpack: false }, { hat: 4 }, { glasses: true }]) {
    const changed = { ...original, ...edit };
    assert.notEqual(model(changed).shape, model(original).shape);
    assert.deepEqual(model(changed, 1), model(original, 1));
  }
});

test('every sex, haircut and outfit combination produces a distinct mesh without adding draw calls', () => {
  const shapes = new Set();
  const budget = model(original).meshes;
  for (const sex of ['neutral', 'female', 'male']) {
    for (const outfit of [
      'hoodie',
      'varsity',
      'coat',
      'suit',
      'polo',
      'overshirt',
      'puffer',
      'knit',
      'moto',
      'cardigan',
    ]) {
      for (let hair = 0; hair < 16; hair++) {
        const avatar = model({ ...original, sex, outfit, hair, hasHat: false });
        assert.equal(avatar.meshes, budget);
        assert.ok(!shapes.has(avatar.shape), [sex, outfit, hair].join(' '));
        shapes.add(avatar.shape);
      }
    }
  }
});

test('legacy bare heads and the new black hat are independent', () => {
  const bare = model({ ...legacy, hat: 4 });
  assert.deepEqual(model({ ...original, hasHat: false }), bare);
  assert.notEqual(model({ ...original, hasHat: true, hat: 4 }).shape, bare.shape);
});

test('each accessory colour reaches only its own visible style', () => {
  const off = { ...original, hasHat: false, backpack: false };
  for (const [key, show] of [
    ['hat', { hasHat: true }],
    ['frames', { glasses: true }],
    ['bag', { backpack: true }],
    ['scarf', { outfit: 'coat' }],
    ['tie', { outfit: 'suit' }],
    ...[3, 4, 11, 13].map((hair) => ['bands', { hair }]),
  ]) {
    assert.deepEqual(model({ ...off, [key]: 7 }), model(off), key);
    const on = { ...off, ...show };
    const tinted = { ...on, [key]: 7 };
    assert.notEqual(model(on).shape, model(tinted).shape, key);
    assert.deepEqual(model(tinted, 1), model(off, 1), key);
  }
});

test('facial hair, trousers and shoes can be combined independently', () => {
  const shapes = new Set();
  for (const facialHair of ['none', 'moustache', 'beard']) {
    for (const bottom of ['jeans', 'cargo', 'joggers', 'skirt']) {
      for (const shoes of ['sneakers', 'boots', 'derby']) {
        const look = { ...original, facialHair, bottom, shoes };
        const avatar = model(look);
        assert.equal(avatar.meshes, 7);
        assert.notEqual(avatar.shape, model({ ...look, shoeColor: 2 }).shape);
        shapes.add(avatar.shape);
      }
    }
  }
  assert.equal(shapes.size, 36);
});
