import { Shapes, group, shade } from './shapes.js';

const cream = 0xfff4df,
  ink = 0x281522,
  white = 0xffffff;
const hairTints = [
  0x4f2a23, 0x261b24, 0xb8522a, 0xedab47, 0xaea1a2, 0x895139, 0xf2d8a7, 0x5c3877, 0xdd6098,
  0x265179,
];
const jacketTints = [
  0x892595, 0xe8532f, 0x008e91, 0x385887, 0x343444, 0xe88e15, 0xf7efdf, 0x263025, 0x9b4d2e,
  0xbd2342, 0xe9789a, 0x80b7e9,
];
const trouserTints = [
  0x344d8a, 0x302c40, 0xbd8346, 0x465c47, 0x78334e, 0xf7ebcc, 0x161b27, 0x80a9cd, 0x918894,
  0x734538, 0x6250ac, 0xbf3149,
];
const skinTints = [0xffcfab, 0xf2ab73, 0xca7d4c, 0x9f5633, 0x6e3622, 0x4a251c];
const accent = [
  0xffac0a, 0x6487fa, 0x139679, 0xdb342f, 0x272330, 0xfff4df, 0x244380, 0x8042b0, 0xe65b94,
  0x687349, 0x85432b, 0x9495a7,
];
function tint(colour, gain) {
  const channel = (bit) => Math.min(255, Math.round(((colour >> bit) & 255) * gain));
  return (channel(16) << 16) | (channel(8) << 8) | channel(0);
}

// All locks and ties are baked into the existing head mesh. For a hat,
// keep the crown underneath the ribbing and move tied hair to the nape.
function hairCut(shape, { style, hair, hat, band, skin }) {
  const bare = hat === undefined;
  const low = tint(hair, 0.76);
  const high = tint(hair, 1.14);
  if (style === 6 || style === 15) {
    const fade = ((hair & 0xfefefe) >> 1) + ((skin & 0xfefefe) >> 1);
    shape.oval(fade, 0, 0.06, -0.05, 0.244, 0.212, 0.208);
    if (style === 6) {
      shape.oval(hair, 0, 0.171, -0.03, 0.25, 0.133, 0.23);
      shape.oval(hair, 0, 0.213, 0.097, 0.218, 0.092, 0.127);
      if (bare) {
        for (let i = -3; i <= 3; i++) {
          shape.oval(
            i % 2 ? high : hair,
            i * 0.053,
            0.26 - i * i * 0.005,
            0.043,
            0.061,
            0.056,
            0.131,
            -0.17,
          );
        }
      }
    } else {
      for (let i = -3; i <= 3; i++) {
        const y = 0.298 - i * i * 0.019;
        if (bare || Math.abs(i) === 3)
          shape.oval(
            i % 2 ? hair : low,
            0,
            y,
            0.069 * i,
            0.076,
            bare ? 0.139 : 0.06,
            0.069,
            i * 0.24,
          );
      }
      shape.oval(hair, 0, 0.008, -0.212, 0.065, 0.196, 0.045);
    }
    return;
  }

  shape.oval(hair, 0, 0.089, -0.08, 0.258, 0.231, 0.205);
  for (const d of [-1, 1]) shape.oval(hair, d * 0.218, 0.082, 0.038, 0.044, 0.107, 0.082);
  if (style === 7) {
    shape.oval(hair, 0.114, bare ? 0.185 : 0.104, 0.157, 0.122, 0.064, 0.087, 0, 0.4, -0.4);
    for (let i = 0; i < 3; i++) {
      shape.oval(
        i === 1 ? high : hair,
        -0.066,
        (bare ? 0.184 : 0.122) + i * 0.04,
        0.162 - i * 0.036,
        0.188,
        0.054,
        0.068,
        0,
        -0.26,
        0.39,
      );
    }
  } else if (style === 8) {
    shape.oval(hair, 0, 0.124, -0.121, 0.245, 0.164, 0.173);
    shape.oval(hair, 0, bare ? 0.239 : 0.146, 0.135, 0.219, bare ? 0.11 : 0.046, 0.094);
    if (bare) {
      for (let i = 0; i < 3; i++)
        shape.oval(
          i === 1 ? high : hair,
          -0.012 + i * 0.012,
          0.321 - i * 0.013,
          0.113 - i * 0.086,
          0.193 - i * 0.018,
          0.102,
          0.106,
          -0.3,
          0.08,
          0.164,
        );
    }
  } else if (style === 9) {
    // Tightly clustered, overlapping tufts give the afro its rounded contour.
    shape.oval(hair, 0, bare ? 0.118 : -0.014, -0.106, 0.342, bare ? 0.312 : 0.168, 0.262);
    const n = bare ? 18 : 12;
    for (let i = 0; i < n; i++) {
      const a = (i * 2 * Math.PI) / n;
      // Leave the space in front of the frames and eyes clear.
      if (Math.cos(a) > -0.55)
        shape.oval(
          i % 3 === 0 ? low : hair,
          0.291 * Math.sin(a),
          (bare ? 0.077 : -0.042) + 0.027 * Math.sin(i * 6.89),
          -0.196 * Math.cos(a),
          0.088,
          bare ? 0.134 : 0.104,
          0.094,
        );
      if (bare)
        shape.oval(
          i % 4 === 0 ? high : hair,
          0.256 * Math.sin(a),
          0.276 + 0.027 * Math.sin(i * 2.2),
          -0.194 * Math.cos(a),
          0.103,
          0.125,
          0.106,
        );
    }
    if (bare)
      for (let i = -2; i <= 2; i++)
        shape.oval(hair, 0.09 * i, 0.356 - 0.018 * i * i, 0, 0.104, 0.106, 0.152);
  } else if (style === 10) {
    for (let i = 0; i < 16; i++) {
      const a = (i * Math.PI) / 8,
        x = 0.236 * Math.sin(a),
        z = 0.211 * Math.cos(a);
      const length = 0.194 + 0.041 * Math.sin(i * 11) - 0.093 * Math.cos(a);
      const top = [x * 0.83, bare ? 0.212 : 0.146, z * 0.84];
      const fringe = Math.cos(a) > 0.53;
      const tip = [x * 1.083, fringe ? 0.154 + 0.016 * Math.cos(i * 4) : 0.135 - length, z * 1.073];
      shape.rod(i % 3 === 0 ? high : hair, top, tip, 0.042, 8);
      shape.oval(hair, ...tip, 0.043, 0.047, 0.043);
      if (bare) shape.oval(hair, x * 0.58, 0.257, z * 0.55, 0.069, 0.064, 0.104, 0, a);
    }
  } else if (style === 11 || style === 13) {
    const pair = style === 13;
    for (const d of pair ? [-1, 1] : [0]) {
      const x = d * (bare ? 0.226 : 0.258),
        y = bare ? (pair ? 0.237 : 0.34) : -0.018,
        z = bare ? -0.121 : -0.199;
      shape.oval(band, x * 0.89, y - 0.081, z * 0.98, 0.117, 0.057, 0.135, 0, 0, -d * 0.3);
      shape.oval(hair, x, y, z, 0.141, 0.126, 0.143);
      shape.oval(high, x - 0.015, y + 0.026, z - 0.036, 0.119, 0.109, 0.122);
    }
    for (const d of [-1, 1])
      shape.oval(hair, d * 0.117, 0.182, 0.136, 0.137, 0.059, 0.089, 0, 0.17 * d, -d * 0.34);
  } else if (style === 12 || style === 14) {
    const straight = style === 14;
    shape.round(hair, 0, -0.139, -0.196, 0.555, 0.57, 0.206, -0.08);
    if (straight) shape.round(hair, 0, 0.192, 0.169, 0.393, 0.156, 0.11);
    for (const d of [-1, 1]) {
      if (straight) {
        shape.oval(hair, 0.236 * d, -0.125, 0.023, 0.071, 0.338, 0.121, 0, 0, d * 0.067);
        shape.round(hair, 0.233 * d, -0.157, -0.048, 0.126, 0.552, 0.217);
        shape.oval(high, 0.235 * d, -0.075, 0.124, 0.017, 0.25, 0.014);
      } else {
        for (let i = 0; i < 5; i++) {
          shape.oval(
            i % 2 ? high : hair,
            d * (0.237 + 0.026 * (i % 2)),
            0.102 - i * 0.123,
            0.065,
            0.081,
            0.136,
            0.096,
            0,
            0.19 * d,
            (i % 2 ? -0.5 : 0.44) * d,
          );
          shape.oval(
            hair,
            d * (0.231 + 0.023 * (i % 2)),
            0.056 - i * 0.111,
            -0.147,
            0.108,
            0.135,
            0.098,
          );
        }
        shape.oval(hair, d * 0.116, 0.202, 0.16, 0.156, 0.064, 0.063, 0, 0.32 * d, -d * 0.4);
      }
    }
    for (let i = -3; i <= 3; i++)
      shape.oval(
        i % 2 === 0 ? hair : low,
        i * 0.077,
        -0.186,
        -0.281,
        0.06,
        0.28 + 0.024 * Math.cos(i),
        0.046,
        -0.094,
        0,
        i * 0.023,
      );
  }
}

