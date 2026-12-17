import * as T from 'three';
import { group, Shapes, canvasMap } from './shapes.js';
import { panel } from './landmarks.js';

const wood = 0x8f4b32,
  walnut = 0x633831,
  cream = 0xffedcf,
  gold = 0xffbe41,
  ink = 0x292945,
  leaf = 0x31955c,
  teal = 0x147e76;
const pi = Math.PI;
const shade = (c, k) => new T.Color(c).multiplyScalar(k);

// One rigid batch for each piece. Individual groups let the camera see
// through the near wall or a high shelf without making the room transparent.
function sofa(s, c) {
  for (const x of [-1.05, 1.05])
    for (const z of [-0.38, 0.38]) s.tube(wood, x, 0.104, z, 0.076, 0.05, 0.208);
  s.round(shade(c, 0.72), 0, 0.32, 0, 2.72, 0.34, 1.1);
  s.round(c, 0, 0.79, -0.407, 2.67, 0.9, 0.28, -0.07);
  for (let i = -1; i <= 1; i++) {
    s.round(c, i * 0.756, 0.506, 0.104, 0.75, 0.24, 0.84);
    s.round(shade(c, 1.16), i * 0.756, 0.898, -0.26, 0.75, 0.61, 0.25, -0.12);
  }
  for (const d of [-1, 1]) {
    s.round(c, d * 1.237, 0.683, 0.02, 0.29, 0.455, 1.05);
    s.round(
      d === 1 ? gold : cream,
      d * 0.87,
      0.864,
      0.031,
      0.474,
      0.501,
      0.212,
      -0.12,
      0,
      d * -0.22,
    );
  }
}

export function entrance(booth, mat, home) {
  const s = new Shapes(mat);
  if (home) {
    s.box(0xf6cb8d, 0, 2.1, -0.52, 3.9, 4.2, 0.7);
    for (let j = 0; j < 10; j++) s.box(0xdc9957, 0, 0.21 + j * 0.412, -0.15, 3.9, 0.045, 0.065);
    s.box(cream, 0, 1.34, -0.08, 1.94, 2.68, 0.2);
    s.box(teal, 0, 1.29, 0.032, 1.64, 2.53, 0.23);
    for (const d of [-1, 1]) {
      for (const h of [0.73, 1.86]) s.box(0x12645e, d * 0.37, h, 0.16, 0.58, 0.84, 0.061);
      s.box(ink, 1.32 * d, 1.91, 0.03, 0.27, 0.52, 0.235);
      s.box(gold, 1.32 * d, 1.91, 0.16, 0.219, 0.38, 0.1);
      s.tube(wood, d * 1.16, 0.24, 0.25, 0.26, 0.18, 0.48);
      s.facet(leaf, d * 1.16, 0.674, 0.25, 0.335, 0.486, 0.335);
    }
    s.oval(gold, 0.57, 1.25, 0.245, 0.102, 0.1, 0.09);
    s.box(0xe5b570, 0, 0.039, 0.38, 1.54, 0.078, 0.6);
    s.box(teal, 0, 3.31, 0.045, 3.36, 0.21, 1.238, 0.1);
    panel(booth, 0, 2.92, 0.24, 2.4, 0.54, 'МОЙ ДОМ', '#0c4f4a', '#ffedbf');
  } else {
    s.box(0x75395c, 0, 1.77, -0.39, 3.38, 3.54, 0.35);
    for (let j = -5; j <= 5; j++)
      s.box(j % 2 ? gold : cream, j * 0.31, 3.51, 0.16, 0.32, 0.12, 1.33, 0.135);
    for (const d of [-1, 1]) s.box(wood, 1.6 * d, 1.5, -0.13, 0.16, 3, 0.14);
    panel(booth, 0, 2.79, -0.15, 2.9, 0.73, 'МЕБЕЛЬ', '#522352', '#fff3be');
    sofa(s, 0xe07a43);
    for (const d of [-1, 1]) {
      s.rod(ink, [d * 0.96, 3.41, 0.31], [d * 0.96, 2.17, 0.31], 0.025);
      s.tube(gold, d * 0.96, 2.02, 0.31, 0.113, 0.253, 0.241);
      s.oval(cream, d * 0.96, 1.92, 0.31, 0.12, 0.129, 0.12);
    }
  }
  s.create(booth);
}

