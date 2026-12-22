import assert from 'node:assert/strict';
import test from 'node:test';
import { Box3, Group, MeshBasicMaterial } from 'three';
import { district } from './district.js';

// The district draws its signs and sky on canvases. Node has none, and this
// test only reads geometry, so every drawing call is accepted and ignored.
const ignore = new Proxy(function () {}, {
  get: (_, key) => (key === Symbol.toPrimitive ? () => 0 : ignore),
  set: () => true,
  apply: () => ignore,
});
globalThis.document ??= { createElement: () => ({ width: 0, height: 0, getContext: () => ignore }) };

test('a tree crown is hidden while the camera is inside it, and only then', () => {
  const root = new Group();
  const shadow = new MeshBasicMaterial();
  const area = district(root, new MeshBasicMaterial(), shadow, 2);
  const before = new Set(root.children);
  area.tree(30, 30);
  const trunk = root.children.find((child) => !before.has(child));
  assert.ok(trunk, 'the tree is added to the scene');
  const parts = [];
  trunk.traverse((part) => part.isMesh && part.material !== shadow && parts.push(part));
  const height = (part) => new Box3().setFromBufferAttribute(part.geometry.getAttribute('position')).min.y;
  const crown = parts.filter((part) => height(part) > 2);
  const wood = parts.filter((part) => height(part) <= 2);
  assert.equal(crown.length, 1, 'the leaves are one mesh of their own');
  assert.ok(wood.length > 0, 'the trunk is separate from the leaves');

  const x = trunk.position.x;
  const z = -trunk.position.z;
  const look = (cx, cz) => area.update(x + 8, z + 8, cx, cz, () => false, null, null, false);

  look(x + 1.2, z - 0.8);
  assert.equal(crown[0].visible, false, 'camera inside the crown: leaves hidden');
  assert.ok(wood.every((part) => part.visible), 'the trunk stays');
  assert.equal(trunk.visible, true);

  look(x + 6, z);
  assert.equal(crown[0].visible, true, 'camera away from the tree: leaves back');
});
