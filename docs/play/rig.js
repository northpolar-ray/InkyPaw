// InkyPaw • A shared orthographic rig for both black cats.
// Local coordinates: x across the shoulders, y up, z towards the nose.
// Feet are targets. The knees, head and tail are resolved before projection.
import { drawLumi, earPoint } from './lumi.js?v=3';

const { sin, cos, atan2, PI, abs, min, max, sqrt, hypot } = Math,
  TAU = PI * 2;
const sat = (x) => max(0, min(x, 1)),
  mix = (a, b, t) => a + (b - a) * t;
function ramp(x, a, b) {
  const u = sat((x - a) / (b - a));
  return u * u * (3 - 2 * u);
}
const pulse = (x, a, b, c, d) => ramp(x, a, b) * ramp(x, d, c);
const angle = (a) => atan2(sin(a), cos(a));
const point = (a, b, f) => [mix(a[0], b[0], f), mix(a[1], b[1], f), mix(a[2], b[2], f)];
export const duration = {
  idle: 4,
  walk: 0.72,
  run: 0.44,
  sit: 4,
  sleep: 3.6,
  wake: 2.8,
  left: 0.42,
  right: 0.42,
  both: 0.52,
  fall: 3.6,
  purr: 2.6,
  stretch: 2.8,
  meow: 1.1,
  roll: 0.64,
};