function skyline(parent, night) {
  const map = canvasMap(640, 320, (c, w, h) => {
    const sky = c.createLinearGradient(0, 0, 0, h);
    sky.addColorStop(0, night ? '#182758' : '#58b9ff');
    sky.addColorStop(1, night ? '#ea7b9d' : '#ffedbf');
    c.fillStyle = sky;
    c.fillRect(0, 0, w, h);
    c.fillStyle = '#ffefac';
    c.beginPath();
    c.arc(448, 76, 34, 0, pi * 2);
    c.fill();
    for (let i = 0; i < 15; i++) {
      const x = i * 45,
        y = 150 + ((i * 43) % 77);
      c.fillStyle = night ? '#343058' : '#637ab5';
      c.fillRect(x, y, 44, h);
      for (let j = 0; j < 8; j++)
        for (let k = 0; k < 3; k++) {
          c.fillStyle = (i + j + k) % 3 ? '#ffdc86' : '#515891';
          c.fillRect(x + 6 + k * 12, y + j * 17 + 9, 6, 9);
        }
    }
    for (const [x, y] of [
      [230, 117],
      [175, 160],
      [295, 141],
    ]) {
      c.fillStyle = '#ab4647';
      c.fillRect(x - 18, y, 36, 140);
      c.fillStyle = '#126b6d';
      c.beginPath();
      c.moveTo(x - 26, y);
      c.lineTo(x, y - 71);
      c.lineTo(x + 26, y);
      c.fill();
      c.fillStyle = '#ffd376';
      c.beginPath();
      c.arc(x, y - 72, 6, 0, pi * 2);
      c.fill();
      c.fillStyle = '#ffeec4';
      c.beginPath();
      c.arc(x, y + 24, 14, 0, pi * 2);
      c.fill();
    }
    for (let i = 0; i < 26; i++) {
      c.fillStyle = i % 2 ? '#a64436' : '#e0943e';
      c.beginPath();
      c.arc(i * 29, h - 15 - ((i * 31) % 32), 41, 0, pi * 2);
      c.fill();
    }
  });
  const sky = new T.Mesh(new T.PlaneGeometry(3.23, 1.99), new T.MeshBasicMaterial({ map }));
  sky.position.set(0, 1.986, 0.122);
  parent.add(sky);
}

function wall(root, mat, i, state) {
  const room = state.room,
    w = i % 2 ? 8 : 8.8;
  const panelGroup = group(root);
  panelGroup.rotation.y = (i * pi) / 2;
  const face = group(panelGroup, 0, 0, -(i % 2 ? 4.4 : 4));
  const s = new Shapes(mat);
  s.box(room.wall, 0, 1.8, -0.087, w, 3.6, 0.17);
  s.box(shade(room.wall, 0.8), 0, 4.95, -0.087, w, 2.7, 0.17);
  for (let j = -4; j <= 4; j++)
    s.box(shade(room.wall, 0.8), j * 0.89, 0.45, 0.015, 0.039, 0.85, 0.035);
  for (const y of [0.06, 0.9, 3.54]) s.box(cream, 0, y, 0.03, w, 0.103, 0.09);
  // Warm bulbs share the wall mesh and add no point lights.
  if (i !== 2) {
    const point = (t) => [(t * w) / 2, 3.88 + 0.33 * Math.cos(t * pi * 2), 0.06];
    for (let j = -10; j < 10; j++) {
      const a = point(j / 10);
      s.rod(walnut, a, point((j + 1) / 10), 0.014, 4);
      if (j % 2) {
        s.tube(walnut, a[0], a[1] - 0.066, a[2], 0.018, 0.034, 0.14);
        s.facet(room.lit ? 0xffef90 : 0xbb8575, a[0], a[1] - 0.17, 0.097, 0.076, 0.092, 0.076);
      }
    }
  }
  if (i === 0) {
    s.box(wood, 0, 1.98, 0.04, 3.49, 2.24, 0.15);
    skyline(face, state.light === 2);
    for (const x of [-1.61, 0, 1.61]) s.box(cream, x, 1.98, 0.148, 0.07, 2.07, 0.06);
    s.box(cream, 0, 2.49, 0.15, 3.24, 0.069, 0.049);
    s.box(cream, 0, 0.956, 0.17, 3.5, 0.14, 0.34);
    s.rod(walnut, [-2.25, 3.27, 0.297], [2.25, 3.27, 0.297], 0.04);
    const cloth = room.items.find((o) => o[0] === 'sofa')?.[4] ?? teal;
    for (const d of [-1, 1]) {
      for (let t = 0; t < (room.curtains ? 17 : 5); t++)
        s.round(
          t % 2 ? shade(cloth, 0.78) : cloth,
          d * (2.069 - t * 0.126),
          1.813,
          0.304,
          0.169,
          2.89,
          0.17,
        );
    }
    for (const d of [-1, 1]) {
      if (room.items.some(([kind, x, , q]) => kind === 'art' && q === 0 && x * d > 0)) continue;
      s.round(walnut, d * 3.19, 2.36, 0.14, 0.86, 1.04, 0.11);
      s.box(cream, d * 3.19, 2.36, 0.21, 0.724, 0.916, 0.036);
      s.oval(d === 1 ? gold : teal, d * 3.19, 2.47, 0.24, 0.205, 0.219, 0.015);
      s.box(d === 1 ? teal : gold, d * 3.19, 2.14, 0.245, 0.57, 0.185, 0.022);
    }
  } else if (i === 2) {
    s.box(cream, 0, 1.38, 0.062, 2.08, 2.76, 0.19);
    s.box(teal, 0, 1.3, 0.173, 1.82, 2.6, 0.078);
    for (const d of [-1, 1])
      for (const y of [0.74, 1.89]) s.box(0x155954, d * 0.41, y, 0.22, 0.62, 0.82, 0.046);
    s.oval(gold, -0.68, 1.18, 0.287, 0.085, 0.085, 0.076);
    panel(face, 0, 2.997, 0.12, 1.37, 0.39, 'ВЫХОД', '#186865', '#fff6ca');
  }
  s.create(face, false);
  return panelGroup;
}

