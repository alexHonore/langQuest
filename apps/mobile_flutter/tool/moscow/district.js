import * as T from 'three';
import { Shapes, canvasMap, group, shade, sign } from './shapes.js';

const pi = Math.PI;
const cream = 0xffedc5,
  stone = 0xf8cf9b,
  green = 0x194c3c,
  iron = 0x19413a,
  brass = 0xf7a92f,
  red = 0xda321c;
const birches = [
  [2.5, 1.05],
  [-5.85, 0.55],
  [-6.63, 3.06],
  [6.1, 6],
  [2.9, 8],
  [2.9, 14.5],
  [8.8, 18],
  [6, 20],
  [-3, 19],
  [-6, 15.2],
  [-6, -4],
  [6, -3],
  [9, -0.7],
  [-0.25, -5],
];
const lamps = [
  [-1.14, 3.5],
  [3.14, 7],
  [3.1, 16.7],
  [-1.5, 13],
  [-6.4, -1],
  [5, -3],
  [9, 11.3],
  [-5.5, 20.5],
];

export function district(scene, mat, shadow, zone = 1) {
  let seed = 331;
  const rand = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296;
  const obstacles = [],
    crowns = [],
    facades = [];
  function prop(x, north, radius, rotation = 0) {
    const base = group(scene, x, 0, -north);
    if (radius) obstacles.push({ base, radius });
    base.rotation.y = rotation;
    return base;
  }
  const sky = canvasMap(8, 256, (ctx) => {
    const g = ctx.createLinearGradient(0, 0, 0, 256);
    for (const [t, c] of [
      [0, '#367efd'],
      [0.22, '#77bbff'],
      [0.45, '#ffebd4'],
      [1, '#efad7d'],
    ])
      g.addColorStop(t, c);
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, 8, 256);
  });
  scene.background = sky;
  scene.fog = new T.FogExp2(0xffead7, 0.023);
  const tile = canvasMap(1024, 1024, (c) => {
    const cols = ['#e7b083', '#d8a581', '#e5b28c', '#eeb790', '#dfab84', '#e3ad88'];
    c.fillStyle = '#b78163';
    c.fillRect(0, 0, 1024, 1024);
    for (let j = 0; j < 16; j++)
      for (let i = -1; i < 8; i++) {
        const x = 128 * i + (j % 2) * 64,
          y = j * 64;
        c.fillStyle = '#f9d1ad';
        c.fillRect(x + 1, y + 1, 127, 63);
        c.fillStyle = cols[Math.floor(rand() * cols.length)];
        c.fillRect(x + 2, y + 2, 126, 62);
      }
    const data = c.getImageData(0, 0, 1024, 1024);
    for (let k = 0; k < data.data.length; k += 4) {
      const v = rand() * 9 - 4;
      data.data[k] += v;
      data.data[k + 1] += v;
      data.data[k + 2] += v;
    }
    c.putImageData(data, 0, 0);
  });
  tile.wrapS = tile.wrapT = T.RepeatWrapping;
  tile.repeat.set(4.6, 6);
  tile.anisotropy = 4;
  const pavement = new T.Mesh(
    new T.PlaneGeometry(32, 42),
    new T.MeshLambertMaterial({ map: tile }),
  );
  pavement.rotation.x = -pi / 2;
  pavement.position.z = -8;
  pavement.receiveShadow = true;
  scene.add(pavement);
  const leaves = new Shapes(mat);
  for (let i = 0; i < 220; i++) {
    const x = rand() * 18 - 8,
      z = rand() * 27 - 21,
      a = rand() * pi * 2;
    if (x > 3.2 && z < -8 && z > -17) continue;
    const col = [0xde4018, 0xffb200, 0xff740d, 0xffcc13][i % 4];
    for (const r of [a - 0.8, a, a + 0.8])
      leaves.box(
        col,
        x + 0.038 * Math.cos(r),
        0.009,
        z - 0.038 * Math.sin(r),
        0.094,
        0.009,
        0.051,
        0,
        r + 0.65,
      );
  }
  leaves.create(scene, false);
  // A long view down the promenade, with the spire above the roof line.
  const horizon = new Shapes(mat);
  for (let j = 0; j < 28; j++) {
    const x = j * 2.95 - 40,
      h = 3 + rand() * 5;
    horizon.box(
      [0xef9c72, 0xddb6a1, 0xf9d2ad, 0xf9c586][j % 4],
      x,
      h / 2,
      -31 - rand() * 6,
      3.25,
      h,
      4,
    );
  }
  const tower = group(scene, 2.12, 0, -31);
  const b = new Shapes(mat);
  for (let i = -4; i <= 4; i++) {
    const h = 15.5 - Math.sqrt(Math.abs(i)) * 3;
    b.box(0xffebd6, i * 0.96, h / 2, 0.1, 0.99, h, 1.7);
    b.box(0xfff5d6, i * 0.96, h, 0.1, 1.05, 0.19, 1.87);
    for (const j of [-0.25, 0, 0.25])
      b.box(0x657e98, i * 0.96 + j, h * 0.62, 1, 0.119, h * 0.69, 0.064);
    b.tube(0xf8e3c6, i * 0.96, h + 0.65, 0.1, 0.04, 0.49, 1.31, 4);
  }
  b.tube(0xedd6b1, 0, 17.75, 0.18, 0.039, 0.176, 3.18, 8);
  b.oval(0xffcb4a, 0, 19.38, 0.18, 0.193, 0.26, 0.2);
  b.create(tower, false);
  for (const [x, y, z] of [
    [-4, 19, -29],
    [10, 16, -34],
    [-14, 13, -18],
    [8, 19, 27],
    [18, 16, 11],
    [27, 18, -9],
  ]) {
    for (let j = 0; j < 4; j++)
      horizon.facet(
        0xfffaf1,
        x + j * 1.4,
        y + (j === 1 ? 0.59 : 0),
        z,
        1.8,
        j === 1 ? 1.45 : 0.76,
        1.4,
      );
  }
  horizon.create(scene, false);

  function windowBay(s, x, y, bloom) {
    s.box(cream, x, y, 0.07, 1.29, 1.86, 0.17);
    s.box(0x633931, x, y, 0.17, 1.084, 1.67, 0.048);
    s.box(0x516c88, x, y, 0.2, 0.918, 1.51, 0.035);
    s.box(0x91634d, x, y, 0.23, 0.06, 1.57, 0.064);
    s.box(0xb78152, x, y + 0.375, 0.226, 1, 0.058, 0.05);
    s.box(cream, x, y - 0.966, 0.14, 1.48, 0.139, 0.35);
    s.box(stone, x, y + 0.987, 0.116, 1.432, 0.136, 0.29);
    if (!bloom) return;
    s.box(0x46611c, x, y - 0.777, 0.31, 1.104, 0.259, 0.303);
    for (let n = 0; n < 6; n++) {
      s.facet(n % 2 ? 0x4e861b : 0x749f26, x - 0.49 + n * 0.191, y - 0.559, 0.415, 0.17, 0.2, 0.18);
      s.facet(
        n % 2 ? red : 0xee5a34,
        x - 0.49 + n * 0.193,
        y - 0.458 + rand() * 0.08,
        0.454,
        0.118,
        0.133,
        0.142,
      );
    }
  }
  function wall(x, north, rot, cols, tone, floors = 2, cafe = false) {
    const base = prop(x, north, 0, rot),
      s = new Shapes(mat),
      w = cols * 2.055,
      h = 3.95 + floors * 2.79;
    s.box(tone, 0, h / 2, -0.235, w + 0.02, h, 0.47);
    s.box(0xde9868, 0, 0.337, 0.06, w, 0.67, 0.16);
    for (let j = 0; j < cols; j++) {
      const dx = (j - (cols - 1) * 0.5) * 2.055;
      if (!cafe) windowBay(s, dx, 2.26, false);
      for (let i = 0; i < floors; i++) windowBay(s, dx, 5.275 + 2.79 * i, cafe && i === 0);
    }
    for (let i = 0; i <= floors; i++) {
      s.box(cream, 0, 3.939 + i * 2.79, 0.09, w + 0.108, 0.122, 0.22);
    }
    for (const side of [-1, 1]) s.box(cream, side * (w / 2 - 0.109), h / 2, 0.051, 0.193, h, 0.216);
    s.box(cream, 0, h + 0.04, 0.015, w + 0.21, 0.235, 0.439);
    s.box(0x43695c, 0, h + 0.279, -0.28, w + 0.228, 0.35, 1.16);
    if (cafe) {
      s.box(green, 0, 1.873, 0.077, w, 3.746, 0.228);
      for (let j = 0; j < cols * 2; j++) {
        const pos = (j - cols + 0.5) * 1.0275;
        s.box(0x814122, pos, 1.488, 0.202, 0.913, 2.483, 0.092);
        s.box(0xb26733, pos, 1.59, 0.268, 0.762, 2.104, 0.046);
        s.box(0xedac54, pos, 1.96, 0.293, 0.728, 1.314, 0.048);
        s.box(green, pos - 0.506, 1.516, 0.28, 0.11, 2.972, 0.316);
        s.box(green, pos, 0.368, 0.29, 0.919, 0.132, 0.144);
        s.rod(0x684221, [pos, 2.78, 0.337], [pos, 2.14, 0.337], 0.017);
        s.tube(0xffed88, pos, 2.036, 0.392, 0.105, 0.212, 0.236, 12);
      }
      for (let j = 0; j < cols * 4; j++) {
        const col = j % 2 === 0 ? 0x2b7841 : 0xffeaad;
        const pos = (j - cols * 2 + 0.5) * 0.51375;
        s.box(col, pos, 2.794, 0.628, 0.519, 0.099, 1.155, 0.456);
        s.box(col, pos, 2.486, 1.121, 0.52, 0.191, 0.056);
        s.oval(col, pos, 2.417, 1.118, 0.261, 0.178, 0.044);
      }
      s.box(0x123322, 0, 3.438, 0.216, w, 0.69, 0.075);
      s.box(0x285b3b, 0, 3.444, 0.277, w, 0.547, 0.066);
      const tex = canvasMap(640, 136, (c) => {
        c.font = 'bold 127px serif';
        c.textAlign = 'center';
        c.fillStyle = '#9b5215';
        // A fifth letter would not fit: the width is fixed.
        c.fillText(sign('КАФЕ'), 322, 120, 610);
        c.fillStyle = '#ffe078';
        c.fillText(sign('КАФЕ'), 320, 114, 610);
      });
      const sign = new T.Mesh(
        new T.PlaneGeometry(2.69, 0.56),
        new T.MeshBasicMaterial({ map: tex, alphaTest: 0.25 }),
      );
      sign.position.set(cols === 3 ? 1.94 : 0, 3.429, 0.326);
      base.add(sign);
    }
    s.create(base);
    facades.push(base);
    return base;
  }
  let walls = [];
  if (zone === 1) {
    walls = [
      wall(-5.05, 6, 0, 3, 0xffbd57, 2, true),
      wall(-2, 10, pi / 2, 4, 0xffbd57, 2, true),
      wall(-5.05, 14, pi, 3, 0xffbd57, 2, false),
    ];
    for (const x of [-7.5, 0.72, 8.94]) {
      wall(x, 24, 0, 4, x < 0 ? 0xd88773 : 0xe4ad87, x === 0.72 ? 0 : 1);
      wall(x, -7, pi, 4, x > 0 ? 0xa5beb9 : 0xf6bc8c, 1);
    }
    for (let j = 0; j < 4; j++) {
      const z = -2.95 + j * 8.22;
      wall(11.32, z, -pi / 2, 4, [0xecaf93, 0xffcf84, 0x94bac2, 0xffcca3][j], 1 + (j % 2));
      wall(-8.7, z, pi / 2, 4, [0xfddb99, 0xf9b384, 0xd47b69, 0xeac18e][j], 1);
    }
  }
  function tree(x, n) {
    const trunk = prop(x, n, 0.66),
      s = new Shapes(mat),
      leaves = new Shapes(mat);
    // Vary the crown height without changing collision centres.
    trunk.scale.y = n === 1.05 ? 1.225 : 0.94 + 0.13 * Math.cos(x + n);
    const radius = n === 1.05 ? 0.91 : 1;
    s.tube(0xfff0d7, 0, 1.85, 0, 0.106, 0.191, 3.7);
    for (let i = 0; i < 10; i++) {
      const r = 0.179 - i * 0.007;
      s.tube(
        0x583a31,
        0,
        0.25 + 0.33 * i,
        0,
        r + 0.01,
        r + 0.02,
        0.041 + rand() * 0.046,
        9,
        0.1,
        rand(),
        rand() * 0.12,
      );
    }
    for (let j = 0; j < 3; j++) {
      const x1 = Math.cos(j * 2.1) * 0.89,
        z = Math.sin(j * 2.1) * 0.87;
      s.rod(0xf3d8b2, [0, 2.384, 0], [x1, 3.814, z], 0.087);
    }
    for (let j = 0; j < 10; j++) {
      const a = j * 2.4,
        r = j > 6 ? 0.63 : 1.18;
      leaves.facet(
        [0xffb300, 0xff9308, 0xffce0a, 0xfc7e00, 0xffc314][j % 5],
        Math.cos(a) * r * radius,
        4.068 + rand() * 0.62 + (j > 6 ? 0.91 : 0),
        Math.sin(a) * r,
        1.145 * radius,
        1.144,
        1.153,
        rand(),
        a,
      );
    }
    s.create(trunk);
    crowns.push({ base: trunk, mesh: leaves.create(trunk) });
    shade(trunk, shadow, 0, 0, 1.31, 1);
  }
  if (zone === 1) {
    birches.forEach((row) => tree(...row));
    for (let j = -3; j < 4; j++) tree(2.1 * j, 22.9);
    for (let j = 0; j < 4; j++) tree(9.56, 8.2 + j * 2.69);
  }
  function lamp(x, n) {
    const g = prop(x, n, 0.51),
      s = new Shapes(mat);
    for (const [y, a, b, h] of [
      [0.106, 0.148, 0.203, 0.212],
      [0.453, 0.084, 0.135, 0.568],
      [0.769, 0.111, 0.127, 0.077],
      [1.919, 0.046, 0.069, 2.34],
      [3.167, 0.177, 0.069, 0.194],
      [3.24, 0.203, 0.208, 0.055],
      [3.811, 0.339, 0.331, 0.074],
      [3.97, 0.051, 0.353, 0.275],
    ]) {
      s.tube(iron, 0, y, 0, a, b, h, 8);
    }
    s.tube(0xffef9e, 0, 3.518, 0, 0.264, 0.179, 0.503, 6);
    for (let i = 0; i < 6; i++) {
      const dx = Math.cos((i * pi) / 3),
        dz = Math.sin((i * pi) / 3);
      s.rod(iron, [dx * 0.18, 3.218, dz * 0.18], [dx * 0.288, 3.789, dz * 0.288], 0.022);
    }
    s.oval(brass, 0, 4.145, 0, 0.046, 0.092, 0.046);
    s.create(g);
    shade(g, shadow, 0, 0, 0.88, 0.71);
  }
  if (zone === 1) {
    lamps.forEach((row) => lamp(...row));
  }
  function bench(x, n, r) {
    const g = prop(x, n, 0, r),
      s = new Shapes(mat);
    for (const d of [-1, 1]) {
      for (const z of [-0.24, 0.24])
        s.rod(iron, [d * 0.79, 0, z], [d * 0.79, 0.491, z * 0.83], 0.048);
      s.rod(iron, [d * 0.79, 0.253, -0.189], [d * 0.79, 1.095, -0.409], 0.045);
      s.rod(iron, [d * 0.871, 0.443, 0.261], [d * 0.871, 0.754, 0.132], 0.047);
      s.rod(iron, [d * 0.871, 0.76, 0.14], [d * 0.871, 0.76, -0.375], 0.044);
    }
    for (let j = 0; j < 4; j++)
      s.round(0xbc5725, 0, 0.492, -0.245 + j * 0.166, 1.954, 0.086, 0.158);
    for (let j = 0; j < 3; j++)
      s.round(0xdf7031, 0, 0.658 + j * 0.191, -0.294 - j * 0.047, 1.929, 0.178, 0.086, -0.23);
    s.create(g);
    shade(g, shadow, 0, 0, 2.4, 1.291);
  }
  if (zone === 1) {
    bench(3.1, 1.9, -1.54);
    bench(2.85, 12, -1.58);
    bench(-4.7, 16.9, 0.237);
    bench(-5.4, -2, 1.57);
  }
  function terrace(x, n) {
    const g = prop(x, n, 0),
      s = new Shapes(mat);
    for (const d of [-1, 1]) {
      s.tube(brass, d * 0.606, 0.43, 0, 0.24, 0.24, 0.087, 14);
      for (const k of [-1, 1]) {
        for (const i of [-1, 1])
          s.rod(
            brass,
            [d * 0.606 + 0.164 * k, 0.424, i * 0.124],
            [d * 0.606 + 0.208 * k, 0.026, i * 0.193],
            0.024,
          );
        s.rod(brass, [d * 0.8, 0.43, 0.129 * k], [d * 0.845, 0.862, 0.173 * k], 0.024);
      }
      s.oval(0xffb133, d * 0.845, 0.789, 0, 0.05, 0.219, 0.213);
    }
    s.tube(brass, 0, 0.741, 0, 0.448, 0.448, 0.066, 22);
    s.tube(iron, 0, 0.364, 0, 0.035, 0.061, 0.717);
    s.tube(iron, 0, 0.037, 0, 0.147, 0.265, 0.076);
    s.tube(cream, 0.17, 0.844, 0, 0.071, 0.051, 0.142);
    s.tube(0x954422, 0.17, 0.915, 0, 0.059, 0.059, 0.01);
    s.create(g);
    shade(g, shadow, 0, 0, 2.343, 1.159);
  }
  if (zone === 1) {
    terrace(-3.7, 3.7);
    terrace(-5.8, 2.35);
    for (const [x, n] of [
      [-2.243, 5.313],
      [-4.94, 5.23],
      [-2.5, 2.63],
      [-1.68, 8.61],
    ]) {
      const g = prop(x, n, 0),
        s = new Shapes(mat);
      s.tube(0xa46434, 0, 0.22, 0, 0.271, 0.192, 0.425, 8);
      s.tube(0xe7984e, 0, 0.407, 0, 0.292, 0.285, 0.117, 8);
      for (let i = 0; i < 14; i++) {
        const dx = Math.sin(i * 2.4) * 0.207,
          dz = Math.cos(i * 2.4) * 0.207;
        s.facet(i % 2 ? 0x5d851c : 0x679c2b, dx, 0.553, dz, 0.14, 0.14, 0.14);
        if (i % 2)
          s.facet(i % 3 ? 0xfd6485 : 0xffe49e, dx, 0.694 + rand() * 0.086, dz, 0.132, 0.126, 0.15);
      }
      s.create(g);
    }
  }
  const market = prop(4, 5.8, 1.43),
    stall = new Shapes(mat);
  const posts = [];
  for (const x of [-1.29, 1.29]) {
    for (const z of [-0.68, 0.68]) {
      const post = new Shapes(mat);
      post.tube(0xbb5023, 0, 1.176, 0, 0.045, 0.054, 2.352, 8);
      const mesh = post.create(market);
      mesh.position.set(x, 0, z);
      posts.push(mesh);
    }
  }
  stall.box(0xc5381b, 0, 0.376, 0.672, 2.621, 0.73, 0.454);
  for (const x of [-0.854, 0, 0.854]) stall.box(0xffcb91, x, 0.359, 0.914, 0.763, 0.527, 0.061);
  stall.box(0x9b3820, 0, 0.744, 0.676, 2.666, 0.111, 0.568);
  for (let j = 0; j < 9; j++) {
    const x = (j - 4) * 0.326,
      col = j % 2 ? cream : 0xe84628;
    for (const side of [-1, 1]) {
      stall.box(col, x, 2.539, 0.542 * side, 0.332, 0.081, 1.286, side * 0.545);
      stall.oval(col, x, 2.17, side * 1.071, 0.17, 0.222, 0.033);
    }
  }
  for (let j = 0; j < 3; j++) {
    const xx = j * 0.828 - 0.828;
    stall.box(0xc6762f, xx, 0.855, 0.676, 0.788, 0.16, 0.555);
    for (let k = 0; k < 6; k++)
      stall.box(0xe8a04f, xx + 0.129 * k - 0.323, 0.886, 0.965, 0.114, 0.185, 0.038);
    for (let k = 0; k < 11; k++) {
      const x = xx + ((k % 4) - 1.5) * 0.175 + (k >= 8 ? 0.083 : 0);
      const y = 0.981 + (k >= 8 ? 0.137 : 0),
        z = 0.562 + (Math.floor(k / 4) % 2) * 0.19;
      stall.facet([0xf32c1a, 0xffb900, 0x98bc2c][j], x, y, z, 0.117, 0.111, 0.109, rand(), rand());
      stall.facet(0x43772a, x + 0.016, y + 0.093, z, 0.054, 0.028, 0.029);
    }
  }
  stall.create(market);
  shade(market, shadow, 0, 0.46, 3.776, 1.49);
  if (zone === 1) {
    const water = new Shapes(mat);
    water.box(0xf1c49c, 5.9, 0.032, -12.5, 4.882, 0.064, 9.352);
    water.box(0x54c1d8, 5.9, 0.074, -12.5, 4.65, 0.048, 9.08);
    for (let j = 0; j < 74; j++)
      water.box(
        j % 2 ? 0x8ad9de : 0x68c9e3,
        4 + rand() * 3.9,
        0.105,
        -8.3 - rand() * 8.4,
        rand() * 0.51 + 0.09,
        0.012,
        0.036,
      );
    function railing(x, z, dir, count) {
      const pole = group(scene, x, 0, z),
        p = new Shapes(mat);
      pole.rotation.y = dir;
      for (let j = 0; j <= count; j++) {
        if (j % 2 === 0) {
          p.box(stone, j * 1.15, 0.53, 0, 0.21, 1.06, 0.21);
          p.box(cream, j * 1.15, 1.092, 0, 0.263, 0.084, 0.263);
        } else p.box(iron, j * 1.15, 0.53, 0, 0.081, 0.961, 0.081);
        if (j < count) {
          for (let k = 0; k < 2; k++) {
            p.rod(
              iron,
              [j * 1.15, 0.3 + 0.596 * k, 0],
              [1.15 + j * 1.15, 0.3 + 0.596 * (1 - k), 0],
              0.035,
              5,
            );
          }
        }
      }
      for (const y of [0.299, 0.904, 1.019])
        p.box(iron, count * 0.575, y, 0, count * 1.15, 0.061, 0.081);
      p.create(pole);
    }
    for (const x of [3.6, 8.2]) railing(x, -8, pi / 2, 8);
    for (const z of [-8, -17]) railing(3.6, z, 0, 4);
    water.create(scene, false);
    const metro = prop(-0.2, 20.5, 1.86),
      m = new Shapes(mat);
    m.box(0x51423d, 0, 0.161, 0, 3.56, 0.318, 2.87);
    for (const d of [-1, 1]) {
      m.box(stone, d * 1.732, 0.55, 0, 0.317, 1.095, 3.067);
      m.box(cream, d * 1.732, 1.149, 0, 0.36, 0.125, 3.133);
      m.tube(green, d * 1.732, 2.134, 1.331, 0.074, 0.076, 2.81, 12);
      m.oval(brass, d * 1.732, 3.56, 1.331, 0.12, 0.156, 0.12);
      for (const side of [-1, 1]) {
        m.rod(red, [d * 0.798, 3.04, 1.331], [d * 0.479, 4.08, 1.331], 0.139);
        m.rod(red, [d * 0.479, 4.08, 1.331], [0, 3.286, 1.331], 0.137);
      }
    }
    m.box(green, 0, 2.933, 1.331, 3.715, 0.191, 0.182);
    m.create(metro);
  }
  const update = (px, pz, cx, cz, blocks, player, partner, atMarket) => {
    for (const { base, radius } of obstacles) {
      if (base === market && zone !== 1 && zone !== 2) {
        base.visible = false;
        continue;
      }
      if (atMarket && base === market) {
        base.visible = true;
        continue;
      }
      const x = base.position.x,
        z = -base.position.z;
      base.visible = !(
        Math.hypot(cx - x, cz - z) < radius + 0.6 ||
        blocks(x, z, player, radius + 0.22) ||
        (partner && blocks(x, z, partner, radius + 0.26))
      );
    }
    // The camera travels at crown height. Hide the leaves it would be inside
    // of, so a facet never fills the screen. The trunk and shadow stay.
    for (const { base, mesh } of crowns) {
      mesh.visible = Math.hypot(cx - base.position.x, cz + base.position.z) > 2.6;
    }
    // Hide an individual canopy support if it crosses Valentina's face.
    for (const post of posts) {
      post.visible =
        !atMarket || !blocks(4 + post.position.x, 5.8 - post.position.z, partner, 0.35);
    }
    for (const base of facades) {
      const rot = base.rotation.y;
      base.visible =
        (cx - base.position.x) * Math.sin(rot) - (cz + base.position.z) * Math.cos(rot) > 0.1;
    }
    if (zone !== 1) return;
    walls[0].visible &&= pz < 6;
    walls[1].visible &&= px > -2;
    walls[2].visible &&= pz > 14;
  };
  market.visible = zone === 1 || zone === 2;
  return { tree, bench, lamp, wall, pavement, market, tower, rand, zone, update };
}
