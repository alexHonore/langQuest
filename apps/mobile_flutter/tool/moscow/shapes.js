import * as T from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

// Bake model-space transforms and colours once, leaving only a single
// indexed draw per rigid section (for example, one articulated sleeve).
const cube = new T.BoxGeometry();
const sphere = new T.SphereGeometry(1, 12, 9);
const low = new T.IcosahedronGeometry(1, 0);
const bevel = new RoundedBoxGeometry(1, 1, 1, 1, 0.14);
const cache = new Map();
const position = new T.Vector3(),
  normal = new T.Vector3();
const sun = new T.Vector3(0.44, 1, 0.48).normalize();
const yAxis = new T.Vector3(0, 1, 0);

export function group(parent, x = 0, y = 0, z = 0) {
  const g = new T.Group();
  parent.add(g);
  g.position.set(x, y, z);
  return g;
}

export class Shapes {
  constructor(mat) {
    this.mat = mat;
    this.points = [];
    this.normals = [];
    this.colours = [];
    this.indices = [];
    this.node = new T.Object3D();
    this.norm = new T.Matrix3();
    this.tint = new T.Color();
  }
  part(geom, colour, x, y, z, w, h, d, rx = 0, ry = 0, rz = 0) {
    const o = this.node;
    o.position.set(x, y, z);
    o.scale.set(w, h, d);
    if (rx.isQuaternion) o.quaternion.copy(rx);
    else o.rotation.set(rx, ry, rz);
    o.updateMatrix();
    this.norm.getNormalMatrix(o.matrix);
    const tint = this.tint.set(colour);
    const verts = geom.getAttribute('position'),
      n = geom.getAttribute('normal');
    const offset = this.points.length / 3;
    for (let i = 0; i < verts.count; i++) {
      position.fromBufferAttribute(verts, i).applyMatrix4(o.matrix);
      normal.fromBufferAttribute(n, i).applyMatrix3(this.norm).normalize();
      this.points.push(position.x, position.y, position.z);
      this.normals.push(normal.x, normal.y, normal.z);
      // Light occlusion along the bottom of rounded forms.
      const weight = 0.955 + 0.045 * normal.y + 0.03 * normal.dot(sun);
      this.colours.push(weight * tint.r, weight * tint.g, weight * tint.b);
    }
    if (geom.index) {
      for (const i of geom.index.array) this.indices.push(i + offset);
    } else for (let i = 0; i < verts.count; i++) this.indices.push(i + offset);
  }
  box(c, ...args) {
    this.part(cube, c, ...args);
  }
  round(c, ...args) {
    this.part(bevel, c, ...args);
  }
  oval(c, ...args) {
    this.part(sphere, c, ...args);
  }
  facet(c, ...args) {
    this.part(low, c, ...args);
  }
  tube(c, x, y, z, top, bottom, height, sides = 12, rx = 0, ry = 0, rz = 0) {
    const ratio = Math.round((100 * top) / bottom) / 100;
    const key = ratio + 'c' + sides;
    if (!cache.has(key)) cache.set(key, new T.CylinderGeometry(ratio, 1, 1, sides));
    this.part(cache.get(key), c, x, y, z, bottom, height, bottom, rx, ry, rz);
  }
  rod(c, a, b, r, sides = 7) {
    const v = new T.Vector3(...b).sub(new T.Vector3(...a)),
      len = v.length();
    const rot = new T.Quaternion().setFromUnitVectors(yAxis, v.normalize());
    this.tube(c, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2, r, r, len, sides, rot);
  }
  ring(c, x, y, z, rx, ry, thickness, tilt = 0) {
    const t = Math.round((thickness / rx) * 100) / 100;
    if (!cache.has(t)) cache.set(t, new T.TorusGeometry(1, t, 5, 18));
    this.part(cache.get(t), c, x, y, z, rx, ry, rx, tilt);
  }
  // Curved, tapered strip for lips and teeth on the convex face.
  arc(col, half, y, curve, z, thick) {
    const tint = this.tint.set(col),
      start = this.points.length / 3;
    for (let i = 0; i <= 12; i++) {
      const t = i / 6 - 1;
      for (const side of [-1, 1]) {
        this.points.push(
          half * t,
          y + curve * t * t + side * thick * (1 - 0.91 * t * t),
          z - 0.021 * t * t,
        );
        this.normals.push(t * 0.36, 0, 0.98);
        this.colours.push(tint.r, tint.g, tint.b);
      }
      const index = start + 2 * i;
      if (i) this.indices.push(index - 2, index, index - 1, index - 1, index, index + 1);
    }
  }
  create(parent, cast = true) {
    const geo = new T.BufferGeometry();
    for (const [attr, src] of [
      ['position', this.points],
      ['normal', this.normals],
      ['color', this.colours],
    ])
      geo.setAttribute(attr, new T.Float32BufferAttribute(src, 3));
    geo.setIndex(this.indices);
    const mesh = new T.Mesh(geo, this.mat);
    mesh.castShadow = cast;
    mesh.receiveShadow = true;
    parent.add(mesh);
    return mesh;
  }
}