function face(shape, lips, opts) {
  const {
    skin,
    hair,
    curls,
    hat,
    glasses,
    beard,
    older,
    style,
    female,
    male,
    frames,
    band,
    moustache,
  } = opts;
  shape.oval(skin, 0, 0, 0, 0.237, 0.278, 0.224);
  shape.oval(skin, 0, -0.087, 0.042, male ? 0.238 : female ? 0.211 : 0.225, 0.186, 0.199);
  if (male) shape.oval(skin, 0, -0.149, 0.02, 0.217, 0.127, 0.189);
  for (const side of [-1, 1]) {
    shape.oval(skin, side * 0.228, -0.051, 0.009, 0.057, 0.071, 0.041);
    shape.oval(0xcb6745, side * 0.239, -0.053, 0.042, 0.021, 0.033, 0.006);
    const x = side * 0.094;
    shape.oval(0x552416, x, 0.009, 0.207, 0.058, 0.056, 0.021, 0, side * 0.29, -side * 0.08);
    shape.oval(cream, x, 0.003, 0.21, 0.057, 0.052, 0.024, 0, side * 0.29);
    shape.oval(0x733621, x - 0.005 * side, 0.003, 0.228, 0.039, 0.045, 0.011, 0, side * 0.27);
    shape.oval(0x200d0a, x - 0.006 * side, 0.005, 0.236, 0.029, 0.033, 0.009, 0, side * 0.27);
    shape.oval(white, x - 0.006 * side - 0.012, 0.022, 0.246, 0.01, 0.011, 0.004);
    shape.oval(
      hair,
      x,
      0.092,
      0.199,
      male ? 0.066 : 0.057,
      male ? 0.025 : female ? 0.012 : 0.016,
      0.016,
      0,
      side * 0.25,
      -side * (female ? 0.26 : 0.14),
    );
    if (female) {
      shape.rod(ink, [side * 0.133, 0.032, 0.209], [side * 0.164, 0.056, 0.191], 0.009);
      shape.rod(ink, [side * 0.141, 0.018, 0.204], [side * 0.175, 0.035, 0.18], 0.008);
    }
    if (glasses) {
      shape.ring(frames ?? 0x38282e, x, 0.002, 0.253, 0.088, 0.084, 0.009);
      shape.rod(frames ?? 0x402228, [side * 0.18, 0.01, 0.247], [side * 0.24, 0, 0.01], 0.009);
    }
  }
  if (glasses) shape.rod(frames ?? ink, [-0.015, 0.004, 0.25], [0.015, 0.004, 0.25], 0.008);
  if (beard) {
    shape.oval(hair, 0, -0.15, 0.088, 0.213, 0.146, 0.161);
    for (const side of [-1, 1]) shape.oval(hair, 0.198 * side, -0.096, 0.065, 0.043, 0.105, 0.07);
  }
  if (moustache) {
    for (const d of [-1, 1])
      shape.oval(
        hair,
        d * 0.053,
        -0.089,
        beard ? 0.255 : 0.239,
        0.061,
        0.021,
        0.02,
        0,
        d * 0.22,
        -d * 0.246,
      );
  }
  // The smile follows the curvature of the cheeks, with a raised corner.
  const front = beard ? 0.258 : 0.244;
  lips.arc(0x571426, 0.1, -0.017, 0.039, front, 0.038);
  lips.arc(0xfff8e6, 0.087, 0.003, 0.014, front + 0.007, 0.012);
  lips.oval(0xed7066, 0, -0.044, front + 0.007, 0.036, 0.009, 0.007);
  shape.oval(skin, 0, -0.049, 0.236, 0.039, 0.034, 0.034);
  if (style >= 6) {
    hairCut(shape, opts);
  } else {
    if (style === 5) {
      shape.oval(hair, 0, 0.154, -0.017, 0.232, 0.138, 0.217);
      shape.oval(hair, 0, 0.063, -0.083, 0.233, 0.203, 0.162);
    } else {
      shape.oval(hair, 0, 0.088, -0.083, 0.263, 0.239, 0.204);
    }
    if (older) shape.oval(hair, 0, 0.274, -0.174, 0.149, 0.15, 0.15);
    if (curls) {
      for (let i = 0; i < 10; i++) {
        const a = -2.01 + i * 0.446;
        shape.oval(
          hair,
          0.263 * Math.sin(a),
          -0.031 + 0.043 * Math.sin(i * 7),
          -0.21 * Math.cos(a),
          0.084,
          0.115,
          0.096,
        );
        shape.oval(
          hair,
          0.253 * Math.sin(a),
          -0.171 + 0.04 * Math.cos(i * 7),
          -0.213 * Math.cos(a),
          0.103,
          0.103,
          0.11,
        );
      }
    }
    if (style === 2) {
      // A blunt bob is visible around the ears even under a winter hat.
      shape.oval(hair, 0, -0.044, -0.139, 0.288, 0.245, 0.157);
      for (const side of [-1, 1]) {
        shape.oval(hair, side * 0.23, -0.03, 0.002, 0.076, 0.245, 0.159, 0, 0, side * 0.12);
        shape.oval(hair, side * 0.214, 0.069, 0.1, 0.054, 0.182, 0.084, 0, 0, side * 0.21);
      }
    } else if (style === 3) {
      for (const side of [-1, 1]) {
        for (let i = 0; i < 6; i++) {
          const offset = i % 2 === 0 ? 1 : -1;
          const x = side * (0.233 + i * 0.014 + offset * 0.012);
          const radius = 0.079 - i * 0.006;
          shape.oval(
            hair,
            x,
            0.055 - i * 0.071,
            -0.061 + 0.016 * i,
            radius,
            0.077,
            radius,
            0,
            0,
            side * offset * 0.58,
          );
        }
        shape.tube(band, side * 0.303, -0.34, 0.021, 0.05, 0.05, 0.035);
        shape.oval(hair, side * 0.31, -0.4, 0.027, 0.044, 0.066, 0.045);
      }
    } else if (style === 4) {
      shape.oval(hair, 0, 0.012, -0.158, 0.214, 0.201, 0.134);
      shape.oval(band, 0, -0.05, -0.292, 0.093, 0.078, 0.053);
      shape.oval(hair, 0, -0.204, -0.341, 0.134, 0.188, 0.11, 0.23);
      shape.oval(hair, 0, -0.318, -0.392, 0.095, 0.132, 0.074, 0.54);
    }
    if (hat === undefined && style !== 5)
      for (let i = -2; i <= 2; i++) {
        shape.oval(hair, i * 0.091, 0.242 - 0.018 * i * i, 0.107, 0.113, 0.091, 0.102, 0, 0, 0.3);
      }
    if (style !== 5)
      for (const side of [-1, 1]) shape.oval(hair, 0.207 * side, 0.091, 0.076, 0.046, 0.121, 0.086);
  }
  if (hat !== undefined) {
    shape.oval(hat, 0, 0.214, -0.022, 0.302, 0.222, 0.293);
    shape.tube(hat, 0, 0.217, -0.009, 0.309, 0.313, 0.113, 28);
    shape.ring(hat, 0, 0.169, -0.009, 0.305, 0.305, 0.019, Math.PI / 2);
    shape.ring(hat, 0, 0.271, -0.009, 0.299, 0.303, 0.017, Math.PI / 2);
    shape.oval(hat, 0, 0.433, -0.021, 0.064, 0.049, 0.064);
    for (let i = 0; i < 44; i++) {
      const a = (i * Math.PI) / 22;
      shape.tube(
        hat,
        0.308 * Math.sin(a),
        0.218,
        0.308 * Math.cos(a) - 0.009,
        0.005,
        0.006,
        0.081,
        4,
      );
    }
    shape.round(cream, 0.158, 0.215, 0.266, 0.066, 0.071, 0.012, 0, 0.543, 0);
    shape.box(hat, 0.163, 0.218, 0.274, 0.028, 0.028, 0.01, 0, 0.543, 0.79);
  }
}

