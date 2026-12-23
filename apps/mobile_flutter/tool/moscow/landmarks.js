import * as T from 'three';
import { Shapes, canvasMap, group, shade, sign } from './shapes.js';
const pi = Math.PI,
  ivory = 0xffe8bb,
  peach = 0xf9bd82,
  green = 0x57af97,
  navy = 0x253851,
  gold = 0xf9ac28,
  red = 0xec4734,
  wood = 0x834733,
  cream = 0xfff4d5,
  white = 0xfff4db,
  blue = 0x20407c,
  iron = 0x214759,
  brass = 0xfeb532,
  mint = 0x2496a1;
function flat(parent, w, h, x, y, z, fn) {
  let tx = canvasMap(768, Math.round((768 * h) / w), fn);
  let obj = new T.Mesh(
    new T.PlaneGeometry(w, h),
    new T.MeshBasicMaterial({ map: tx, alphaTest: 0.4 }),
  );
  obj.position.set(x, y, z);
  parent.add(obj);
  return obj;
}
function star(s, color, x, y, z, r, n = 5, th = 0.065) {
  const t = new T.Shape();
  for (let j = 0; j < 2 * n; j++) {
    let a = (pi * j) / n,
      b = (j % 2 ? (n == 4 ? 0.37 : 0.49) : 1) * r;
    t[j ? 'lineTo' : 'moveTo'](b * Math.sin(a), b * Math.cos(a));
  }
  t.closePath();
  s.part(
    new T.ExtrudeGeometry(t, {
      depth: th,
      bevelThickness: 0.008,
      bevelSize: 0.009,
      bevelSegments: 1,
    }),
    color,
    x,
    y,
    z,
    1,
    1,
    1,
  );
}
function boxOffice(parent, mat, shadow, snow) {
  const b = group(parent, 0.55, 0, -11),
    s = new Shapes(mat),
    m = new Shapes(new T.MeshBasicMaterial({ vertexColors: true }));
  s.box(green, 0, 2.8, -1.3, 8.6, 5.6, 2.6);
  s.box(0x68bfa5, 0, 3.18, -0.89, 5.1, 6.36, 2.1);
  s.box(ivory, 0, 5.63, -1.1, 8.8, 0.19, 2.65);
  s.box(ivory, 0, 6.4, -0.85, 5.35, 0.2, 2.35);
  for (let j = 0; j < 3; j++)
    s.box(
      j % 2 ? 0xeac097 : ivory,
      0,
      0.065 + j * 0.13,
      1.06 - j * 0.31,
      5.46 - j * 0.22,
      0.13,
      2.15 - 0.62 * j,
    );
  s.box(0x9c4b33, 0, 1.56, 0.22, 3.56, 2.56, 0.22);
  for (let j = -1.5; j <= 1.51; j++) {
    (snow ? m : s).box(snow ? 0xffbc6c : 0x4e6082, 0.872 * j, 1.74, 0.349, 0.748, 1.78, 0.052);
    s.box(0xefad57, 0.872 * j, 1.29, 0.39, 0.79, 0.06, 0.06);
    s.box(gold, 0.872 * j + (j % 2 < 0 ? 0.225 : -0.225), 1.4, 0.44, 0.047, 0.395, 0.068);
    s.box(navy, 1.01 * j, 3.83, 0.25, 0.904, 0.8, 0.12);
    s.box(snow ? 0xffb363 : 0x86b3c1, 1.01 * j, 3.84, 0.342, 0.807, 0.677, 0.08);
  }
  for (let d of [-1, 1]) {
    s.box(peach, 2.35 * d, 3.28, 0.252, 0.39, 6.13, 0.37);
    s.box(ivory, 2.35 * d, 3.21, 0.424, 0.226, 6.15, 0.065);
    for (let y of [0.67, 6.12]) s.box(ivory, 2.35 * d, y, 0.23, 0.56, 0.34, 0.54);
    s.box(ivory, d * 3.35, 2.24, 0.17, 1.35, 2.08, 0.19);
    s.box(d < 0 ? 0x4e64ad : 0xe45533, d * 3.35, 2.24, 0.283, 1.19, 1.92, 0.067);
    s.oval(gold, d * 3.35, 2.4, 0.323, 0.49, 0.49, 0.023);
    star(s, d > 0 ? 0x7f1726 : navy, d * 3.35, 2.4, 0.353, 0.44);
    for (let n = 0; n < 3; n++)
      s.box(ivory, d * 3.35, 1.55 + n * 0.105, 0.34, 0.51 + n * 0.16, 0.046, 0.05);
    s.tube(peach, d * 2.98, 0.34, 1.1, 0.421, 0.268, 0.67, 10);
    for (let n = 0; n < 12; n++) {
      let x = d * 2.98 + 0.352 * Math.sin(n * 2.4),
        z = 1.1 + 0.324 * Math.cos(n * 2.4);
      s.facet(0x507648, x, 0.69, z, 0.22, 0.24, 0.194);
      s.facet(n % 2 ? 0xf1546b : 0xffb274, x, 0.84 + 0.06 * Math.sin(n), z, 0.16, 0.153, 0.143);
    }
  }
  s.round(0xd07842, 0, 3.01, 0.74, 5.46, 0.33, 1.6);
  s.round(ivory, 0, 3.14, 0.758, 5.55, 0.18, 1.662);
  for (let i = -8; i < 9; i++) m.oval(0xfff0a6, i * 0.301, 2.964, 1.55, 0.082, 0.082, 0.064);
  star(m, 0xffcf36, 0, 6.18, 0.412, 0.542);
  flat(b, 4.33, 1.21, 0, 5.04, 0.379, (c, w, h) => {
    c.font = '900 190px Arial,sans-serif';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillStyle = '#973130';
    c.fillText(sign('ИСКРА'), w / 2, h / 2 + 19, w - 25);
    c.fillStyle = snow ? '#ff6743' : '#f1392d';
    c.fillText(sign('ИСКРА'), w / 2, h / 2 + 7, w - 25);
  });
  if (!snow) {
    const u = group(b, 1.44, 0.39, 1.59);
    u.rotation.z = -0.24;
    const f = new Shapes(mat);
    f.tube(0x2845a9, 0, 0.54, 0, 0.177, 0.034, 0.94, 9);
    f.rod(wood, [0, 0, 0], [0, 1.188, 0], 0.03);
    f.ring(wood, 0.086, 1.188, 0, 0.087, 0.112, 0.026);
    star(f, cream, 0, 0.782, 0.15, 0.102, 4, 0.01);
    f.create(u);
  } else {
    s.box(0xc4163d, 0, 0.014, 5, 2, 0.02, 5.95);
    for (let d of [-1, 1])
      for (let j = 0; j < 4; j++) {
        let x = d * 1.13,
          z = 2.58 + 1.49 * j;
        s.tube(gold, x, 0.46, z, 0.037, 0.048, 0.86);
        s.oval(gold, x, 0.912, z, 0.086, 0.086, 0.086);
        s.tube(gold, x, 0.061, z, 0.088, 0.181, 0.106);
        if (j < 3)
          for (let u = 0; u < 10; u++) {
            const knot = (k) => [x, 0.83 - 0.209 * Math.sin((k * pi) / 10), z + (1.49 * k) / 10];
            s.rod(red, knot(u), knot(u + 1), 0.036);
          }
      }
  }
  s.create(b);
  m.create(b, false);
  shade(b, shadow, 0, 1.33, 8.6, 3.83);
}
function tram(sc, mat) {
  // Parked 1.8 m up its rails from the square: its nose used to reach into
  // the walkable corner, through the stall the learner builds there.
  const t = group(sc, -4.742, 0, -10.947);
  t.rotation.y = 0.118;
  let s = new Shapes(mat);
  s.round(red, 0, 0.85, 0, 1.86, 1.27, 6);
  s.round(ivory, 0, 1.991, 0, 1.884, 1.29, 6);
  for (let d of [-1, 1]) {
    s.round(navy, 0.422 * d, 2, 2.993, 0.778, 0.92, 0.082);
    s.oval(0xffe17a, 0.479 * d, 1.091, 3.003, 0.142, 0.142, 0.062);
    for (let j = -2; j <= 2; j++) s.round(0x466283, 0.95 * d, 2, j * 1.056, 0.063, 0.92, 0.915);
    s.box(navy, d * 0.61, 0.012, 0, 0.058, 0.014, 22);
    s.box(navy, d * 0.61, 4.033, 0, 0.017, 0.015, 22);
  }
  s.round(0x55535a, 0, 2.734, 0, 1.866, 0.224, 6);
  s.round(navy, 0, 0.28, 2.913, 1.88, 0.217, 0.46);
  s.rod(0x413446, [0, 2.835, 0], [0, 3.72, 1.08], 0.042);
  s.rod(navy, [0, 3.72, 1.08], [0, 4.031, 0.64], 0.035);
  s.create(t);
}
export function fitting(parent, mat, shadow) {
  const s = new Shapes(mat),
    b = group(parent, 0, 0, -2.22);
  s.box(0x86b9a3, 0, 2, -0.2, 7.2, 5, 0.4);
  s.box(0xffe4c6, 0, 4.18, 3.6, 9, 0.12, 12);
  for (let k = 0; k < 5; k++) s.box(wood, 0, 4.046, 0.08 + 2 * k, 7, 0.14, 0.126);
  for (let d of [-1, 1]) s.box(0x6ea997, d * 3.4, 2, 3, 0.31, 5, 6);
  for (let j = -5; j <= 5; j++)
    s.box(j % 2 ? 0xd78551 : 0xc27246, j * 0.58, -0.039, 1, 0.574, 0.084, 10);
  for (let j = 0; j < 8; j++) s.box(wood, 0, 0.128 + j * 0.136, 0.079, 7, 0.12, 0.14);
  s.box(0xc87936, 0, 1.217, 0.13, 7, 0.131, 0.2);
  s.box(0x89402b, -1.012, 2.25, 0.084, 1.9, 2.17, 0.2);
  const c = [0xd53645, 0xf1ad12, 0x0c9786, 0x3c80c0, 0xffe1ac, 0xa26296];
  for (let j = 0; j < 4; j++) {
    s.box(0xda8847, -1.012, 1.24 + 0.55 * j, 0.351, 2.04, 0.086, 0.666);
    for (let k = 0; k < 6; k++) {
      let x = -1.802 + k * 0.312,
        y = 1.484 + 0.55 * j;
      for (let d of [-1, 1]) s.tube(0xffcf91, x, y + d * 0.161, 0.397, 0.125, 0.125, 0.05);
      s.tube(c[(k + j) % 6], x, y, 0.397, 0.097, 0.092, 0.298);
    }
  }
  s.box(ivory, 1.13, 2.56, 0.08, 1.97, 2.41, 0.21);
  for (let d of [-1, 1])
    for (let e of [-1, 1])
      s.box(
        d > 0 ? 0xb7daeb : 0x96c5e5,
        1.13 + d * 0.468,
        2.56 + e * 0.562,
        0.19,
        0.85,
        1.05,
        0.035,
      );
  s.box(peach, 1.13, 1.36, 0.234, 2.14, 0.119, 0.427);
  for (let j = 0; j < 4; j++) {
    s.round(c[j + 1], 1.27, 1.476 + j * 0.115, 0.34, 0.83, 0.107, 0.325);
  }
  s.tube(0xc46238, 0.446, 1.56, 0.332, 0.139, 0.087, 0.26);
  for (let j = 0; j < 6; j++)
    s.facet(
      0x399051,
      0.446 + 0.146 * Math.sin(j * 3),
      1.76 + j * 0.032,
      0.368,
      0.109,
      0.182,
      0.106,
      j,
      j * 0.64,
    );
  for (let x of [-0.94, 0.957]) {
    s.tube(navy, x, 3.76, 1.4, 0.016, 0.016, 1.6);
    s.tube(0x006d61, x, 2.916, 1.4, 0.109, 0.402, 0.321, 14);
    s.oval(0xffdb6e, x, 2.743, 1.4, 0.155, 0.118, 0.155);
  }
  s.box(0xaa592a, 0, 0.365, 2.882, 4.32, 0.73, 0.74);
  s.round(0xe4924d, 0, 0.746, 2.888, 4.44, 0.126, 0.83);
  s.box(0x235cd1, -0.277, 0.813, 2.887, 0.622, 0.023, 0.86);
  s.box(0x2053b1, -0.277, 0.542, 3.323, 0.622, 0.548, 0.024);
  star(s, cream, -0.28, 0.581, 3.344, 0.156, 4, 0.016);
  // vintage sewing machine
  s.round(navy, -1.038, 0.84, 2.89, 0.668, 0.07, 0.39);
  s.round(0x1a2835, -1.2, 1.013, 2.873, 0.152, 0.364, 0.21);
  s.round(0x122331, -0.99, 1.182, 2.87, 0.548, 0.142, 0.18);
  s.tube(navy, -0.774, 1.095, 2.87, 0.09, 0.07, 0.181);
  s.tube(0xb5babe, -0.774, 0.935, 2.87, 0.008, 0.009, 0.14);
  s.oval(0x102233, -1.304, 1.168, 2.87, 0.039, 0.148, 0.148);
  s.box(gold, -1, 1.21, 2.966, 0.33, 0.02, 0.013);
  s.tube(red, -1.12, 1.321, 2.88, 0.049, 0.048, 0.132);
  s.create(b, false);
  shade(b, shadow, -1, 0.875, 1.25, 0.52);
}