// Signs are painted in the letters the learner reads Russian in: the choice
// made for the course in the app, sent by Dart with the scene. The table and
// the rules are those of lib/features/games/moscow/script.dart.
const cyrillic = 'абвгдеёжзийклмнопрстуфхцчшщъыьэюя';
const latin =
  'a b v g d e yo zh z i y k l m n o p r s t u f kh ts ch sh shch  y  e yu ya'.split(' ');
let latinSigns = false;
export function writeSigns(inLatin) {
  latinSigns = !!inLatin;
}
export function toLatin(text) {
  const chars = [...text];
  const at = (c) => (c ? cyrillic.indexOf(c.toLowerCase()) : -1);
  const upper = (c) => at(c) >= 0 && c !== c.toLowerCase();
  let out = '';
  chars.forEach((c, i) => {
    const n = at(c);
    if (n < 0) {
      out += c;
      return;
    }
    const before = i ? chars[i - 1].toLowerCase() : '';
    let l = latin[n];
    // « е » is heard « ye » at the start of a word and after a vowel.
    if (cyrillic[n] === 'е' && (at(before) < 0 || 'аеёиоуыэюяъь'.includes(before))) l = 'ye';
    if (!upper(c) || !l) {
      out += l;
      return;
    }
    const next = chars[i + 1];
    const shout = upper(next) || (at(next) < 0 && i > 0 && upper(chars[i - 1]));
    out += shout ? l.toUpperCase() : l[0].toUpperCase() + l.slice(1);
  });
  return out;
}
export function sign(text) {
  return latinSigns ? toLatin(text) : text;
}
export function canvasMap(width, height, draw) {
  const c = document.createElement('canvas');
  c.width = width;
  c.height = height;
  draw(c.getContext('2d'), width, height);
  const map = new T.CanvasTexture(c);
  map.colorSpace = T.SRGBColorSpace;
  return map;
}
export function makeShadow() {
  const map = canvasMap(128, 128, (c) => {
    const g = c.createRadialGradient(64, 64, 0, 64, 64, 64);
    g.addColorStop(0, '#33102baa');
    g.addColorStop(0.6, '#461b364a');
    g.addColorStop(1, '#48173800');
    c.fillStyle = g;
    c.fillRect(0, 0, 128, 128);
  });
  return new T.MeshBasicMaterial({ map, transparent: true, depthWrite: false });
}
export function shade(parent, mat, x, z, w, d) {
  const s = new T.Mesh(new T.PlaneGeometry(w, d), mat);
  s.rotation.x = -Math.PI / 2;
  s.position.set(x, 0.012, z);
  parent.add(s);
  return s;
}
export function disposeGeometry(obj) {
  obj.traverse((child) => child.geometry?.dispose());
  obj.removeFromParent();
}