function backpack(b, base) {
  const piping = tint(base, 0.76),
    zipper = tint(base, 0.45);
  const star = base === cream ? 0x793a66 : cream;
  b.round(piping, 0, 0.932, -0.248, 0.388, 0.419, 0.207);
  b.round(base, 0, 0.939, -0.286, 0.374, 0.403, 0.156);
  b.round(piping, 0, 0.833, -0.361, 0.312, 0.145, 0.065);
  b.round(base, 0, 0.829, -0.37, 0.303, 0.131, 0.053);
  b.box(zipper, 0, 0.858, -0.398, 0.265, 0.009, 0.006);
  b.box(cream, -0.103, 0.842, -0.409, 0.016, 0.031, 0.009);
  for (const side of [-1, 1]) {
    b.rod(base, [side * 0.153, 1.193, 0.097], [side * 0.211, 0.775, 0.116], 0.032);
    b.rod(base, [side * 0.153, 1.193, 0.097], [side * 0.165, 1.153, -0.257], 0.036);
  }
  for (const d of [-1, 1]) {
    b.rod(star, [0, 1.073, -0.373], [d * 0.029, 1.021, -0.373], 0.008);
    b.rod(star, [d * 0.029, 1.021, -0.373], [d * 0.061, 1.003, -0.373], 0.008);
    b.rod(star, [d * 0.061, 1.003, -0.373], [d * 0.023, 0.992, -0.373], 0.008);
    b.rod(star, [d * 0.023, 0.992, -0.373], [0, 0.949, -0.373], 0.008);
  }
  b.round(star, 0, 1.009, -0.37, 0.058, 0.058, 0.012, 0, 0, 0.785);
  b.ring(piping, 0, 1.151, -0.235, 0.066, 0.066, 0.013);
}