// Pose channels are always present, including small secondary gestures.
function base() {
  return {
    hip: [0, 25, -15],
    shoulder: [0, 27, 14],
    skull: [0, 50, 22],
    feet: [
      [10, 5, 19],
      [-10, 5, 19],
      [10, 5, -14],
      [-10, 5, -14],
    ],
    turn: 0,
    lean: 0,
    bank: 0,
    bounce: 0,
    tilt: 0,
    nod: 0,
    look: 0,
    gaze: 0,
    tail: 0.88,
    bend: 1.05,
    sweep: 0,
    wave: 0.2,
    tip: 0,
    ear: 0,
    blink: 0,
    happy: 0,
    open: 0,
    stars: 0,
    z: 0,
    love: 0,
    swat: 0,
    message: 0,
    clock: 0,
    sit: 0,
    fold: 0,
    impact: 0,
  };
}
export function blend(a, b, f) {
  if (f >= 1) return b;
  if (f <= 0) return a;
  const p = {};
  for (const key in a) {
    if (key === 'feet') p.feet = a.feet.map((v, i) => point(v, b.feet[i], f));
    else if (Array.isArray(a[key])) p[key] = point(a[key], b[key], f);
    else if (['turn', 'bank', 'lean', 'tip', 'clock'].includes(key))
      p[key] = a[key] + angle(b[key] - a[key]) * f;
    else p[key] = mix(a[key], b[key], f);
  }
  return p;
}
function upright(p, v) {
  p.sit = 1;
  p.hip = [0, 14, -14];
  p.shoulder = [0, 36, 10];
  p.skull = [0, 64 + 1.4 * sin(v), 15];
  p.feet = [
    [9, 5, 17],
    [-9, 5, 17],
    [11, 5, -6],
    [-11, 5, -6],
  ];
  p.tail = -0.68;
  p.bend = 0.57 + 0.18 * sin(v);
  p.sweep = 0.75 + 0.4 * cos(v);
  p.wave = 0.16;
  p.look = 0.035 * sin(v);
  p.nod = 0.05 * cos(v);
  p.tilt = 0.065 * sin(v * 2);
  return p;
}
function asleep(p, v) {
  p.fold = 1;
  p.hip = [1, 13, -13];
  p.shoulder = [-1, 13, 10];
  p.skull = [-7, 18 + sin(v) * 0.75, 22];
  p.feet = [
    [9, 5, 19],
    [-9, 5, 22],
    [9, 5, -12],
    [-9, 5, -12],
  ];
  p.bend = -1.2;
  p.tail = -0.32;
  p.wave = 0.05;
  p.sweep = 0.9;
  p.tilt = -0.17;
  p.blink = 1;
  p.look = 0.25;
  p.nod = -0.1;
  p.ear = 0.35;
  p.z = 0.94;
  p.tip = v;
  return p;
}
function stretch(p, t) {
  const f = pulse(t, 0, 0.33, 0.7, 1),
    g = pulse(t, 0.61, 0.81, 0.87, 1);
  p.shoulder[1] -= 16 * f;
  p.shoulder[2] += 5 * f;
  p.hip[1] += 6 * f - 8 * g;
  p.skull = [0, 50 - 29 * f + 7 * g, 22 + 7 * f - 6 * g];
  p.nod = 0.15 * f - 0.25 * g;
  p.blink = f;
  p.wave += 0.2 * f;
  p.ear = 0.4 * f;
  p.tail += 0.16 * f;
  p.bend -= 0.8 * f;
  for (let j = 0; j < 4; j++) p.feet[j][2] += j < 2 ? f * 23 : -6 * f - 7 * g;
  return p;
}
export function sample(clip = 'idle', t = 0, options = {}) {
  let p = base(),
    v = t * TAU;
  p.tip = v;
  p.clock = v;
  p.blink = pulse(t, 0.34, 0.364, 0.37, 0.4);
  p.ear = pulse(t, 0.7, 0.74, 0.75, 0.79) * 0.59;
  p.skull[1] += sin(v) * 1.12;
  p.shoulder[1] += 0.75 * sin(v);
  p.tilt = 0.028 * sin(v * 2);
  p.look = 0.08 * sin(v);
  p.sweep = 0.06 * cos(v);
  switch (clip) {
    case 'walk':
    case 'run': {
      const fast = clip === 'run',
        stride = fast ? 16.3 : 10;
      const beat = fast ? sin(v) : sin(2 * v),
        sway = sin(v - 0.7);
      p.blink = 0;
      p.ear = 0.15 + 0.09 * beat;
      p.hip[0] = 1.55 * sway;
      p.shoulder[0] = -1.2 * sway;
      p.bounce = fast ? max(0, sin(v + 0.4)) * 5 : 0;
      p.hip[1] += fast ? 4 * sin(v + 0.45) : beat * 1.4;
      p.shoulder[1] += fast ? 3.8 * sin(v - 0.8) : -beat * 1.15;
      p.shoulder[2] += fast ? 3.8 * cos(v) : 0;
      p.hip[2] -= fast ? 3.7 * cos(v) : 0;
      p.skull = [
        -0.8 * sway,
        (fast ? 43 : 49) + (fast ? 3 : 1.3) * sin((fast ? v : v * 2) - 1.25),
        fast ? 30 + 2 * cos(v) : 24,
      ];
      p.tilt = 0.035 * sway;
      p.look = 0.04 * sway;
      p.nod = fast ? 0.05 : 0.01;
      p.tail = (fast ? 0.46 : 0.82) + 0.11 * cos(v);
      p.tip = -v;
      p.wave = 0.22;
      p.sweep = 0.15 * sway;
      p.feet.forEach((foot, j) => {
        // Stance moves backwards along the ground; airborne feet return in an arc.
        const a = v + (fast ? [0, 0.73, PI + 0.24, PI + 0.97] : [0, PI, PI + 0.62, 0.62])[j];
        foot[1] += max(0, sin(a)) ** 1.5 * (fast ? 11 : 7.7);
        foot[2] += -cos(a) * stride + (fast ? (j < 2 ? 4 : -3) : 0);
      });
      break;
    }
    case 'sit':
      upright(p, v);
      break;
    case 'sleep':
      asleep(p, v);
      break;
    case 'wake':
      p = blend(asleep(p, 0), base(), ramp(t, 0.04, 0.4));
      p.z = 1 - ramp(t, 0, 0.14);
      p.blink = 1 - ramp(t, 0.035, 0.13);
      p.skull[1] += pulse(t, 0.1, 0.25, 0.32, 0.5) * 9;
      p = stretch(p, sat((t - 0.34) / 0.66));
      p.ear += pulse(t, 0.14, 0.23, 0.24, 0.3) * 0.8;
      break;
    case 'right':
    case 'left':
    case 'both': {
      const strike = pulse(t, 0.16, 0.33, 0.46, 0.92),
        prep = pulse(t, 0, 0.16, 0.18, 0.34);
      const s = clip === 'both' ? 0 : clip === 'left' ? 1 : -1;
      p.swat = strike;
      p.impact = pulse(t, 0.28, 0.36, 0.43, 0.93);
      p.bounce = prep * 2;
      p.skull = [-s * 3 * strike, 50 + 6 * prep - 13 * strike, 22 + 6 * strike];
      p.tilt = -0.11 * s * strike;
      p.shoulder[1] += 4 * prep - 9 * strike;
      p.wave = 0.35;
      p.nod = 0.2 * strike;
      p.blink = 0.12 * strike;
      for (let j = 0; j < 2; j++)
        if (!s || (j === 0) === (s === 1)) {
          const k = j ? -1 : 1;
          p.feet[j] = [
            k * (10 + 29 * prep + (s ? -9 : 1) * strike),
            5 + 45 * prep + 8 * max(0, sin((t - 0.08) * PI * 4)) * pulse(t, 0, 0.13, 0.21, 0.32),
            19 + 5 * prep + 32 * strike,
          ];
        }
      break;
    }
    case 'fall': {
      const out = ramp(t, 0.22, 0.35),
        up = ramp(t, 0.72, 0.97),
        flat = out - up;
      p.turn = TAU * 2 * ramp(t, 0, 0.35);
      p.bank = 1.74 * flat + 0.13 * flat * sin(v * 5);
      p.bounce = 15 * pulse(t, 0.17, 0.27, 0.27, 0.35) + 4 * pulse(t, 0.35, 0.39, 0.39, 0.45);
      p.stars = pulse(t, 0.21, 0.34, 0.77, 0.94);
      p.skull[1] += 5 * sin(v * 5) * flat;
      p.feet[0][0] += 16 * flat;
      p.feet[2][0] += 16 * flat;
      p.feet[1][1] += 15 * flat;
      p.feet[3][1] += 11 * flat;
      p.nod = 0.25 * flat;
      p.ear = 0.7 * flat;
      p.clock = v * 3;
      p.tail -= 1.29 * flat;
      p.bend -= flat * 0.6;
      p.sweep = -0.08 * flat;
      p.feet.forEach((f, j) => {
        f[2] += flat * (j < 2 ? 7 : -6);
        f[1] += flat * 4 * (1 + sin(6 * v + j));
      });
      break;
    }
    case 'purr':
      p.turn = TAU * ramp(t, 0.2, 0.8);
      p.love = pulse(t, 0, 0.1, 0.83, 1);
      p.happy = p.love;
      p.bounce = 2 * abs(sin(v * 3));
      p.tilt = 0.115 * sin(v * 3);
      p.ear = 0.32;
      p.wave = 0.42;
      p.skull[0] = 1.2 * sin(16 * v);
      p.tail = 1.17;
      p.clock = v * 2;
      p.feet.forEach((f, i) => {
        f[1] += max(0, sin(4 * v + PI * (i % 2))) * 6;
      });
      break;
    case 'stretch':
      stretch(p, t);
      break;
    case 'meow': {
      if (options.seated) upright(p, v);
      let a = pulse(t, 0, 0.18, 0.55, 0.95);
      p.happy = a;
      p.nod = -0.3 * a;
      p.skull[1] += 4 * a;
      p.ear = 0.22 * a;
      p.open = a * (0.85 + 0.15 * sin(v * 2));
      p.message = a;
      p.tilt = -0.095 * a;
      p.wave = 0.27;
      break;
    }
    case 'roll':
      p = asleep(p, 0);
      p.skull = [0, 24, 12];
      p.turn = 0;
      p.lean = TAU * t;
      p.fold = 1;
      p.z = 0;
      p.hip = [0, 17, -8];
      p.shoulder = [0, 18, 7];
      p.bounce = 2 * sin(v) ** 2;
      p.tail = -0.4;
      p.sweep = 1;
      p.bend = -0.45;
      p.clock = v;
      p.ear = 0.66;
      break;
  }
  if (options.dragging) {
    p.skull[1] -= 14;
    p.shoulder[1] -= 11;
    p.skull[2] += 3;
    p.feet[0] = [5, 6, 45];
    p.feet[1] = [-5, 6, 45];
    p.ear = 0.32;
  }
  return p;
}

