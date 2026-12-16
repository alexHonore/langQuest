import { person } from './cast.js';
import { Shapes } from './shapes.js';
const pi = Math.PI,
  wood = 0x834733,
  gold = 0xf9ac28,
  navy = 0x253851,
  ivory = 0xffe8bb;
function actor(parent, mat, sh, i) {
  if (i === 1) return person(parent, mat, sh, 1);
  const k = i === 2 ? 'alina' : i === 3 ? 'zoya' : 'lev';
  const presets = {
    alina: [5, 2, 0, 5, 4, 'coat'],
    zoya: [9, 11, 4, 9, 7, 'cardigan'],
    lev: [7, 6, 4, 7, 3, 'knit'],
  };
  let [jacket, hair, color, hat, bands, outfit] = presets[k];
  const a = person(parent, mat, sh, 0, {
    sex: i === 4 ? 'male' : 'female',
    facialHair: i === 4 ? 'beard' : 'none',
    outfit,
    bottom: i === 3 ? 'skirt' : 'jeans',
    shoes: 'boots',
    skin: 0,
    hair,
    color,
    jacket,
    pants: [0, 0, 4, 1, 2][i],
    hasHat: false,
    glasses: i === 3,
    backpack: false,
    frames: 2,
    bag: 0,
    bands,
    scarf: 5,
  });
  const p = a.frame.children[0],
    head = p.children[0],
    f = new Shapes(mat),
    h = new Shapes(mat);
  if (i !== 3) {
    let col = i === 4 ? 0x8d1e35 : 0xf37018;
    h.oval(col, 0.025, 0.25, -0.004, 0.326, 0.11, 0.324, 0, 0, -0.121);
    h.tube(col, 0, 0.196, 0.023, 0.283, 0.287, 0.077, 22);
    h.oval(col, 0, 0.357, 0, 0.027, 0.031, 0.027);
    if (i === 4) h.oval(col, 0, 0.178, 0.239, 0.254, 0.031, 0.137);
    h.create(head, false);
  }
  if (i === 2) {
    f.round(navy, 0, 0.891, 0.3, 0.305, 0.174, 0.106);
    f.box(ivory, 0, 0.957, 0.312, 0.3, 0.041, 0.115);
    f.tube(0x172437, 0, 0.891, 0.371, 0.069, 0.07, 0.082, 14, pi / 2);
    f.oval(0x5477a2, 0, 0.891, 0.419, 0.047, 0.047, 0.012);
    for (let d of [-1, 1])
      f.rod(0x452520, [d * 0.137, 0.927, 0.302], [d * 0.194, 1.221, 0.131], 0.013);
  }
  if (i === 3) {
    for (let d of [-1, 1]) {
      f.round(gold, d * 0.15, 1.01, 0.216, 0.051, 0.435, 0.038, 0, 0, d * 0.071);
      for (let j = 0; j < 10; j++)
        f.box(wood, d * 0.15, 0.822 + j * 0.034, 0.24, 0.025, 0.006, 0.012);
    }
  }
  if (i === 4) {
    f.oval(0x8c969d, 0.171, 0.845, 0.267, 0.212, 0.212, 0.069);
    for (let j = 0; j < 5; j++)
      f.oval(
        navy,
        0.171 + 0.127 * Math.sin(j * pi * 0.4),
        0.845 + 0.127 * Math.cos(j * pi * 0.4),
        0.32,
        0.049,
        0.049,
        0.019,
      );
  }
  f.create(p, false);
  return a;
}