function tailoredTop(b, p, coat) {
  const dark = tint(coat, 0.65),
    light = tint(coat, 1.24);
  const steel = 0xd9d5d2;
  function button(y, x = 0, z = 0.25, c = cream) {
    b.oval(c, x, y, z, 0.017, 0.017, 0.009);
  }
  function lapels(colour, end, width) {
    for (const d of [-1, 1]) {
      b.rod(colour, [d * 0.123, 1.183, 0.178], [d * 0.035, end, 0.241], width, 8);
      b.rod(colour, [d * 0.149, 1.134, 0.181], [d * 0.086, 1.175, 0.183], width * 0.67, 7);
    }
  }
  function pockets(colour) {
    for (const d of [-1, 1])
      b.round(colour, d * 0.127, 0.792, 0.211, 0.13, 0.042, 0.018, 0, d * 0.51, -0.07 * d);
  }
  function cuffs(colour) {
    b.tube(colour, 0, 0.677, 0, 0.245, 0.235, 0.071, 20);
  }
  switch (p.outfit) {
    case 'suit': {
      b.tube(coat, 0, 0.686, 0, 0.241, 0.266, 0.216, 20);
      b.round(white, 0, 1.075, 0.202, 0.18, 0.264, 0.063);
      b.tube(white, 0, 1.209, 0, 0.125, 0.158, 0.083, 16);
      const tie = accent[p.tie] ?? 0xb9253e;
      b.round(tie, 0, 1.152, 0.248, 0.064, 0.056, 0.021, 0, 0, 0.785);
      b.round(tie, 0, 1.04, 0.246, 0.047, 0.182, 0.022);
      lapels(dark, 0.912, 0.047);
      for (const d of [-1, 1])
        b.rod(white, [d * 0.088, 1.188, 0.166], [d * 0.035, 1.127, 0.225], 0.023);
      b.rod(dark, [0, 0.929, 0.241], [0, 0.605, 0.263], 0.014);
      button(0.887, 0, 0.253, 0xf6b354);
      button(0.776, 0, 0.261, 0xf6b354);
      pockets(dark);
      b.box(white, -0.135, 1.055, 0.197, 0.085, 0.032, 0.012, 0, -0.58, 0.05);
      b.box(light, -0.136, 1.036, 0.199, 0.106, 0.018, 0.019, 0, -0.58, 0.05);
      break;
    }
    case 'polo':
      cuffs(coat);
      lapels(cream, 1.106, 0.027);
      b.ring(cream, 0, 1.195, 0, 0.159, 0.144, 0.033, 1.57);
      b.round(dark, 0, 1.064, 0.23, 0.047, 0.184, 0.014);
      for (let i = 0; i < 3; i++) button(1.123 - i * 0.056, 0, 0.239);
      b.round(cream, -0.117, 1.02, 0.208, 0.052, 0.059, 0.014, 0, -0.47, 0.78);
      break;
    case 'overshirt':
      b.round(cream, 0, 0.929, 0.22, 0.141, 0.508, 0.04);
      b.ring(cream, 0, 1.193, 0, 0.162, 0.155, 0.043, 1.57);
      lapels(dark, 1.078, 0.034);
      for (const d of [-1, 1]) {
        b.round(dark, d * 0.073, 0.903, 0.229, 0.031, 0.527, 0.024, 0, 0.32 * d, 0);
        b.round(light, d * 0.144, 0.986, 0.192, 0.107, 0.124, 0.041, 0, 0.59 * d, 0);
        b.round(dark, d * 0.149, 1.029, 0.21, 0.118, 0.044, 0.028, 0, 0.59 * d, 0);
        button(1.028, d * 0.154, 0.226);
        b.rod(dark, [d * 0.18, 1.091, -0.148], [0, 1.062, -0.234], 0.012);
      }
      for (let j = 0; j < 4; j++) button(1.06 - j * 0.117, 0.073, 0.248);
      break;
    case 'puffer':
      for (let i = 0; i < 4; i++) {
        const y = 1.088 - i * 0.13;
        b.tube(i === 0 ? light : coat, 0, y, 0, 0.25, 0.259, 0.131, 24);
        b.tube(dark, 0, y - 0.063, 0, 0.259, 0.258, 0.014, 24);
        b.ring(coat, 0, y, 0, 0.222, 0.222, 0.054, 1.57);
      }
      b.ring(coat, 0, 1.185, 0, 0.183, 0.185, 0.081, 1.57);
      b.tube(dark, 0, 0.639, 0, 0.258, 0.242, 0.043, 20);
      b.box(ink, 0, 0.926, 0.275, 0.032, 0.579, 0.015);
      b.round(0xffc047, 0, 1.095, 0.286, 0.034, 0.066, 0.017);
      for (const d of [-1, 1])
        b.rod(dark, [d * 0.149, 0.831, 0.23], [d * 0.097, 0.721, 0.253], 0.013);
      break;
    case 'knit':
      b.tube(coat, 0, 1.208, 0, 0.169, 0.18, 0.128, 20);
      b.tube(cream, 0, 1.237, 0, 0.173, 0.175, 0.022, 20);
      for (let i = 0; i < 4; i++) {
        const r = 0.24 + i * 0.003;
        b.tube(cream, 0, 1.07 - 0.11 * i, 0, r, r + 0.003, 0.05, 20);
      }
      cuffs(coat);
      break;
    case 'moto':
      cuffs(ink);
      b.round(ink, 0, 1.12, 0.213, 0.233, 0.178, 0.031);
      lapels(dark, 0.997, 0.059);
      b.rod(steel, [-0.087, 1.154, 0.254], [0.074, 0.716, 0.251], 0.012);
      for (const d of [-1, 1]) {
        button(1.098, d * 0.119, 0.238, steel);
        b.rod(steel, [d * 0.089, 0.784, 0.228], [d * 0.196, 0.843, 0.128], 0.009);
        b.round(dark, d * 0.166, 1.147, 0, 0.079, 0.051, 0.342, 0, 0, -d * 0.196);
        b.rod(dark, [d * 0.127, 1.11, -0.194], [d * 0.121, 0.705, -0.211], 0.011);
      }
      b.box(steel, 0.047, 0.67, 0.247, 0.084, 0.049, 0.015);
      break;
    case 'cardigan':
      b.round(cream, 0, 1.119, 0.206, 0.18, 0.155, 0.059);
      b.ring(cream, 0, 1.195, 0, 0.158, 0.138, 0.04, 1.57);
      for (const d of [-1, 1]) b.rod(dark, [d * 0.111, 1.179, 0.18], [0, 1.008, 0.235], 0.028);
      b.round(dark, 0, 0.826, 0.237, 0.074, 0.361, 0.029);
      for (let j = 0; j < 4; j++) button(0.964 - j * 0.091, 0, 0.258, 0xe2ac63);
      pockets(dark);
      cuffs(dark);
      break;
  }
}