// A small, reusable signed distance grid. Extract the skin with marching
// squares, then fit quadratic arcs. A single stroke wraps the whole animal.
const N = 288,
  MID = N / 2,
  field = new Float32Array(N * N),
  edges = new Int32Array(N * N * 2);
// Adjacent cells share the same edge id. Each mask reads the left column
// (top, bottom) in its low two bits, and the right column in its high two.
const topEdge = 0, rightEdge = 3, bottomEdge = 2 * N, leftEdge = 1;
const links = [
  null,
  [topEdge, leftEdge],
  [leftEdge, bottomEdge],
  [topEdge, bottomEdge],
  [rightEdge, topEdge],
  [rightEdge, leftEdge],
  [rightEdge, bottomEdge, leftEdge, topEdge],
  [rightEdge, bottomEdge],
  [bottomEdge, rightEdge],
  [topEdge, rightEdge, bottomEdge, leftEdge],
  [leftEdge, rightEdge],
  [topEdge, rightEdge],
  [bottomEdge, topEdge],
  [bottomEdge, leftEdge],
  [leftEdge, topEdge],
  null,
];
let x0, x1, y0 = 0, y1 = N - 1;
function begin() {
  // Clear only rows touched last frame, including the two-pixel margin.
  field.fill(-1000, y0 * N, (y1 + 1) * N);
  x0 = N;
  y0 = N;
  x1 = y1 = 0;
}
function blob([x, y], r, h) {
  stamp(x, y, r, h);
}
function stamp(x, y, r, h = r) {
  x += MID;
  y += MID;
  const l = max(1, Math.floor(x - r - 2)),
    right = min(N - 2, Math.ceil(x + r + 2));
  const top = max(1, Math.floor(y - h - 2)),
    bot = min(N - 2, Math.ceil(y + h + 2));
  x0 = min(l, x0);
  y0 = min(top, y0);
  x1 = max(right, x1);
  y1 = max(bot, y1);
  const r2 = r * r,
    sy = r2 / (h * h),
    inv = 0.5 / r;
  for (let j = top; j <= bot; j++) {
    const row = j * N,
      v = r2 - (j - y) * (j - y) * sy;
    for (let i = l; i <= right; i++) {
      const d = (v - (i - x) * (i - x)) * inv;
      field[row + i] = max(field[row + i], d);
    }
  }
}
function tube(a, b, ra, rb = ra) {
  const n = Math.ceil(hypot(b[0] - a[0], b[1] - a[1]) / min(2.6, ra * 0.58, rb * 0.58)) || 1;
  for (let i = 0; i <= n; i++) {
    const t = i / n;
    stamp(mix(a[0], b[0], t), mix(a[1], b[1], t), mix(ra, rb, t));
  }
}