function item(s, name, c, id, room) {
  switch (name) {
    case 'sofa':
      sofa(s, c);
      break;
    case 'bed':
      s.round(wood, 0, 0.253, 0, 1.8, 0.44, 2.64);
      s.round(walnut, 0, 0.71, -1.19, 1.82, 1.38, 0.18);
      s.round(cream, 0, 0.563, 0, 1.77, 0.29, 2.51);
      for (const d of [-1, 1]) s.round(cream, d * 0.42, 0.796, -0.84, 0.746, 0.207, 0.487, -0.17);
      s.round(c, 0, 0.668, 0.396, 1.816, 0.29, 1.81);
      s.round(shade(c, 1.35), 0, 0.798, -0.345, 1.82, 0.113, 0.287);
      for (let j = -2; j <= 2; j++)
        s.box(cream, j * 0.34, 0.817, 0.98, 0.183, 0.02, 0.182, 0, pi * 0.25);
      break;
    case 'lamp':
      s.tube(ink, 0, 0.06, 0, 0.22, 0.32, 0.118);
      s.tube(wood, 0, 0.916, 0, 0.039, 0.05, 1.8);
      s.tube(c, 0, 1.76, 0, 0.247, 0.367, 0.49, 16);
      s.tube(room.lit ? 0xffdf76 : ink, 0, 1.512, 0, 0.36, 0.366, 0.05);
      s.oval(room.lit ? cream : ink, 0, 1.48, 0, 0.155, 0.151, 0.155);
      break;
    case 'table':
      for (const x of [-0.61, 0.61])
        for (const z of [-0.31, 0.31]) s.tube(wood, x, 0.295, z, 0.05, 0.041, 0.58);
      s.round(c, 0, 0.598, 0, 1.55, 0.126, 0.91);
      if (room.tea) {
        s.oval(cream, 0, 0.819, 0, 0.238, 0.19, 0.213);
        s.ring(gold, -0.218, 0.866, 0, 0.118, 0.092, 0.024);
        s.rod(cream, [0.17, 0.846, 0], [0.327, 0.981, 0], 0.042);
        s.oval(teal, 0, 1.016, 0, 0.097, 0.054, 0.087);
        for (const d of [-1, 1]) {
          s.tube(teal, d * 0.51, 0.747, 0.15, 0.102, 0.078, 0.166);
          s.tube(wood, d * 0.51, 0.83, 0.15, 0.088, 0.089, 0.008);
        }
      }
      break;
    case 'books':
      s.box(c, 0, 1.14, -0.219, 1.65, 2.28, 0.1);
      for (const d of [-1, 1]) s.box(c, d * 0.765, 1.14, 0, 0.105, 2.28, 0.56);
      for (let i = 0; i < 5; i++) {
        s.box(c, 0, 0.08 + i * 0.542, 0, 1.64, 0.116, 0.54);
        if (i === 4) break;
        for (let j = 0; j < 9; j++) {
          const x = -0.594 + j * 0.148,
            h = 0.257 + ((3 * i + j) % 4) * 0.043;
          s.box(
            [teal, gold, cream, ink, 0xc3454b][(i + j) % 5],
            x,
            0.14 + i * 0.542 + h / 2,
            0.07,
            0.136,
            h,
            0.308,
          );
          s.box(cream, x, 0.218 + i * 0.542, 0.23, 0.13, 0.025, 0.013);
        }
      }
      if (room.book)
        for (const d of [-1, 1])
          s.round(cream, d * 0.177, 1.381, 0.428, 0.354, 0.48, 0.067, 0, d * 0.459);
      break;
    case 'plants':
      s.tube(0xc46144, 0, 0.292, 0, 0.299, 0.213, 0.55);
      s.tube(cream, 0, 0.53, 0, 0.32, 0.32, 0.095);
      for (let j = 0; j < 11; j++) {
        const x = 0.244 * Math.cos(j * 2.34),
          z = 0.237 * Math.sin(j * 2.34),
          y = (id === 3 ? 1.42 : 0.92) + j * 0.039;
        s.rod(leaf, [0, 0.49, 0], [x, y, z], 0.024);
        s.facet(j % 2 ? leaf : 0x79bb50, x, y, z, 0.204, 0.257, 0.193);
        if ((id > 1 || room.watered) && j % 2)
          s.oval(room.watered ? 0xff97ae : c, x * 1.45, y + 0.123, z * 1.46, 0.106, 0.12, 0.103);
      }
      break;
    case 'carpet':
      s.box(c, 0, 0.008, 0, 3.4, 0.016, 2.46);
      s.box(cream, 0, 0.017, 0, 3.19, 0.005, 2.25);
      s.box(c, 0, 0.022, 0, 3.08, 0.004, 2.13);
      for (let j = -2; j <= 2; j++)
        for (let k = -1; k <= 1; k++)
          s.box(
            (j + k) % 2 ? shade(c, 0.55) : cream,
            j * 0.598,
            0.025,
            k * 0.652,
            0.348,
            0.006,
            0.348,
            0,
            pi * 0.25,
          );
      break;
    case 'art':
      s.box(walnut, 0, 2.19, 0, 1.6, 1.12, 0.115);
      s.box(cream, 0, 2.19, 0.06, 1.51, 1.029, 0.03);
      s.box(c, 0, 2.19, 0.09, 1.331, 0.87, 0.03);
      s.oval(gold, 0.297, 2.4, 0.116, 0.135, 0.135, 0.015);
      for (const d of [-1, 1])
        s.oval(d === 1 ? teal : ink, d * 0.236, 1.943, 0.142, 0.43, d === 1 ? 0.193 : 0.267, 0.012);
      break;
  }
}