export function person(parent, mat, shadeMat, id, p = {}) {
  const me = id === 0,
    olga = id === 1,
    waiter = id === 2,
    val = id === 3,
    man = id === 4;
  const skin = me ? skinTints[p.skin] : [null, 0xffbc86, 0xffad72, 0xf5a779, 0xf1a367][id];
  const hair = me ? hairTints[p.color] : olga ? 0xb84515 : val ? 0xcbc0c3 : 0x572d23;
  const coat = me
    ? jacketTints[p.jacket]
    : olga
      ? 0x176963
      : waiter
        ? cream
        : val
          ? 0x952462
          : 0x232e54;
  const pants = me
    ? (trouserTints[p.pants] ?? trouserTints[0])
    : man
      ? 0xc9905c
      : waiter
        ? 0x342430
        : 0x344d8a;
  const bagTint = accent[p.bag] ?? accent[0];
  const scarf = accent[p.scarf] ?? cream;
  const skirt = me && p.bottom === 'skirt';
  const polo = me && p.outfit === 'polo';
  const puffer = me && p.outfit === 'puffer';
  const female = me && p.sex === 'female';
  const male = me && p.sex === 'male';
  const varsity = me && p.outfit === 'varsity';
  const overcoat = me && p.outfit === 'coat';
  const bag = me && p.backpack !== false;
  const sleeve = varsity ? cream : coat;
  const apron = val ? 0xffac0b : 0x6a3626;
  const frame = group(parent),
    pivot = group(frame);
  const shirt = new Shapes(mat);
  if (me) pivot.scale.x = female ? 0.92 : male ? 1.1 : 1;
  if (bag) {
    for (const d of [-1, 1]) {
      shirt.rod(bagTint, [d * 0.165, 1.179, 0.122], [d * 0.193, 0.815, 0.17], 0.034);
      shirt.rod(tint(bagTint, 0.85), [d * 0.193, 0.818, 0.168], [d * 0.201, 0.802, 0.045], 0.035);
      shirt.rod(bagTint, [d * 0.2, 0.802, 0.045], [d * 0.184, 0.834, -0.201], 0.03);
    }
  }
  shirt.tube(coat, 0, 0.923, 0, val ? 0.304 : 0.228, val ? 0.336 : me ? 0.247 : 0.233, 0.489, 20);
  shirt.oval(coat, 0, 1.115, 0, val ? 0.304 : 0.239, 0.134, 0.223);
  shirt.oval(coat, 0, 0.713, 0, val ? 0.334 : 0.238, 0.112, 0.225);
  shirt.tube(skin, 0, 1.259, 0, 0.111, 0.119, 0.19);
  if (olga || val) {
    shirt.tube(coat, 0, 0.667, 0, val ? 0.332 : 0.226, val ? 0.386 : 0.315, 0.449, 16);
  }
  if (waiter || val) {
    const z = val ? 0.314 : 0.224;
    shirt.round(apron, 0, 0.733, z, val ? 0.567 : 0.441, 0.589, 0.046);
    shirt.round(apron, 0, 0.954, z, val ? 0.419 : 0.321, 0.202, 0.052);
    for (const d of [-1, 1]) {
      shirt.rod(apron, [d * 0.128, 1, 0.206], [d * 0.164, 1.175, 0.118], 0.027);
      shirt.rod(apron, [d * 0.164, 1.175, 0.118], [d * 0.152, 1.175, -0.122], 0.027);
      shirt.rod(apron, [d * 0.152, 1.175, -0.122], [d * 0.128, 0.856, -0.204], 0.023);
      if (waiter) shirt.box(0xfff8ea, d * 0.065, 1.158, 0.174, 0.114, 0.12, 0.046, 0, 0, d * 0.51);
    }
    shirt.round(apron, 0.005, 0.671, z + 0.033, 0.26, 0.166, 0.027);
    shirt.box(waiter ? 0x442320 : 0xe38208, 0.005, 0.75, z + 0.048, 0.224, 0.012, 0.006);
  } else if (olga) {
    shirt.ring(0xe83228, 0, 1.211, 0, 0.205, 0.197, 0.065, 1.57);
    shirt.ring(0xfa422d, 0, 1.261, 0, 0.17, 0.174, 0.048, 1.49);
    shirt.round(0xe8382d, 0.127, 1.067, 0.226, 0.108, 0.268, 0.053, 0.12, 0.25, -0.07);
    shirt.tube(0x65391f, 0, 0.844, 0, 0.244, 0.247, 0.065);
    shirt.box(0xe9aa46, 0, 0.845, 0.249, 0.102, 0.069, 0.019);
    shirt.rod(0x733a24, [0.18, 1.174, 0.12], [-0.239, 0.75, 0.195], 0.019);
    shirt.round(0x733a24, -0.244, 0.739, 0.141, 0.188, 0.169, 0.13);
    for (let j = 0; j < 3; j++)
      shirt.oval(0xe5a446, 0, 0.735 - j * 0.102, 0.276 + j * 0.018, 0.02, 0.02, 0.013);
  } else if (overcoat) {
    // Double-breasted winter coat, brass buttons, wool scarf and a belted waist.
    shirt.tube(coat, 0, 0.65, 0, 0.241, 0.305, 0.492, 20);
    shirt.tube(0x61332c, 0, 0.848, 0, 0.248, 0.253, 0.054, 20);
    shirt.round(0xedac42, 0, 0.848, 0.25, 0.091, 0.058, 0.018);
    for (const d of [-1, 1]) {
      for (const [y, z] of [
        [1.031, 0.22],
        [0.934, 0.224],
        [0.738, 0.252],
        [0.615, 0.267],
      ]) {
        shirt.oval(0xffbc50, d * 0.079, y, z, 0.021, 0.021, 0.014);
      }
      shirt.rod(coat, [d * 0.177, 0.726, 0.192], [d * 0.205, 0.59, 0.194], 0.021);
    }
    shirt.ring(scarf, 0, 1.198, 0, 0.21, 0.189, 0.063, Math.PI / 2);
    shirt.ring(scarf, 0, 1.262, 0, 0.173, 0.17, 0.05, 1.48);
    shirt.round(scarf, 0.131, 1.074, 0.23, 0.102, 0.249, 0.066, 0.13, 0.1, 0.13);
    shirt.box(coat, 0.143, 0.991, 0.272, 0.103, 0.018, 0.006, 0.13, 0, 0.13);
  } else if (varsity) {
    shirt.ring(cream, 0, 1.197, 0, 0.18, 0.168, 0.042, Math.PI / 2);
    shirt.tube(coat, 0, 0.671, 0, 0.247, 0.241, 0.083, 20);
    shirt.tube(cream, 0, 0.661, 0, 0.246, 0.246, 0.021, 20);
    shirt.round(coat, 0, 0.918, 0.232, 0.071, 0.442, 0.032);
    for (let i = 0; i < 5; i++) shirt.oval(cream, 0, 1.113 - i * 0.095, 0.251, 0.016, 0.016, 0.009);
    for (const d of [-1, 1])
      shirt.rod(cream, [d * 0.09, 0.759, 0.231], [d * 0.163, 0.854, 0.184], 0.012);
    shirt.round(cream, -0.105, 1.067, 0.207, 0.079, 0.079, 0.016, 0, -0.43, 0.785);
    shirt.box(coat, -0.108, 1.066, 0.217, 0.038, 0.038, 0.009, 0, -0.43, 0.785);
  } else if (me && p.outfit && p.outfit !== 'hoodie') {
    tailoredTop(shirt, p, coat);
  } else {
    const hood = man ? 0x667dab : coat;
    const longHair = me && (p.hair === 12 || p.hair === 14);
    shirt.oval(hood, 0, 1.156, -0.178, 0.246, 0.157, longHair ? 0.089 : 0.162);
    shirt.ring(hood, 0, 1.193, 0, 0.197, 0.181, 0.055, 1.57);
    if (man) shirt.round(hood, 0, 0.953, 0.215, 0.253, 0.48, 0.049);
    shirt.tube(coat, 0, 0.685, 0, 0.246, 0.239, 0.07);
    if (me) {
      shirt.box(0xe5b3cf, 0, 0.936, 0.244, 0.009, 0.512, 0.012);
      shirt.round(white, 0, 1.097, 0.242, 0.026, 0.044, 0.014);
    }
    for (const d of [-1, 1])
      shirt.rod(cream, [d * 0.068, 1.17, 0.188], [d * 0.078, 1.026, 0.243], 0.008);
  }
  if (skirt) {
    shirt.tube(pants, 0, 0.548, 0, 0.225, 0.328, 0.282, 24);
    for (let j = 0; j < 20; j++) {
      const angle = (j * Math.PI) / 10;
      const dx = Math.sin(angle),
        dz = Math.cos(angle);
      shirt.rod(
        tint(pants, j % 2 === 0 ? 0.8 : 1.06),
        [dx * 0.232, 0.664, dz * 0.232],
        [dx * 0.32, 0.417, dz * 0.32],
        0.019,
        6,
      );
    }
  }
  if (bag) backpack(shirt, bagTint);
  const head = group(pivot, 0, 1.475, 0),
    features = new Shapes(mat);
  const lips = new Shapes(mat);
  face(features, lips, {
    skin,
    hair,
    beard: man || (me && p.facialHair === 'beard'),
    moustache: me && (p.facialHair === 'moustache' || p.facialHair === 'beard'),
    frames: me ? (accent[p.frames] ?? accent[4]) : undefined,
    band: accent[p.bands] ?? accent[0],
    older: val,
    glasses: val || (me && p.glasses),
    curls: olga || (me && p.hair === 0),
    style: me ? p.hair : undefined,
    female,
    male,
    hat: me && (p.hasHat ?? p.hat < 4) ? accent[p.hat] : undefined,
  });
  if (me) head.scale.set((female ? 1.02 : male ? 1.1 : 1.065) / pivot.scale.x, 1.065, 1.065);
  features.create(head, false);
  const mouth = lips.create(head, false);
  mouth.position.y = -0.116;
  let openness = 0;
  shirt.create(pivot, false);
  const limbs = [];
  for (const d of [-1, 1]) {
    const leg = group(pivot, d * 0.121, 0.682, 0),
      l = new Shapes(mat);
    const feet =
      olga || val ? 0x733e27 : me ? (accent[p.shoeColor] ?? coat) : man ? 0xfcf3de : 0x423132;
    const boots = me && p.shoes === 'boots',
      derby = me && p.shoes === 'derby';
    const legs = skirt ? 0x262437 : pants;
    l.tube(legs, 0, -0.293, 0, 0.116, 0.093, 0.524);
    l.oval(legs, 0, -0.285, 0.009, 0.108, 0.133, 0.098);
    if (me && p.bottom === 'cargo') {
      l.round(tint(legs, 0.88), d * 0.089, -0.208, 0.038, 0.096, 0.149, 0.157);
      l.round(tint(legs, 1.12), d * 0.102, -0.16, 0.041, 0.09, 0.053, 0.16);
      l.box(0xc99749, d * 0.146, -0.166, 0.04, 0.009, 0.019, 0.019);
      l.tube(legs, 0, -0.446, 0, 0.1, 0.113, 0.105);
    } else if (me && p.bottom === 'joggers') {
      for (const z of [-0.039, 0.039])
        l.rod(cream, [d * 0.104, -0.065, z], [d * 0.087, -0.51, z], 0.013, 6);
      l.tube(tint(legs, 0.71), 0, -0.486, 0, 0.102, 0.097, 0.066);
    }
    l.tube(olga || boots ? feet : legs, 0, -0.502, 0, 0.096, 0.096, olga || boots ? 0.224 : 0.061);
    l.round(
      boots || derby ? ink : man || me ? cream : 0x472c23,
      0,
      -0.64,
      0.04,
      0.189,
      0.067,
      0.295,
    );
    l.oval(feet, 0, -0.589, 0.045, 0.098, derby ? 0.066 : 0.084, 0.151);
    l.tube(feet, 0, -0.567, 0.006, 0.091, 0.093, 0.121);
    if (boots) {
      l.tube(tint(feet, 0.78), 0, -0.392, 0, 0.113, 0.105, 0.059, 16);
      l.tube(feet, 0, -0.456, 0, 0.108, 0.099, 0.118, 16);
      l.round(tint(feet, 0.71), 0, -0.468, 0.101, 0.09, 0.079, 0.027);
    } else if (derby) {
      l.round(tint(feet, 0.83), 0, -0.568, 0.145, 0.152, 0.069, 0.084);
      l.round(feet, 0, -0.548, 0.079, 0.139, 0.056, 0.055);
    } else {
      l.oval(me ? cream : feet, 0, -0.594, 0.145, 0.089, 0.032, 0.048);
      if (me) l.box(cream, 0, -0.575, -0.093, 0.051, 0.033, 0.01);
    }
    if (man || me) {
      for (let j = 0; j < (boots ? 4 : 2); j++)
        l.box(
          derby ? ink : white,
          0,
          -0.528 - j * 0.017 + (boots ? 0.084 : 0),
          boots ? 0.118 : 0.1 + j * 0.023,
          derby ? 0.078 : 0.106,
          0.012,
          0.022,
          -0.25,
        );
    }
    l.create(leg, false);
    const arm = group(pivot, (val ? 0.303 : 0.238) * d, 1.119, 0),
      a = new Shapes(mat);
    a.oval(sleeve, 0, 0, 0, 0.093, 0.11, 0.104);
    a.tube(sleeve, d * 0.026, -0.129, 0, 0.101, 0.087, 0.291, 12, 0, 0, d * 0.19);
    a.oval(sleeve, d * 0.051, -0.263, 0, 0.096, 0.097, 0.092);
    if (puffer) {
      for (let j = 0; j < 4; j++)
        a.oval(
          sleeve,
          d * (0.017 + 0.017 * j),
          -0.053 - 0.117 * j,
          Math.max(0, j - 2) * 0.054,
          0.113,
          0.099,
          0.117,
        );
    }
    if (me && (p.outfit === 'knit' || polo)) {
      a.tube(cream, d * 0.032, -0.157, 0, 0.099, 0.098, 0.044, 14, 0, 0, d * 0.19);
      if (!polo)
        a.tube(cream, d * 0.061, -0.331, 0.024, 0.093, 0.092, 0.04, 14, -0.345, 0, d * 0.14);
    }
    const bend = (waiter || man || val) && d === -1;
    const hand = [d * (bend ? -0.031 : 0.092), bend ? -0.146 : -0.535, bend ? 0.242 : 0.103];
    const wrist = hand.map((v, i) => [d * 0.051, -0.266, 0][i] * 0.18 + v * 0.82);
    a.rod(polo ? skin : sleeve, [d * 0.051, -0.266, 0], wrist, 0.086, 12);
    a.oval(polo ? skin : sleeve, ...wrist, 0.088, 0.055, 0.09);
    if (!bend && !polo)
      a.tube(
        me && p.outfit === 'suit' ? white : coat,
        wrist[0],
        wrist[1] - 0.017,
        wrist[2],
        0.084,
        0.081,
        0.059,
        12,
        -0.345,
        0,
        d * 0.11,
      );
    a.oval(skin, ...hand, 0.078, 0.088, 0.078);
    a.oval(skin, hand[0] - 0.054 * d, hand[1] + 0.023, hand[2] + 0.02, 0.035, 0.053, 0.036);
    if (bend) {
      if (val) {
        a.oval(0xe83313, hand[0], -0.065, 0.28, 0.094, 0.088, 0.084);
        a.oval(0x569228, hand[0] + 0.021, 0.027, 0.271, 0.035, 0.016, 0.018);
      } else {
        a.tube(man ? 0xb67b4d : white, hand[0], -0.115, 0.311, 0.078, 0.054, 0.161);
        a.tube(cream, hand[0], -0.032, 0.311, 0.079, 0.082, 0.021);
      }
    }
    a.create(arm, false);
    limbs.push({ leg, arm, d, bend });
  }
  shade(frame, shadeMat, 0, 0.016, 1.02, 0.61);
  return {
    frame,
    pose(w, t, voice = 0, focus = 0, rest = null) {
      // Clips emit meter samples. A device synthesizer supplies only word
      // boundaries, so use a gentle speaking motion for that source.
      const energy = voice < 0 ? 0.48 + 0.42 * Math.sin(t * 22) : voice;
      openness += (energy - openness) * 0.57;
      mouth.scale.y = 1 - focus * 0.45 + openness * 1.32;
      mouth.scale.x = 1 - openness * 0.17;
      frame.position.set(w[0], rest === 'bed' ? 1.081 : rest === 'sofa' ? 0.031 : 0.022, -w[1]);
      frame.rotation.set(rest === 'bed' ? -Math.PI / 2 : 0, Math.PI - w[2], 0, 'YXZ');
      head.rotation.y = (0.083 - 0.059 * focus) * Math.sin(t * 1.38 + id);
      head.rotation.x = -0.057 * openness + 0.016 * focus * Math.sin(t * 2.1 + id);
      head.rotation.z = 0.016 * Math.sin(t * 2.1);
      pivot.rotation.y = 0.073 * w[3];
      pivot.position.y = 0.022 * Math.abs(w[3]) + 0.005 * Math.sin(t * 2.5);
      for (const { arm, leg, d, bend } of limbs) {
        leg.rotation.x = rest === 'sofa' ? -1.42 : -0.51 * d * w[3];
        arm.rotation.x = (bend ? 0.11 : 0.48) * d * w[3] - (bend ? 0.07 : 0.19) * openness;
        arm.rotation.z = d * (0.084 + Math.abs(w[3]) * 0.04);
      }
    },
  };
}