// Store x,y alternately, with room for two wraparound vertices on each
// end. Reuse both buffers between contours and across animation frames.
const active = [];
let loop = new Float64Array(2048),
  scratch = new Float64Array(2048);
function skin() {
  const path = new Path2D();
  let count = 0;
  for (let y = y0; y < y1; y++) {
    let i = y * N + x0;
    let mask = ((field[i] > 0) << 2) | ((field[i + N] > 0) << 3);
    for (let x = x0; x < x1; x++, i++) {
      mask = (mask >> 2) | ((field[i + 1] > 0) << 2) | ((field[i + N + 1] > 0) << 3);
      if (mask === 0 || mask === 15) continue;
      const sides = links[mask];
      for (let j = 0; j < sides.length; j += 2) {
        const e = i * 2 + sides[j];
        edges[e] = i * 2 + sides[j + 1];
        active[count++] = e;
      }
    }
  }
  if (2 * count + 8 > loop.length) {
    loop = new Float64Array(max(loop.length * 2, 2 * count + 8));
    scratch = new Float64Array(loop.length);
  }
  for (let start = 0; start < count; start++) {
    let e = active[start];
    if (!edges[e]) continue;
    let end = 4;
    while (edges[e]) {
      const i = e >> 1,
        vertical = e & 1,
        f = field[i] / (field[i] - field[i + (vertical ? N : 1)]);
      loop[end++] = (i % N) - MID + (vertical ? 0 : f);
      loop[end++] = Math.floor(i / N) - MID + (vertical ? f : 0);
      const next = edges[e];
      edges[e] = 0;
      e = next;
    }
    if (end - 4 < 8 * 2) continue;
    // Smooth the two coordinates independently. Copy both ends before
    // each pass so the five-point stencil needs no modulo in the hot loop.
    for (let pass = 0; pass < 3; pass++) {
      for (let i = 0; i < 4; i++) {
        loop[i] = loop[end - 4 + i];
        loop[end + i] = loop[4 + i];
      }
      for (let i = 4; i < end; i++) {
        scratch[i] = (loop[i - 4] + loop[i - 2] * 2 + loop[i] * 3 + loop[i + 2] * 2 + loop[i + 4]) / 9;
      }
      const temp = scratch;
      scratch = loop;
      loop = temp;
    }
    loop[end] = loop[4];
    loop[end + 1] = loop[5];
    path.moveTo((loop[4] + loop[end - 2]) / 2, (loop[5] + loop[end - 1]) / 2);
    for (let i = 4; i < end; i += 2) {
      const x = loop[i], y = loop[i + 1];
      path.quadraticCurveTo(x, y, (x + loop[i + 2]) / 2, (y + loop[i + 3]) / 2);
    }
    path.closePath();
  }
  return path;
}