export function buildApartment(scene, mat, sun, white, state) {
  const root = group(scene),
    room = state.room;
  const bg = canvasMap(4, 128, (c, w, h) => {
    const g = c.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, '#e7e0ff');
    g.addColorStop(1, '#998aad');
    c.fillStyle = g;
    c.fillRect(0, 0, w, h);
  });
  root.background = bg;
  scene.background = bg;
  scene.fog = null;
  white.intensity = room.lit ? 2.1 : 1.09;
  white.color.setHex(room.lit ? 0xfff1dd : 0xa0bbe5);
  sun.color.setHex(room.lit ? 0xffe1af : 0x9bbaff);
  sun.intensity = room.lit ? 1.76 : 0.8;
  const deck = new Shapes(mat);
  deck.box(walnut, 0, -0.141, 0, 8.87, 0.24, 8.07);
  for (let j = 0; j < 16; j++)
    for (let k = 0; k < 8; k++) {
      const c = room.tiles
        ? (j + k) % 2
          ? room.floor
          : cream
        : shade(room.floor, 0.82 + ((j * 7 + k * 3) % 6) * 0.038);
      deck.box(c, k * 1.1 - 3.85, -0.017, j * 0.5 - 3.75, 1.093, 0.034, 0.492);
    }
  // Runner on the clear landing in front of the entrance.
  deck.box(teal, 0, 0.006, 3.53, 1.69, 0.012, 0.79);
  for (const d of [-1, 1]) {
    deck.box(cream, d * 0.686, 0.014, 3.53, 0.061, 0.007, 0.78);
    deck.box(gold, d * 0.561, 0.014, 3.53, 0.038, 0.007, 0.78);
  }
  deck.create(root, false);
  const walls = [0, 1, 2, 3].map((i) => wall(root, mat, i, state));
  const high = [];
  for (const [name, x, z, q, c, id] of room.items) {
    const g = group(root, x, 0, z);
    g.rotation.y = (q * pi) / 2;
    const s = new Shapes(mat);
    item(s, name, c, id, room);
    s.create(g);
    if (['books', 'plants', 'lamp', 'art'].includes(name)) high.push({ g, x, z, q, name });
  }
  return {
    root,
    animate(state, x, y, cx, cy, blocks, player) {
      walls[0].visible = cy < 3.93;
      walls[1].visible = cx > -4.33;
      walls[2].visible = cy > -3.93;
      walls[3].visible = cx < 4.33;
      for (const { g, x, z, q, name } of high) {
        g.visible =
          name === 'art'
            ? walls[q].visible
            : !blocks(x, -z, player, name === 'books' ? 0.94 : 0.47);
      }
    },
  };
}