export function historic(scene, mat, shadow, e, snow) {
  const { market, tower } = e;
  tower.position.x = -6.6;
  if (e.zone === 2) {
    market.position.set(2.677, 0, -6.76);
    market.rotation.y = -1.256;
    for (let j = 0; j < 4; j++) {
      const m = market.clone();
      m.position.set(j % 2 ? 2.924 : -2.91, 0, -(j % 2 ? 10.63 : 6.78) - Math.floor(j / 2) * 4);
      m.rotation.y = j % 2 ? -1.4 : 1.37;
      scene.add(m);
    }
    let c = new Shapes(mat);
    c.box(0xffb35b, 0, 4, -17, 3.41, 9, 2.46);
    c.box(0xcc7b49, 0, 1.37, -15.6, 3.45, 2.74, 0.51);
    for (let x of [-0.61, 0.61]) {
      c.round(0x354273, x, 1.45, -15.332, 1.176, 2.8, 0.27);
      c.box(0xdb8f54, x, 1.1, -15.141, 1.16, 0.107, 0.13);
      c.box(0xedaf5e, x, 1.24, -15.054, 0.077, 0.25, 0.132);
      c.box(0x244568, x, 4.162, -15.738, 0.862, 1.44, 0.239);
      c.box(0xffbc74, x, 4.16, -15.561, 0.65, 1.23, 0.126);
    }
    c.box(0xffcd81, 0, 3.06, -15.674, 3.838, 0.311, 0.972);
    c.box(ivory, 0, 5.16, -15.77, 3.488, 0.12, 0.498);
    c.box(ivory, 0, 8.389, -17, 3.8, 0.38, 2.795);
    c.tube(0x244075, 0, 10, -17, 0.035, 2.635, 3.056, 4, 0, 0.778);
    c.oval(gold, 0, 11.622, -17, 0.153, 0.219, 0.153);
    c.oval(ivory, 0, 6.65, -15.643, 1.16, 1.16, 0.215);
    c.ring(0x692f27, 0, 6.65, -15.552, 1.13, 1.13, 0.093);
    for (let i = 0; i < 12; i++) {
      const a = (i * pi) / 6;
      c.oval(
        navy,
        0.893 * Math.sin(a),
        6.65 + 0.893 * Math.cos(a),
        -15.461,
        0.045,
        0.084,
        0.034,
        0,
        0,
        -a,
      );
    }
    c.rod(navy, [0, 6.65, -15.37], [-0.429, 7.293, -15.37], 0.067);
    c.rod(navy, [0, 6.65, -15.37], [0.863, 6.65, -15.37], 0.047);
    c.create(scene);
  } else {
    boxOffice(scene, mat, shadow, snow);
    tram(scene, mat);
  }
}
export function panel(parent, x, y, z, w, h, txt, bg, fg) {
  let img = canvasMap(1024, Math.floor((1024 * h) / w), (c, W, H) => {
    c.fillStyle = bg;
    c.fillRect(0, 0, W, H);
    c.fillStyle = fg;
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.font = 'bold ' + H * 0.71 + 'px Arial';
    c.fillText(sign(txt), W / 2, H * 0.55, W * 0.92);
  });
  let mesh = new T.Mesh(new T.PlaneGeometry(w, h), new T.MeshBasicMaterial({ map: img }));
  mesh.position.set(x, y, z);
  parent.add(mesh);
}
export function riverside(scene, mat, e) {
  const { tree, bench, wall, lamp, tower, rand, pavement } = e;
  const orbital = e.zone === 4,
    near = false;
  for (let d of [-1, 1]) {
    wall(d * 6, 23, 0, 6, 0xe89c66, 2);
    wall(d * 8, 13, 0, 4, 0xf6be7d, 1);
  }
  if (orbital) {
    tower.position.x = 7;
    scene.fog.density = 0.017;
    for (let d of [-1, 1]) {
      lamp(2.431 * d, 3.32);
      tree(4.72 * d, 4.67);
      tree(6.22 * d, 9.1);
      bench(2.89 * d, 5.54, -1.4 * d);
    }
    const b = group(scene, 0.53, 0, -12.68),
      s = new Shapes(mat);
    s.tube(white, 0, 1.94, 0, 4.12, 4.12, 3.88, 32);
    s.tube(blue, 0, 3.62, 0, 4.19, 4.19, 0.48, 32);
    s.oval(mint, 0, 3.92, 0, 3.96, 3.69, 3.96);
    for (let j = 0; j < 24; j++) {
      let a = (pi * j) / 12,
        u = Math.sin(a),
        v = Math.cos(a);
      s.box(0x41768e, u * 4.067, 1.86, v * 4.067, 0.868, 2.621, 0.159, 0, a);
      s.box(apricot(), u * 4.13, 1.81, v * 4.13, 1.06, 0.09, 0.103, 0, a);
    }
    function apricot() {
      return 0xf6c497;
    }
    for (let j = 0; j < 12; j++) {
      const pt = (k) => [
        3.968 * Math.sin((j * pi) / 6) * Math.cos((k * pi) / 20),
        3.93 + 3.69 * Math.sin((k * pi) / 20),
        3.968 * Math.cos((j * pi) / 6) * Math.cos((k * pi) / 20),
      ];
      for (let k = 0; k < 10; k++) s.rod(white, pt(k), pt(k + 1), 0.056);
    }
    s.tube(white, 0, 3.985, 0, 4.24, 4.24, 0.19, 36);
    s.tube(white, 0, 7.56, 0, 0.549, 0.58, 0.27, 18);
    s.rod(amber(), [0, 7.6, 0], [0, 8.47, 0], 0.065);
    s.oval(amber(), 0, 8.5, 0, 0.143, 0.143, 0.143);
    function amber() {
      return 0xffb614;
    }
    s.round(blue, 0, 3.32, 4.054, 4.36, 0.84, 1.71);
    panel(b, 0, 3.348, 4.93, 4.25, 0.719, 'ПЛАНЕТАРИЙ', '#213e82', '#ffecaa');
    for (let d of [-1, 1]) {
      s.box(0x2e4b65, d * 0.57, 1.52, 4.15, 1.14, 3.04, 0.214);
      s.box(0x65abbb, d * 0.57, 1.71, 4.27, 1.031, 2.21, 0.056);
      s.rod(brass, [d * 0.15, 0.99, 4.42], [d * 0.15, 1.65, 4.42], 0.039);
      s.tube(apricot(), d * 1.879, 1.5, 4.42, 0.108, 0.132, 3.1);
    }
    s.create(b);
    const r = group(scene, -3.31, 0, -8.55),
      u = new Shapes(mat);
    u.tube(0xe7eff5, 0, 4.55, 0, 0.499, 0.51, 6.01, 18);
    u.tube(red, 0, 8.35, 0, 0.016, 0.501, 1.72, 18);
    u.tube(red, 0, 6.7, 0, 0.507, 0.504, 0.35, 18);
    u.tube(blue, 0, 1.67, 0, 0.505, 0.505, 0.69, 18);
    for (let d of [-1, 1]) {
      u.tube(white, d * 0.623, 2.16, 0, 0.241, 0.399, 3.1);
      u.tube(red, d * 0.623, 3.95, 0, 0.013, 0.248, 0.541);
      u.tube(red, d * 0.623, 0.93, 0, 0.407, 0.41, 0.39);
      u.tube(iron, d * 0.623, 0.45, 0, 0.23, 0.322, 0.5);
    }
    for (let k = 0; k < 3; k++) {
      u.oval(blue, 0, 4.866 + k * 0.585, 0.492, 0.19, 0.19, 0.039);
      u.ring(brass, 0, 4.866 + k * 0.585, 0.551, 0.208, 0.208, 0.023);
    }
    u.tube(iron, 0, 0.169, 0, 1.327, 1.47, 0.337, 16);
    u.create(r);
    const planet = group(scene, 2.15, 0, -6.52),
      p = new Shapes(mat);
    p.tube(iron, 0, 0.71, 0, 0.08, 0.096, 1.39);
    p.tube(blue, 0, 0.194, 0, 0.521, 0.63, 0.382);
    p.oval(brass, 0, 1.67, 0, 0.69, 0.69, 0.69);
    p.ring(ivory(), 0, 1.67, 0, 1.144, 1.136, 0.056, 1.31);
    p.oval(red, -0.941, 1.84, 0.48, 0.134, 0.134, 0.134);
    p.create(planet);
    function ivory() {
      return 0xfce2a5;
    }
  } else {
    tower.position.x = 5.3;
    pavement.position.z = near ? 20 : 15.1;
    const c = new Shapes(mat);
    let line = near ? 1.079 : 5.96;
    c.box(0x219dcc, 0, -0.63, -13, 51, 0.18, 33);
    for (let j = 0; j < 350; j++)
      c.box(
        [0x75d4e1, 0xffe6bd, 0x167aa9][j % 3],
        (rand() - 0.5) * 27,
        -0.52,
        -rand() * 14 - line,
        0.14 + rand() * 0.94,
        0.028,
        0.054,
      );
    c.box(0xe5aa76, 0, -0.407, -line + 2.98, 19, 0.805, 6);
    c.box(0xffdc9f, 0, 0.018, -line + 0.11, 19, 0.06, 0.278);
    for (let x = -6; x <= 6; x++) {
      if (!near && [0, 1, 2].includes(x)) continue;
      c.tube(iron, x, 0.509, -line + 0.17, 0.051, 0.057, 1.03, 9);
      c.oval(brass, x, 1.036, -line + 0.17, 0.084, 0.084, 0.084);
      if (x !== -1 || near) {
        for (let y of [0.454, 0.96])
          c.rod(iron, [x, y, -line + 0.17], [x + 1, y, -line + 0.17], 0.035);
      }
    }
    for (let d of [-1, 1]) {
      tree(d * 4.08, 3.28);
      lamp(d * 2.091, 3.47);
      bench(d * 3.09, 2.13, -d * 1.46);
    }
    const arch = new Shapes(mat);
    for (let j = -1; j <= 1; j++) {
      arch.box(0xeecb97, j * 6, 1.915, -17, 6.1, 0.476, 1.34);
      arch.box(white, j * 6, 2.27, -17, 6.07, 0.112, 1.42);
      for (let k = 0; k < 19; k++)
        arch.box(iron, j * 6 - 2.98 + k * 0.326, 2.56, -17, 0.038, 0.608, 0.074);
      arch.box(iron, j * 6, 2.862, -17, 6.08, 0.078, 0.075);
      arch.tube(0xefba80, j * 6 - 3, 0.631, -17, 0.546, 0.72, 2.285);
      for (let i = 0; i < 18; i++) {
        let pt = (n) => [
          j * 6 + 2.58 * Math.cos((pi * n) / 18),
          0.075 + 1.651 * Math.sin((pi * n) / 18),
          -16.585,
        ];
        arch.rod(white, pt(i), pt(i + 1), 0.165);
      }
    }
    arch.create(scene);
    c.create(scene, false);
    const boat = group(scene, near ? 0.125 : 0.723, 0, -line - 2.34),
      s = new Shapes(mat);
    s.round(blue, 0, -0.136, 0, 8.31, 0.93, 2.78);
    s.round(red, 0, 0.211, 0, 8.41, 0.257, 2.85);
    s.round(white, 0, 0.41, 0, 8.43, 0.246, 2.93);
    for (let j = 0; j <= 1; j++) {
      let size = 6.55 - j * 1.08,
        h = 1.084 + 1.34 * j;
      s.round(white, 0.04, h, 0, size, 1.27, 2.223);
      s.round(0xf9dfa0, 0.04, h + 0.737, 0, size + 0.52, 0.149, 2.551);
      for (let k = 0; k < 8 - j * 2; k++) {
        let x = (k - (7 - j * 2) / 2) * 0.776;
        s.round(0x266484, x, h + 0.018, 1.12, 0.64, 0.764, 0.094);
        s.box(0x8fdbe4, x, h + 0.22, 1.174, 0.634, 0.222, 0.029);
      }
      for (let m = 0; m < 20; m++)
        s.rod(iron, [-3.8 + m * 0.4, 0.483, 1.388], [-3.8 + m * 0.4, 1.204, 1.388], 0.021);
    }
    s.rod(brass, [-3.8, 1.2, 1.388], [3.79, 1.2, 1.388], 0.039);
    s.rod(iron, [0.55, 3.06, 0], [0.55, 4.72, 0], 0.036);
    for (let j = 0; j < 3; j++)
      s.box([white, 0x2957a8, red][j], 1.05, 4.629 - j * 0.19, 0, 1.02, 0.19, 0.048);
    for (let d of [-1, 1]) {
      s.ring(red, d * 2.39, 0.899, 1.487, 0.333, 0.33, 0.08);
      s.tube(red, d * 1.72, 3.559, 0, 0.272, 0.304, 0.925);
      s.tube(blue, d * 1.72, 3.975, 0, 0.289, 0.289, 0.184);
    }
    s.create(boat);
    if (!near) {
      let t = new Shapes(mat);
      t.tube(iron, -1.031, 1.55, -5.331, 0.044, 0.054, 3.1);
      t.round(white, -1.031, 2.74, -5.331, 2, 0.678, 0.123);
      t.create(scene);
      panel(scene, -1.031, 2.74, -5.248, 1.912, 0.592, 'ПРИЧАЛ  3', '#1c4371', '#ffffff');
    }
  }
}