// Equal-length two bone inverse kinematics, in the sagittal plane.
function elbow(a, b, dir, segment) {
  const dz = b[2] - a[2],
    dy = b[1] - a[1],
    dx = b[0] - a[0];
  const d = hypot(dy, dz) || 1;
  const bend = dir * min(segment * 0.82, sqrt(max(0.2, segment ** 2 - (d * d + dx * dx) * 0.25)));
  const m = point(a, b, 0.5);
  m[1] -= (dz * bend) / d;
  m[2] += (dy * bend) / d;
  return m;
}
const elev = 0.38,
  ce = cos(elev),
  se = sin(elev);
function solve(p, opt) {
  const lumi = opt.cat !== 'ink';
  const yaw = (opt.yaw || 0) + p.turn,
    cs = cos(yaw),
    sn = sin(yaw);
  const bc = cos(p.bank),
    bs = sin(p.bank),
    lc = cos(p.lean),
    ls = sin(p.lean);
  const pivot = 24 - 4 * p.fold;
  function project([x, y, z]) {
    let up = (y - pivot) * lc - z * ls,
      along = z * lc + (y - pivot) * ls;
    const side = x * bc - up * bs;
    up = x * bs + up * bc + pivot + p.bounce;
    const depth = along * cs - side * sn;
    return [side * cs + along * sn, depth * se - up * ce, depth * ce + up * se];
  }
  // Keep the head clear of the ground through the tumble.
  if (abs(p.bank) > 0.2 || abs(p.lean) > 0.2) {
    const h = p.skull;
    const crownHeight = (h[1] - pivot) * lc * bc - h[2] * ls * bc + h[0] * bs + pivot;
    p = { ...p, bounce: p.bounce + max(0, 19 - crownHeight) };
  }
  const limbs = p.feet.map((end, i) => {
    const fore = i < 2,
      root = fore ? p.shoulder : p.hip;
    const joint = [root[0] + (i % 2 ? -1 : 1) * 9, root[1] - (fore ? 1 : 0), root[2]];
    const ankle = [end[0], end[1] + 1.3, end[2] - 3.5];
    const knee = elbow(joint, ankle, fore ? 1 : -1, fore ? 11.3 : 11.7);
    return [joint, knee, ankle, end].map(project);
  });
  const tail = [],
    start = [p.hip[0], p.hip[1] + 3 - p.sit * 6, p.hip[2] - 9];
  let cur = start;
  const lag = opt.tailLag || 0;
  for (let i = 0; i <= 16; i++) {
    const u = i / 16;
    const a = p.tail + p.bend * u + p.wave * sin(p.tip + u * 4) * u + 0.11 * sin(PI * u);
    const side = p.sweep * (1 + u) + lag * u + 0.14 * sin(p.tip + u * 4);
    tail.push(project(cur));
    cur = [
      cur[0] + 3.15 * cos(a) * sin(side),
      max(3, cur[1] + 3.15 * sin(a)),
      cur[2] - 3.15 * cos(a) * cos(side),
    ];
  }
  const hc = project(p.skull),
    hip = project(p.hip),
    chest = project(p.shoulder);
  if (lumi) {
    // Change the length about the hip, preserving the arc of every joint.
    const length = 0.71 + 0.34 * p.sit;
    for (const joint of tail)
      for (let j = 0; j < 3; j++) joint[j] = mix(hip[j], joint[j], length);
  }
  const axis = project([p.skull[0], p.skull[1] + 10, p.skull[2]]);
  let theta = atan2(axis[0] - hc[0], hc[1] - axis[1]) + p.tilt;
  const faceYaw = yaw + p.look - 0.24 * sin(yaw * 2) * p.sit + (opt.headTurn || 0);
  const head = hc;
  const reach = cos(faceYaw),
    profile = sin(faceYaw),
    width = lumi ? hypot(31.1 * reach, 28.3 * profile) : hypot(24 * reach, 17.5 * profile);
  function headLocal(x, y, z = 0) {
    return [
      head[0] + x * cos(theta) - y * sin(theta),
      head[1] + x * sin(theta) + y * cos(theta),
      head[2] + z,
    ];
  }
  const ears = [-1, 1].map((s) => {
    if (lumi) {
      const bone = (x, y, z) => {
        const [u, v] = earPoint({ reach, profile }, p, s, x, y, z);
        return headLocal(u, v, -s * 18 * profile);
      };
      return [bone(22, -6, 11), bone(27, -17, 15), bone(33, -27, 21)];
    }
    let xf = reach * s * 14 - profile * 2;
    const rise = 32.5 + (s === 1 ? 1.4 : 0) - s * profile * 4 - 4 * p.ear;
    let top = reach * s * (15 + 5 * p.ear) - profile * (4 + p.ear * 6);
    return [headLocal(xf, -8), headLocal(mix(xf, top, 0.47), -rise * 0.66), headLocal(top, -rise)];
  });
  return {
    limbs,
    tail,
    head,
    hip,
    chest,
    ears,
    theta,
    faceYaw,
    reach,
    profile,
    width,
    yaw,
    project,
    headLocal,
  };
}
function silhouette(s, p) {
  const { limbs, tail, head, hip, chest, ears, width } = s;
  begin();
  tube(hip, chest, 16, 14.3);
  tube(chest, head, 14.2 + 3 * p.sit, 12 + 3 * p.sit);
  if (p.sit > 0.02) {
    const floor = s.project([0, 9, 12]);
    tube(floor, hip, 16 * p.sit, 18.3 * p.sit);
    tube(floor, chest, 16.6 * p.sit, 17 * p.sit);
    blob(s.project([0, 26, 0]), 21 * p.sit, 24 * p.sit);
    blob(s.project([0, 14, -4]), 24 * p.sit, 16 * p.sit);
  }
  for (let j = 0; j < 4; j++) {
    const [a, b, c, d] = limbs[j];
    tube(a, b, j < 2 ? 7.9 : 10.5, j < 2 ? 6.5 : 8);
    tube(b, c, j < 2 ? 6.5 : 8, 6.15);
    tube(c, d, 6.15, 6.35);
  }
  for (let i = 1; i < tail.length; i++)
    tube(tail[i - 1], tail[i], 4.65 - 0.17 * (i - 1), 4.65 - 0.17 * i);
  blob(head, width, 19.8);
  for (const [a, b, c] of ears) {
    tube(a, b, 10.4, 6.7);
    tube(b, c, 6.7, 1.6);
  }
  return skin();
}

