import * as T from 'three';
import { buildApartment, entrance } from './apartment.js';
import { district } from './district.js';
import { group, canvasMap, Shapes, disposeGeometry, writeSigns } from './shapes.js';
import { historic, riverside, panel, fitting } from './landmarks.js';
import { badge } from './pins.js';
const navy = 0x213053,
  cream = 0xffedbf,
  red = 0xd53635,
  gold = 0xffbc27,
  wood = 0xa84a26,
  green = 0x0b7868,
  blue = 0x3063c7,
  pi = Math.PI;
const venue = [
  'ИСКРА',
  'КАФЕ',
  'КНИГИ',
  'АТЕЛЬЕ',
  'ПЛАНЕТАРИЙ',
  'ВОКЗАЛ',
  'МАСТЕРСКАЯ',
  'СПОРТ',
  'ТЕПЛОХОД',
];
const accent = [red, green, wood, 0xb74c67, navy, 0x257879, 0xca4054, blue, 0x25798e];
export function badgeOn(player, kind) {
  const tex = canvasMap(192, 192, (c) => {
    c.scale(1.92, 1.92);
    badge(c, kind);
  });
  const m = new T.MeshBasicMaterial({ map: tex, alphaTest: 0.25 }),
    pl = new T.Mesh(new T.PlaneGeometry(0.233, 0.233), m);
  pl.position.set(0, 1.01, -0.393);
  pl.rotation.y = pi;
  player.frame.children[0].add(pl);
  return m;
}
function clock(s, x, y, z, r) {
  s.oval(cream, x, y, z, r, r, 0.16);
  s.ring(navy, x, y, z, r, r, 0.05);
  for (let i = 0; i < 12; i++)
    s.oval(
      wood,
      x + 0.8 * r * Math.sin((i * pi) / 6),
      y + 0.8 * r * Math.cos((i * pi) / 6),
      z + 0.16,
      0.04,
      0.05,
      0.045,
    );
  s.rod(navy, [x, y, z + 0.2], [x - r * 0.41, y + r * 0.21, z + 0.2], 0.044);
  s.rod(navy, [x, y, z + 0.2], [x + r * 0.1, y + r * 0.74, z + 0.2], 0.042);
}
function shopfront(scene, s, x, z, color, title) {
  s.box(color, x, 1.986, z, 4.86, 4, 1.4);
  s.box(cream, x, 3.98, z, 5.12, 0.19, 1.62);
  s.box(navy, x, 1.36, z + 0.73, 1.2, 2.72, 0.06);
  for (const d of [-1, 1]) {
    s.box(cream, x + d * 1.463, 1.43, z + 0.763, 1.46, 1.66, 0.12);
    s.box(0x5797c1, x + d * 1.463, 1.5, z + 0.863, 1.24, 1.386, 0.09);
    s.box(cream, x + d * 1.463, 1.52, z + 0.919, 0.083, 1.48, 0.062);
  }
  for (let j = -6; j <= 6; j++)
    s.box(j % 2 ? cream : color, x + j * 0.38, 2.65, z + 1.023, 0.38, 0.138, 0.85, 0.3);
  panel(scene, x, 3.36, z + 0.793, 4.1, 0.65, title, '#243359', '#fff6bb');
}
function landmarks(scene, m, z, decor) {
  const s = new Shapes(m);
  if (z === 3) {
    shopfront(scene, s, -5.02, -10, 0xc76642, 'ГАРАЖ');
    shopfront(scene, s, 0, -10, 0x378694, 'АТЕЛЬЕ');
    shopfront(scene, s, 5.02, -10, 0xe89c62, 'ПОЛИКЛИНИКА');
    s.box(red, 5, 4.68, -10, 0.41, 1.35, 0.32);
    s.box(red, 5, 4.68, -10, 1.35, 0.41, 0.32);
    s.round(blue, -4.2, 0.72, -8.08, 2.47, 1.21, 1.4);
    s.round(cream, -4.2, 1.476, -8.08, 2.38, 0.689, 1.33);
    for (let d of [-1, 1]) {
      s.oval(navy, -4.2 + 0.77 * d, 0.376, -7.46, 0.359, 0.359, 0.19);
      s.box(navy, -4.2 + 0.571 * d, 1.48, -7.385, 1, 0.472, 0.066);
    }
  }
  if (z === 5) {
    s.box(0xe39459, 0, 3.38, -11, 8.5, 6.76, 2);
    s.box(cream, 0, 6.66, -11, 8.84, 0.29, 2.43);
    for (let j = -3; j <= 3; j++) {
      s.box(navy, j * 1.1, 1.54, -9.953, 0.94, 3.02, 0.121);
      s.box(0x69a8ad, j * 1.1, 1.8, -9.863, 0.788, 2.02, 0.061);
    }
    for (let x of [-4.1, -1.6, 1.6, 4.1]) s.tube(cream, x, 3.31, -9.72, 0.191, 0.26, 6.48);
    for (let j = -1; j <= 1; j++) {
      s.box(navy, j * 2.3, 5.15, -9.97, 1.56, 2.31, 0.12);
      s.oval(navy, j * 2.3, 6.1, -9.97, 0.78, 0.78, 0.15);
    }
    s.tube(0x116959, 0, 7.03, -11, 0.44, 3.446, 1.1, 16);
    s.rod(gold, [0, 7.4, -11], [0, 9.6, -11], 0.084);
    clock(s, 0, 5.47, -9.6, 1.047);
    panel(scene, 0, 3.53, -9.459, 3.16, 0.68, 'ВОКЗАЛ', '#075853', '#ffeaba');
    for (const d of [-1, 1]) {
      s.round(red, d * 5.66, 1.36, -12, 2.65, 2.52, 8.87);
      s.round(cream, d * 5.66, 2.8, -12, 2.7, 0.48, 9);
      s.round(navy, d * 5.66, 1.774, -7.537, 2.34, 1.12, 0.128);
      for (const a of [-1, 1]) s.oval(gold, d * 5.66 + 0.87 * a, 0.814, -7.51, 0.164, 0.148, 0.113);
      for (let k = 0; k < 10; k++) s.box(wood, 5.68 * d, 0.041, -0.9 - k * 0.7, 1.98, 0.07, 0.21);
      for (let k of [-0.78, 0.78]) s.box(navy, 5.68 * d + k, 0.091, -4.5, 0.087, 0.108, 7.4);
    }
  }
  if (z === 6) {
    for (let i = -2; i <= 2; i++) {
      const x = i * 3.1,
        y = i % 2 ? 2.78 : 3.8,
        c = [blue, red, 0x168463, wood, red][i + 2];
      s.box(0xe19856, x, y / 2, -10, 3.2, y, 2);
      for (let k = -2; k <= 2; k++)
        s.box(k % 2 ? cream : c, x + k * 0.53, 1.45, -8.973, 0.532, 2.78, 0.134);
      s.box(cream, x, 0.661, -8.63, 2.66, 1.28, 0.77);
      for (let k = -1; k <= 1; k++) {
        s.oval(c, x + k * 0.648, 1.623, -8.592, 0.246, 0.33, 0.22);
        s.tube(gold, x + k * 0.648, 1.985, -8.592, 0.155, 0.102, 0.21);
      }
      s.tube(c, x, y + 1.16, -10, 0.078, 2.226, 2.44, 4, 0, pi / 4);
      s.oval(gold, x, y + 2.4, -10, 0.15, 0.16, 0.15);
    }
    panel(scene, 0, 3.328, -8.9, 2.891, 0.732, 'ЯРМАРКА', '#bc3134', '#fff3d4');
    for (let i = 0; i < decor % 24; i++)
      s.box(
        [red, gold, green, blue][i % 4],
        ((i % 8) - 3.5) * 0.263,
        0.388 + Math.floor(i / 8) * 0.256,
        -8.223,
        0.247,
        0.247,
        0.059,
      );
  }
  if (z === 7) {
    s.box(0x329568, 0, 0.023, 0, 11, 0.035, 14);
    for (const k of [1, 1.13]) s.ring(cream, 0, 0.063, 0, 4.15 * k, 5.47 * k, 0.032, pi / 2);
    for (let j = 0; j < 5; j++)
      s.box(j % 2 ? 0x4b78b2 : 0x2c4e8b, 0, 0.323 + 0.597 * j, -8.78 - j * 0.614, 12, 0.64, 2);
    for (let j = -6; j <= 6; j++)
      for (let a = 0; a < 4; a++)
        s.round(
          (a + j) % 2 ? red : cream,
          j * 0.787,
          0.636 + 0.597 * a,
          -8.31 - a * 0.614,
          0.584,
          0.238,
          0.492,
        );
    panel(scene, 0, 4, -10.12, 5.41, 1.476, 'СОКОЛЬНИКИ', '#103272', '#ffdf76');
    for (let x of [-2.68, 2.68]) s.rod(navy, [x, 1, -10.29], [x, 4.9, -10.29], 0.09);
    s.box(0xff9a47, -5.32, 2.687, -8.3, 2.77, 5.374, 0.5);
    for (let j = 0; j < 28; j++)
      s.facet(
        [red, green, cream][j % 3],
        -6.5 + ((j * 133) % 241) / 100,
        0.54 + j * 0.161,
        -7.98,
        0.148,
        0.102,
        0.092,
      );
    for (let x of [-1.644, 1.644]) s.rod(cream, [x, 0, -6.95], [x, 2.21, -6.95], 0.072);
    s.rod(cream, [-1.644, 2.21, -6.95], [1.644, 2.21, -6.95], 0.072);
  }
  s.create(scene);
}
function interior(scene, mat, shadow, z) {
  const roof = new Shapes(mat);
  roof.box(0xffd29b, 0, 4.86, 2, 19, 0.25, 20);
  for (let k = -2; k < 6; k++) roof.box(0x6d453f, 0, 4.65, k * 1.8, 15, 0.21, 0.16);
  roof.box(0xb26a43, 0, -0.18, 5, 17, 0.15, 18);
  roof.create(scene, false);
  if (z === 3) {
    fitting(scene, mat, shadow);
    return;
  }
  const s = new Shapes(mat),
    c = accent[z];
  s.box(0xba7142, 0, -0.081, 2, 13, 0.16, 13);
  s.box(c, 0, 2, -2.42, 12, 6, 0.235);
  for (let d of [-1, 1]) s.box(c, d * 4, 2, 2, 0.22, 5, 10);
  for (let i = -4; i <= 4; i++) {
    s.box(0x763821, 0, 0.051 + i * 0.102, -2.19, 9, 0.073, 0.23);
    s.box(0x904224, 0, 0.002, i * 1.139, 10, 0.01, 0.02);
  }
  s.round(wood, 0, 0.4, 0.87, 6, 0.81, 0.574);
  s.round(cream, 0, 0.863, 0.884, 6.18, 0.14, 0.68);
  panel(scene, 0, 3.15, -2.24, 3.885, 0.82, venue[z], '#221e46', '#ffe994');
  for (let d of [-1, 1]) {
    s.box(wood, d * 1.868, 1.92, -2.154, 1.387, 2.23, 0.284);
    for (let y of [1.01, 1.66, 2.31]) {
      s.box(cream, d * 1.868, y, -1.962, 1.455, 0.074, 0.49);
      for (let j = -2; j <= 2; j++) {
        const x = d * 1.868 + 0.25 * j,
          a = [0x68b5ce, red, gold, 0x7bcc9d, 0xf4a98e][(j + 2 + z) % 5];
        if (z === 2 || z === 5) s.box(a, x, y + 0.285, -1.929, 0.19, 0.52 - 0.051 * j, 0.21);
        else if (z === 1 || z === 6 || z === 8) s.tube(a, x, y + 0.164, -1.9, 0.12, 0.088, 0.27);
        else s.oval(a, x, y + 0.218, -1.937, 0.116, 0.123, 0.132);
      }
    }
    s.rod(navy, [d * 0.989, 4.736, -0.78], [d * 0.989, 3.11, -0.78], 0.015);
    s.tube(gold, d * 0.989, 3, -0.78, 0.08, 0.271, 0.266);
    s.oval(cream, d * 0.989, 2.84, -0.78, 0.146, 0.129, 0.14);
  }
  if (z === 0 || z === 5) clock(s, 0, 2, -2.1, 0.587);
  if (z === 4) {
    s.oval(gold, 0, 1.9, -1.971, 0.48, 0.48, 0.48);
    s.ring(cream, 0, 1.9, -1.971, 0.819, 0.819, 0.038, 1.28);
  }
  for (let i = 0; i < 3; i++) {
    s.tube(c, 1.21 + i * 0.293, 1.085, 0.974, 0.097, 0.076, 0.287);
    s.tube(cream, 1.21 + i * 0.293, 1.241, 0.974, 0.112, 0.112, 0.051);
  }
  s.create(scene);
}
function stall(scene, mat, q, tier, name) {
  const b = q === 0 ? group(scene, 4.05, 0, -5.78) : group(scene, -4.6, 0, -6.896),
    s = new Shapes(mat),
    c = [green, 0xa93e5a, blue][q];
  s.box(wood, 0, 0.53, 0, 2.768, 1.06, 0.932);
  s.round(cream, 0, 1.09, 0, 2.89, 0.11, 1.126);
  for (let d of [-1, 1]) s.tube(wood, d * 1.294, 1.64, 0, 0.067, 0.086, 2.965);
  for (let j = -3; j <= 3; j++)
    s.oval([gold, red, c][(j + 4) % 3], j * 0.364, 1.318, 0, 0.174, 0.209, 0.174);
  if (tier >= 2)
    for (let j = -5; j <= 5; j++)
      s.box(j % 2 ? c : cream, j * 0.288, 2.4, 0.3, 0.29, 0.116, 1.628, 0.312);
  if (tier >= 3) {
    s.box(c, 0, 1.6, -0.745, 3.11, 3.2, 0.39);
    s.box(cream, 0, 3.302, -0.081, 3.278, 0.241, 2.193);
    for (let j = -4; j <= 4; j++) s.oval(gold, j * 0.3, 2.09, 0.971, 0.074, 0.074, 0.074);
  }
  panel(b, 0, 2.814, 0.268, 2.967, 0.68, name, '#29205b', '#fff4b4');
  s.create(b);
}
export function clearCity(city, mat, shadow) {
  const materials = new Set();
  city.root.traverse((o) => {
    o.geometry?.dispose();
    if (o.material && o.material !== mat && o.material !== shadow) materials.add(o.material);
  });
  for (const m of materials) {
    m.map?.dispose();
    m.dispose();
  }
  city.root.background?.dispose();
  city.root.removeFromParent();
}
export function buildCity(scene, mat, shadow, sun, white, rim, state) {
  writeSigns(state.latin);
  if (state.room) return buildApartment(scene, mat, sun, white, state);
  const z = state.zone ?? 1,
    root = new T.Scene(),
    night = state.light === 2;
  const sunset = state.light === 1;
  const entrances = [];
  let e;
  if (state.inside) interior(root, mat, shadow, z);
  else {
    e = district(root, mat, shadow, z);
    if (z !== 1) {
      const classic = z === 0 || z === 2;
      if (z === 4 || z === 8) riverside(root, mat, e);
      if (classic) historic(root, mat, shadow, e, state.weather === 2 || night);
      else if (z !== 4 && z !== 8) landmarks(root, mat, z, state.decor || 0);
      for (const d of [-1, 1]) {
        if (z !== 8) e.wall(4.92 * d, 18, 0, 5, d < 0 ? 0xd79470 : 0xfcca77, 1);
        e.wall(4.53 * d, -8.2, pi, 5, 0xf5ac76, 2);
        for (let j = 0; j < 3; j++)
          e.wall(
            d * 8.16,
            8 * j - 4,
            (-d * pi) / 2,
            4,
            [0xffca77, 0xdf8362, 0x90b6ab][j],
            1 + (j % 2),
          );
        if (z === 4 || z === 8) continue;
        e.tree((classic ? 3.86 : 5.5) * d, classic ? 4.24 : 5.6);
        e.tree(6.75 * d, 9.9);
        e.lamp((z === 2 ? 4.95 : classic ? 1.95 : 5.3) * d, classic ? 3.85 : 3.55);
        e.tree(6.95 * d, -4.68);
      }
    }
    for (const [i, sign, x, depth, side, kind] of state.services ?? []) {
      const booth = group(root, x, 0, depth),
        stand = new Shapes(mat);
      if (side) booth.rotation.y = (-Math.sign(x) * Math.PI) / 2;
      if (kind === 'home' || kind === 'furniture') {
        entrance(booth, mat, kind === 'home');
        entrances.push(booth);
        continue;
      }
      const shade = [0x066b61, 0x244598, 0xaa3254, 0x3a7284, 0x814737][i];
      stand.box(shade, 0, 0.52, 0, 2.07, 1.04, 0.78);
      stand.round(cream, 0, 1.06, 0, 2.18, 0.12, 0.88);
      for (const side of [-1, 1]) stand.tube(wood, side * 0.96, 1.67, 0, 0.056, 0.062, 2.1);
      for (let j = -3; j <= 3; j++)
        stand.box(j % 2 ? shade : cream, j * 0.34, 2.33, 0.14, 0.344, 0.11, 1.2, 0.19);
      if (i < 2) {
        stand.box(navy, 0, 1.38, 0, 0.69, 0.49, 0.12);
        stand.box(0x9ededa, 0, 1.38, 0.07, 0.57, 0.38, 0.03);
      } else
        for (let k = -1; k <= 1; k++) {
          const c = [gold, shade, red][k + 1];
          if (i === 3) stand.oval(c, k * 0.6, 1.22, 0, 0.24, 0.2, 0.21);
          else stand.round(c, k * 0.6, 1.26, 0, 0.47, 0.31, 0.36);
          if (i === 4) stand.round(c, k * 0.6, 1.44, 0, 0.2, 0.19, 0.07);
        }
      panel(booth, 0, 2.72, 0.19, 2.34, 0.59, sign, '#251d50', '#fff1ae');
      stand.create(booth);
    }
    const q = [1, 6, 0].indexOf(z);
    if (q >= 0 && state.shops?.[q]) {
      stall(root, mat, q, state.shops[q], state.signs[q]);
      if (z === 1) e.market.visible = false;
    }
    if (z === 0 && state.poster) {
      const stand = new Shapes(mat);
      stand.round(navy, 3.18, 1.53, -5.64, 2.06, 1.31, 0.13);
      for (const d of [-1, 1])
        stand.rod(wood, [3.18 + 0.73 * d, 0, -5.64], [3.18 + 0.73 * d, 1.07, -5.64], 0.073);
      panel(root, 3.18, 1.81, -5.55, 1.94, 0.46, 'ПРЕМЬЕРА', '#981e2a', '#ffdf74');
      panel(root, 3.18, 1.28, -5.55, 1.94, 0.5, state.poster, '#fff6df', '#302350');
      stand.create(root);
    }
    if (state.weather === 2) e.pavement.material.color.setHex(0xdcf1ff);
    if (state.festival || night) {
      const a = new Shapes(new T.MeshBasicMaterial({ vertexColors: true }));
      for (let j = -15; j <= 15; j++) {
        const v = (k) => [k * 0.41, 4.4 + 0.007 * k * k, -5.6];
        if (j < 15) a.rod(navy, v(j), v(j + 1), 0.013);
        a.oval([0xffeb8a, 0xffbb74, 0xffdf96][(j + 60) % 3], ...v(j), 0.074, 0.103, 0.074);
      }
      a.create(root, false);
    }
  }
  if (night || sunset || !e) {
    root.background?.dispose();
    root.background = canvasMap(512, 512, (c, w, h) => {
      const g = c.createLinearGradient(0, 0, 0, 260);
      g.addColorStop(0, night ? '#171955' : '#5655c1');
      g.addColorStop(0.68, night ? '#6849aa' : '#fc8880');
      g.addColorStop(1, night ? '#fb9480' : '#ffd282');
      c.fillStyle = g;
      c.fillRect(0, 0, w, h);
      if (night) {
        if (z === 8 && state.sky) {
          const points =
            state.sky === 'fox'
              ? [
                  36, 16, 87, 39, 121, 39, 172, 16, 160, 69, 177, 91, 135, 110, 104, 135, 73, 110,
                  31, 91, 48, 69, 36, 16, 74, 79, 104, 113, 134, 79, 172, 16,
                ]
              : [
                  25, 88, 36, 67, 67, 55, 102, 60, 136, 81, 154, 76, 141, 64, 136, 45, 156, 50, 166,
                  62, 176, 47, 196, 43, 192, 63, 174, 76, 156, 107, 122, 122, 77, 128, 25, 88, 52,
                  101, 95, 108, 112, 101, 124, 92,
                ];
          c.save();
          c.translate(140, 45);
          c.scale(1.1, 0.55);
          c.strokeStyle = c.fillStyle = '#ffdb88';
          c.lineWidth = 1.2;
          c.shadowColor = '#ffec9b';
          c.shadowBlur = 9;
          c.beginPath();
          for (let i = 0; i < points.length; i += 2) c.lineTo(points[i], points[i + 1]);
          c.stroke();
          for (let i = 0; i < points.length; i += 2) {
            c.beginPath();
            c.ellipse(points[i], points[i + 1], 2.8, 5.3, 0, 0, 2 * pi);
            c.fill();
          }
          c.restore();
        }
        c.fillStyle = '#fff5bd';
        for (let j = 0; j < 240; j++) c.fillRect((j * 191.69) % 512, j ** 1.31 % 205, 1.4, 1.4);
      }
    });
    root.fog = night ? new T.FogExp2(0x594383, 0.026) : null;
  }
  let snow;
  if (state.weather && !state.saver && e) {
    const v = [],
      rain = state.weather === 1;
    for (let n = 0; n < (rain ? 430 : 245); n++) {
      let x = e.rand() * 17 - 8,
        y = e.rand() * 11,
        k = e.rand() * 24 - 18;
      v.push(x, y, k);
      if (rain) v.push(x - 0.02, y - 0.186, k);
    }
    const geo = new T.BufferGeometry();
    geo.setAttribute('position', new T.Float32BufferAttribute(v, 3));
    snow = rain
      ? new T.LineSegments(
          geo,
          new T.LineBasicMaterial({ color: 0xb7cfff, transparent: true, opacity: 0.62 }),
        )
      : new T.Points(geo, new T.PointsMaterial({ size: 0.058, color: 0xffffff }));
    snow.userData.start = geo.attributes.position.array.slice();
    root.add(snow);
  }
  scene.add(root);
  scene.background = root.background;
  scene.fog = root.fog;
  sun.color.setHex(night ? 0xa2b2ff : sunset ? 0xffbd78 : 0xffedd7);
  sun.intensity = night ? 1.26 : 2.45;
  white.color.setHex(night ? 0xb5c2ff : 0xfff8ff);
  white.intensity = night ? 1.72 : 2.02;
  // Changing an objective only swaps a small prop. Keep the neighborhood,
  // shadow map, residents and materials in place for the whole walk.
  let treasure, lastItem;
  function buildProp(item) {
    const treasure = group(root),
      a = new Shapes(mat);
    if (item === 'parapluie bleu') {
      a.tube(blue, 0, 0.658, 0, 0.2, 0.047, 0.97);
      a.rod(wood, [0, 0, 0], [0, 1.28, 0], 0.036);
      a.ring(wood, 0.09, 1.27, 0, 0.09, 0.127, 0.028);
    } else if (item === 'ballon rouge') a.oval(red, 0, 0.282, 0, 0.284, 0.284, 0.284);
    else if (item === 'photo') {
      a.round(cream, 0, 0.45, 0, 0.83, 0.78, 0.069);
      a.box(blue, 0, 0.48, 0, 0.724, 0.56, 0.084);
      for (let j = 0; j < 5; j++) {
        const t = (j * 2 * Math.PI) / 5;
        a.rod(
          cream,
          [0, 0.48, 0.054],
          [0.19 * Math.sin(t), 0.48 + 0.19 * Math.cos(t), 0.054],
          0.041,
        );
      }
    } else if (item === 'clé') {
      a.ring(gold, 0, 0.68, 0, 0.163, 0.163, 0.044);
      a.rod(gold, [0, 0.51, 0], [0, 0.11, 0], 0.04);
      a.box(gold, 0.06, 0.144, 0, 0.146, 0.068, 0.06);
    } else if (!item) {
      a.tube(gold, 0, 0.029, 0, 0.54, 0.54, 0.042);
      a.tube(blue, 0, 0.056, 0, 0.423, 0.423, 0.039);
      a.oval(cream, 0, 0.55, 0, 0.112, 0.112, 0.112);
      a.ring(gold, 0, 0.55, 0, 0.22, 0.22, 0.038);
    } else {
      a.round(gold, 0, 0.264, 0, 0.68, 0.48, 0.478);
      a.box(red, 0, 0.265, 0, 0.138, 0.489, 0.491);
      a.ring(gold, 0, 0.715, 0, 0.164, 0.164, 0.049);
    }
    a.create(treasure, false);
    return treasure;
  }
  return {
    root,
    animate(state, x, y, cx, cz, blocks, player, partner) {
      e?.update(x, y, cx, cz, blocks, player, partner, false);
      // Cut away street entrances along with their facade when the camera
      // swings behind the building, especially on the first frame outside.
      for (const booth of entrances) {
        const { x: bx, z: bz } = booth.position;
        booth.visible =
          (cx - bx) * Math.sin(booth.rotation.y) > 0.36 &&
          !blocks(bx, -bz, player, 1.65) &&
          !(partner && blocks(bx, -bz, partner, 1.65));
      }
      if (e && z === 1 && state.shops?.[0]) e.market.visible = false;
      if (state.goal && (!treasure || lastItem !== state.item)) {
        if (treasure) disposeGeometry(treasure);
        treasure = buildProp(state.item);
        lastItem = state.item;
      }
      if (treasure) treasure.visible = !!state.goal;
      if (state.goal)
        treasure.position.set(
          state.goal[0],
          0.066 + 0.05 * Math.sin(state.time * 2),
          -state.goal[1],
        );
      if (snow) {
        const v = snow.geometry.attributes.position;
        for (let i = 0; i < v.count; i++)
          v.setY(
            i,
            (((snow.userData.start[i * 3 + 1] - state.time * (state.weather === 1 ? 6 : 1)) % 11) +
              11) %
              11,
          );
        v.needsUpdate = true;
      }
    },
  };
}