const people = {
  Lev: -4,
  Timur: ['suit', 3, 1, 6, 1, 0],
  Dmitri: 4,
  Vera: ['coat', 1, 0, 12, 0, 1],
  Misha: ['varsity', 3, 2, 8, 3, 0],
  Olga: 1,
  Dima: 2,
  Alina: -2,
  Boris: ['puffer', 2, 1, 15, 5, 0, 4, 'moustache', 6],
  Sonya: ['knit', 3, 3, 9, 1, 1],
  Valentina: 3,
  Rita: ['polo', 10, 0, 13, 5, 1],
  Karim: ['hoodie', 7, 3, 6, 1, 0, null, 'none', 3],
  Nina: ['cardigan', 7, 0, 14, 4, 1, 7],
  Oleg: ['overshirt', 4, 1, 7, 5, 0, 4, 'beard'],
  Zoya: -3,
  Anya: ['moto', 2, 0, 4, 7, 1],
  Sasha: ['varsity', 9, 2, 10, 1, 1],
  Lidia: ['suit', 11, 0, 1, 6, 1, 3],
  Pavel: ['coat', 7, 2, 0, 0, 0, null, 'moustache', 9],
};
Object.assign(people, {
  Inga: ['suit', 0, 1, 14, 1, 1, 6],
  Ruslan: ['varsity', 2, 2, 8, 0, 0, 1],
  Lena: ['overshirt', 5, 0, 12, 2, 1, 4],
  Felix: ['moto', 4, 4, 10, 1, 0, null, 'beard'],
  Maya: ['hoodie', 10, 2, 11, 1, 1, 7],
  Katya: ['suit', 3, 0, 11, 5, 1],
  Artem: ['puffer', 9, 1, 6, 0, 0, null, 'beard', 4],
  Bella: ['cardigan', 6, 3, 4, 0, 1, 4],
  Farid: ['overshirt', 5, 2, 15, 4, 0, 6, 'moustache'],
  Viktor: ['polo', 6, 0, 7, 2, 0, null, 'moustache'],
  Lada: ['coat', 9, 1, 0, 0, 1, 2],
  Yuri: ['polo', 8, 0, 6, 4, 0, null, 'beard'],
  Aida: ['knit', 2, 2, 14, 1, 1],
  Kolya: ['cardigan', 3, 1, 8, 4, 0, 9, 'moustache'],
  Dina: ['hoodie', 0, 0, 10, 8, 1],
  Polina: ['puffer', 11, 0, 3, 3, 1, null, 'none', 5],
  Denis: ['varsity', 8, 1, 15, 0, 0, null, 'moustache'],
  Nadia: ['polo', 1, 3, 13, 0, 1],
  Arsen: ['knit', 4, 2, 7, 1, 0, null, 'none', 0],
  Eva: ['moto', 10, 0, 2, 2, 1, 3],
  Marina: ['coat', 2, 1, 2, 0, 1],
  Ilya: ['suit', 8, 0, 7, 3, 0, 4],
  Roza: ['cardigan', 0, 2, 11, 4, 1, 5],
  Grisha: ['hoodie', 11, 1, 9, 2, 0, 4],
  Tanya: ['puffer', 7, 0, 0, 5, 1, null, 'none', 7],
});
export function resident(scene, mat, sh, id) {
  const name = id[0].toUpperCase() + id.slice(1),
    p = people[name];
  let a;
  if (typeof p === 'number') a = p < 0 ? actor(scene, mat, sh, -p) : person(scene, mat, sh, p);
  else {
    const [outfit, jacket, skin, hair, color, gender, frames, facialHair, hat] = p;
    const cfg = {
      sex: gender ? 'female' : 'male',
      facialHair: facialHair || 'none',
      outfit,
      bottom: 'jeans',
      shoes: 'boots',
      skin,
      hair,
      color,
      jacket,
      pants: 1,
      hasHat: !!hat,
      hat,
      glasses: !!frames,
      backpack: false,
      frames,
      bag: 0,
      bands: 2,
      scarf: 5,
      tie: 3,
    };
    a = person(scene, mat, sh, 0, cfg);
    if (['Timur', 'Katya', 'Marina'].includes(name)) {
      let f = new Shapes(mat);
      f.tube(0x163564, 0, 0.266, 0, 0.321, 0.255, 0.194, 20);
      f.oval(0x172342, 0, 0.175, 0.232, 0.248, 0.039, 0.146);
      f.tube(0xffbb25, 0, 0.19, 0.004, 0.281, 0.268, 0.038, 18);
      f.oval(0xffbf12, 0, 0.28, 0.296, 0.05, 0.052, 0.018);
      f.create(a.frame.children[0].children[0], false);
    }
  }
  return a;
}