function disk(c, x, y, w, h, col, tilt = 0) {
  c.fillStyle = col;
  c.beginPath();
  c.ellipse(x, y, w, h, tilt, 0, TAU);
  c.fill();
}
function line(c, pts, col, size) {
  c.strokeStyle = col;
  c.lineWidth = size;
  c.beginPath();
  pts.forEach(([x, y], i) => (i ? c.lineTo(x, y) : c.moveTo(x, y)));
  c.stroke();
}
function leaf(c, x, y, dx, dy, w, col, bow = 0) {
  const len = hypot(dx, dy) || 1,
    ux = -dy / len,
    uy = dx / len;
  c.fillStyle = col;
  c.beginPath();
  c.moveTo(x, y);
  c.quadraticCurveTo(x + dx * 0.5 + ux * (bow + w), y + dy * 0.5 + uy * (bow + w), x + dx, y + dy);
  c.quadraticCurveTo(x + dx * 0.5 + ux * (bow - w), y + dy * 0.5 + uy * (bow - w), x, y);
  c.fill();
}
function shadows(c, s, p) {
  function shade(x, y, w, h, opacity) {
    c.save();
    c.translate(x, y);
    c.scale(w, h);
    const g = c.createRadialGradient(0, 0, 0, 0, 0, 1);
    g.addColorStop(0, 'rgba(0,0,0,' + opacity + ')');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    disk(c, 0, 0, 1, 1, g);
    c.restore();
  }
  shade(0, 0, 39 + abs(sin(s.yaw)) * 14, 12, 0.135 - p.bounce * 0.004);
  for (const leg of s.limbs) {
    const [x, y, d] = leg[3],
      gy = se * (d * ce + y * se);
    shade(x, gy, 13, 5, 0.13 * sat(1 - (gy - y - 5) / 15));
  }
  for (let i = 2; i < 17; i += 2) {
    const [x, y, d] = s.tail[i];
    shade(x, se * (d * ce + y * se), 10, 3, 0.038);
  }
}
function markings(c, s, p, fur) {
  const rim = '#494649';
  const [hx, hy] = s.head,
    [cx, cy] = s.chest;
  for (let j = 0; j < 4; j++) {
    const [a, b, m, d] = s.limbs[j];
    if (a[2] < (j < 2 ? s.chest : s.hip)[2] - 1.5 || (j > 1 && (p.sit > 0.6 || cos(s.yaw) > 0.83)))
      continue;
    const sign = j < 2 ? -1 : 1;
    const shift = (sin(s.yaw) * sign || 0.1) * 5;
    leaf(c, b[0] + shift, b[1] - 5, d[0] - b[0], d[1] - b[1] + 4, 0.75, rim, shift * 0.62);
  }
  if (p.sit > 0.5) {
    const [ax, ay] = s.limbs[0][3];
    leaf(c, ax - 5, ay - 19, 1, 20, 0.8, rim, -1.6);
  }
  if (s.head[2] >= s.chest[2] - 3) {
    disk(c, hx, hy, s.width - 0.6, 19.2, fur);
    const side = s.profile > 0 ? -1 : 1;
    if (hypot(hx - cx, hy - cy) > 12 && p.sit < 0.72 && abs(s.profile) > 0.18)
      leaf(c, hx + side * (s.width - 0.8), hy + 3, -side * s.width * 0.68, 15, 1.05, rim, -side * 7);
  }
}
function face(c, s, p) {
  c.save();
  c.translate(s.head[0], s.head[1]);
  c.rotate(s.theta);
  const { profile, reach, width, faceYaw } = s,
    eye = '#ffca42',
    dark = '#0d0c0e';
  const offset = p.nod * 16;
  if (abs(profile) > 0.66) {
    const dir = profile > 0 ? 1 : -1;
    leaf(c, -dir * 10, -17, dir * 6, -12, 0.8, '#383838', -dir * 2);
  }
  for (const k of [-1, 1]) {
    const a = faceYaw + k * 0.441,
      vis = cos(a);
    if (vis < -0.09) continue;
    const x = width * 0.862 * sin(a),
      y = 1 + vis * 4.3 + offset + p.gaze * 2.6;
    const height = 5.9 * (1 - sat(p.blink + p.happy));
    c.save();
    c.translate(x, y);
    c.rotate(0.13 * sin(a));
    c.scale(max(0.1, min(1, vis * 1.06 + 0.08)), 1);
    if (p.stars > 0.08) {
      const spiral = [];
      for (let i = 0; i < 39; i++)
        spiral.push([cos(i * 0.43 + p.clock * 2) * i * 0.14, sin(i * 0.43 + p.clock * 2) * i * 0.14]);
      line(c, spiral, eye, 1.15);
    } else if (height < 1.3) {
      c.beginPath();
      c.moveTo(-4.9, 0.2);
      c.quadraticCurveTo(0, p.happy > 0.5 ? -6.2 : 4.6, 4.9, 0.2);
      c.lineWidth = 1.55;
      c.strokeStyle = eye;
      c.stroke();
    } else {
      disk(c, 0, 0, 6, height, eye);
      const pupil = 4.05 + 0.35 * p.swat + 0.18 * cos(p.clock);
      disk(c, 0, 0, pupil, max(0.05, height - 6 + pupil), dark);
      if (height > 3.5) disk(c, -1.55, -1.65, 0.85, 0.85, '#fff7da');
    }
    c.restore();
  }
  if (p.open > 0.02 && reach > 0) {
    const x = profile * width * 0.86,
      y = 12.9 + offset;
    disk(c, x, y, 5.2 * reach, 4.5 * p.open, '#9b2430');
    disk(c, x, y + 2.4 * p.open, 3.1 * reach, 1.73 * p.open, '#ff8493');
    for (let k of [-1, 1]) disk(c, x + k * 2.4 * reach, y - 2.45 * p.open, 0.72, p.open, '#fff7ef');
  }
  c.restore();
}
function accents(c, s, p, opt) {
  const [x, y] = s.head;
  if (p.impact > 0.02) {
    for (const leg of s.limbs.slice(0, 2)) {
      if (leg[3][1] < 3) continue;
      c.save();
      c.globalAlpha *= p.impact * 0.84;
      for (let j = 0; j < 8; j++) {
        const a = (j * PI) / 4,
          r = 13 + 6 * (1 - p.impact);
        disk(c, leg[3][0] + cos(a) * r, leg[3][1] + 5 + sin(a) * r * 0.36, 2.2, 1.2, '#aaa9a5', a);
      }
      c.restore();
    }
  }
  if (p.message > 0.02) {
    c.save();
    c.translate(x + 17 * s.profile, y - 65);
    const k = (0.65 + 0.35 * (opt.loud ?? 1)) * p.message;
    c.scale(k, k);
    c.rotate(-0.055 + 0.045 * sin(6 * p.clock));
    c.lineWidth = 1.6;
    c.strokeStyle = '#131313';
    c.fillStyle = 'white';
    c.beginPath();
    c.moveTo(-37, -1);
    c.bezierCurveTo(-36, -17, 34, -17, 36, -3);
    c.bezierCurveTo(42, 16, -30, 17, -36, 4);
    c.closePath();
    c.fill();
    c.stroke();
    for (let i = 0; i < 2; i++) {
      c.beginPath();
      c.ellipse(-s.profile * (12 + i * 5), 17 + i * 6, 3.7 - 1.5 * i, 2.15 - i * 0.72, 0, 0, TAU);
      c.fill();
      c.stroke();
    }
    c.font = 'bold 15px Figtree, sans-serif';
    c.textAlign = 'center';
    c.fillStyle = '#090909';
    for (const [i, ch] of [...'MEOW!'].entries()) {
      c.save();
      c.translate([-23, -10, 1, 15, 26][i], 5.5);
      c.rotate(0.09 * sin(i * 4 + p.clock));
      c.fillText(ch, 0, 0);
      c.restore();
    }
    c.restore();
  }
  if (p.z > 0.01 || p.love > 0.01 || p.stars > 0.01) {
    c.save();
    c.textAlign = 'center';
    const sleep = p.z > 0.01,
      love = p.love > 0.01;
    for (let j = 0; j < 3; j++) {
      const t = (((p.clock / TAU + j / 3) % 1) + 1) % 1;
      c.globalAlpha = (sleep ? p.z : love ? p.love : p.stars) * sin(PI * t);
      const size = sleep ? 9 + t * 8 : 11 + t * 6;
      c.font = 'bold ' + size + 'px Figtree, sans-serif';
      c.fillStyle = sleep ? '#313131' : love ? '#e3ac3c' : '#f1b119';
      c.fillText(
        sleep ? 'Z' : love ? '♥' : '✦',
        x + (sleep ? 19 + sin(t * 9) * 4 : cos(p.clock + (j * TAU) / 3) * 26),
        y - (sleep ? 28 + 32 * t : love ? 35 + 38 * t : 23 + 10 * t)
      );
    }
    if (love)
      for (let j of [-1, 1])
        for (let i = 0; i < 2; i++) {
          c.strokeStyle = '#808080';
          c.lineWidth = 0.9;
          c.globalAlpha = p.love * 0.75;
          c.beginPath();
          c.arc(
            s.chest[0],
            s.chest[1],
            29 + i * 4 + sin(p.clock * 8),
            j === 1 ? -0.4 : PI - 0.4,
            j === 1 ? 0.4 : PI + 0.4
          );
          c.stroke();
        }
    c.restore();
  }
}

function drawInk(c, s, p) {
  const fur = '#0d0c0e';
  const outline = silhouette(s, p);
  c.strokeStyle = '#fffefa';
  c.lineWidth = 5.4;
  c.stroke(outline);
  c.fillStyle = fur;
  c.fill(outline);
  c.save();
  c.clip(outline);
  markings(c, s, p, fur);
  face(c, s, p);
  c.restore();
}

export function draw(c, opt) {
  const p = opt.pose;
  const s = solve(p, opt);
  c.save();
  c.translate(opt.x, opt.y);
  c.scale(opt.scale, opt.scale);
  c.lineCap = 'round';
  c.lineJoin = 'round';
  shadows(c, s, p);
  if (opt.cat === 'ink') drawInk(c, s, p);
  else drawLumi(c, s, p);
  accents(c, s, p, opt);
  c.restore();
  return s;
}