export function dog(parent, mat, shadeMat) {
  const frame = group(parent),
    b = new Shapes(mat),
    ginger = 0xdf7923;
  b.oval(ginger, 0, 0.219, 0, 0.153, 0.145, 0.235);
  b.oval(cream, 0, 0.221, 0.173, 0.134, 0.14, 0.101);
  b.oval(ginger, 0, 0.38, 0.173, 0.163, 0.156, 0.152);
  b.oval(cream, 0, 0.372, 0.305, 0.035, 0.126, 0.026);
  b.oval(cream, 0, 0.327, 0.289, 0.118, 0.078, 0.077);
  b.oval(ink, 0, 0.356, 0.358, 0.047, 0.031, 0.026);
  b.oval(0xe4524b, 0, 0.265, 0.35, 0.029, 0.041, 0.016);
  b.oval(cream, 0, 0.297, -0.197, 0.065, 0.055, 0.097, -0.48);
  const legs = [];
  for (const d of [-1, 1]) {
    b.oval(ginger, d * 0.102, 0.507, 0.164, 0.054, 0.118, 0.047, 0, 0, -d * 0.29);
    b.oval(0xffb39b, d * 0.11, 0.518, 0.193, 0.033, 0.077, 0.023, 0, 0, -d * 0.29);
    b.oval(ink, d * 0.076, 0.399, 0.306, 0.021, 0.026, 0.024);
    b.oval(white, d * 0.071, 0.405, 0.326, 0.006, 0.007, 0.006);
    for (const j of [-1, 1]) {
      const l = new Shapes(mat);
      l.oval(cream, 0, -0.083, 0, 0.045, 0.095, 0.057);
      const leg = l.create(frame, false);
      leg.position.set(d * 0.084, 0.159, j * 0.127);
      legs.push([leg, d * j]);
    }
  }
  b.create(frame, false);
  const ballShape = new Shapes(mat);
  ballShape.oval(0xdf2b26, 0, 0.287, 0.414, 0.099, 0.099, 0.099);
  ballShape.ring(0xffdd69, 0, 0.287, 0.414, 0.1, 0.1, 0.006, 1.39);
  const ball = ballShape.create(frame, false);
  shade(frame, shadeMat, 0, 0, 0.59, 0.72);
  return {
    frame,
    pose(olga, trick, elapsed = 0) {
      frame.position.set(
        olga[0] - 0.65 * Math.cos(olga[2]) + 0.23 * Math.sin(olga[2]),
        0.02,
        -olga[1] - 0.65 * Math.sin(olga[2]) - 0.23 * Math.cos(olga[2]),
      );
      frame.rotation.y = Math.PI - olga[2];
      for (const [leg, d] of legs) leg.rotation.x = d * 0.63 * olga[3];
      ball.visible = trick === 'fetch' && elapsed < 3;
      if (ball.visible) {
        const reach = Math.sin(Math.PI * Math.min(1, elapsed / 2.1));
        frame.position.x += Math.cos(olga[2]) * 0.85 * reach;
        frame.position.z += Math.sin(olga[2]) * 0.85 * reach;
      }
      if (trick === 'jump' && elapsed < 1.57)
        frame.position.y += 0.37 * Math.abs(Math.sin(elapsed * 4));
      if (trick === 'paw' && elapsed < 2) legs[1][0].rotation.x = -1.94;
    },
  };
}
