// Lumi uses the same projected joints, contacts and expression channels as Ink.
const { sin, cos, abs, min, max } = Math;
const sat = (x) => max(0, min(x, 1));
const fur = '#0a080c', seam = '#26222a', iris = '#fff7df', pupil = '#09070a';

// The far ear slips behind the crown as the head turns. Animate the tip
// independently of its base so an ear flick never moves the whole face.
export function earPoint(s, p, side, lateral, y, depth) {
  const high = sat((-y - 4) / 24);
  const fold = high * p.ear * (1 + side * 0.14);
  const x = side * s.reach * (lateral + 3.7 * fold) - s.profile * depth;
  const overlap = sat(1 - abs(side * s.reach * 30 - s.profile * 19) / 17);
  const dy = high * (side * s.profile * 2.6 + sin(p.clock + side * 0.8) * 0.48 + overlap * 11);
  return [x, y + dy + 5.3 * fold];
}

function ear(s, p, side) {
  const q = (x, y, z) => earPoint(s, p, side, x, y, z);
  const outer = new Path2D();
  outer.moveTo(...q(7, -20, 1));
  outer.bezierCurveTo(...q(14, -24, 6), ...q(28, -30, 16), ...q(33.6, -27.4, 22));
  outer.bezierCurveTo(...q(39, -25, 29), ...q(36, -6, 29), ...q(24, 5, 11));
  outer.lineTo(...q(9, -5, 1));
  outer.closePath();
  const inner = new Path2D();
  inner.moveTo(...q(15, -17.5, 6));
  inner.bezierCurveTo(...q(21, -21, 10), ...q(28, -25, 17), ...q(31.2, -23.4, 20));
  inner.bezierCurveTo(...q(34, -22, 24), ...q(33, -8, 26), ...q(28, 0, 18));
  inner.closePath();
  return { outer, inner, visible: sat((s.reach - side * s.profile * 0.28) * 3.5) };
}

function cheek(w) {
  const path = new Path2D();
  path.moveTo(0, -25.6);
  path.bezierCurveTo(w * 0.65, -25.6, w, -15.5, w, 1);
  path.bezierCurveTo(w, 18.1, w * 0.76, 25.7, 0, 25.7);
  path.bezierCurveTo(-w * 0.76, 25.7, -w, 18.1, -w, 1);
  path.bezierCurveTo(-w, -15.5, -w * 0.65, -25.6, 0, -25.6);
  path.closePath();
  return path;
}

function disk(c, x, y, w, h, color) {
  c.beginPath();
  c.ellipse(x, y, w, h, 0, 0, 2 * Math.PI);
  c.fillStyle = color;
  c.fill();
}

function eye(c, s, p, side) {
  const a = s.faceYaw + side * 0.566;
  const facing = cos(a);
  if (facing <= 0.001) return;
  const edge = sat(1 - facing / 0.39);
  const x = s.width * (0.85 + 0.075 * edge * edge) * sin(a);
  const y = 1.7 + 1.6 * (facing - 0.88) + 8 * p.nod + 1.5 * p.gaze;
  const close = sat(max(p.blink, p.happy));
  const arc = 5.1 - 11.6 * sat(p.happy);
  c.save();
  c.translate(x, y);
  c.scale(min(1, facing * 1.185) * s.width / 31.1, 1 - edge * 0.15);
  if (p.stars > 0.08) {
    c.strokeStyle = iris;
    c.lineWidth = 1.85;
    c.beginPath();
    c.moveTo(0, 0);
    for (let i = 1; i <= 45; i++) {
      const phase = i * 0.43 + 2 * p.clock, r = i * 0.239;
      c.lineTo(cos(phase) * r, sin(phase) * r);
    }
    c.stroke();
  } else if (close > 0.96) {
    c.strokeStyle = iris;
    c.lineWidth = 1.84;
    c.beginPath();
    c.moveTo(-10.8, 0);
    c.quadraticCurveTo(0, arc, 10.8, 0);
    c.stroke();
  } else {
    // Move both eyelids over the eye, preserving the pupil's shape.
    if (close > 0.001) {
      const gap = 18.7 * (1 - close), bend = close * arc;
      c.beginPath();
      c.moveTo(-14, -gap);
      c.quadraticCurveTo(0, bend - gap, 14, -gap);
      c.lineTo(14, gap);
      c.quadraticCurveTo(0, bend + gap, -14, gap);
      c.closePath();
      c.clip();
    }
    const interest = sat(p.swat + p.bounce * 0.12);
    const dx = s.profile * 0.75 + p.look * 0.55;
    const dy = p.gaze + p.nod + p.swat * 0.56;
    disk(c, 0, 0, 12.75 + 0.42 * interest, 15.53 + 0.7 * interest, iris);
    disk(c, 1.82 * dx, 1.65 * dy, 7.78 + 0.43 * interest, 10.68 + 0.55 * interest, pupil);
  }
  c.restore();
}

function stroke(c, path, diameter, color) {
  c.lineWidth = diameter;
  c.strokeStyle = color;
  c.stroke(path);
}

function body(c, path, diameter) {
  stroke(c, path, diameter + 1.5, seam);
  stroke(c, path, diameter, fur);
}

function leg([a, b, , d]) {
  const path = new Path2D();
  path.moveTo(a[0], a[1]);
  path.quadraticCurveTo(
    b[0] * 0.7 + (a[0] + d[0]) * 0.15,
    b[1] * 0.7 + (a[1] + d[1]) * 0.15,
    d[0], d[1]
  );
  return path;
}

function tailCurve({ tail, hip }) {
  const path = new Path2D();
  path.moveTo(hip[0], hip[1]);
  for (let i = 1; i < tail.length; i++) {
    const a = tail[i - 1], b = tail[i];
    path.quadraticCurveTo(a[0], a[1], (a[0] + b[0]) / 2, (a[1] + b[1]) / 2);
  }
  const end = tail[tail.length - 1];
  path.lineTo(end[0], end[1]);
  return path;
}

function onHead(c, s) {
  c.save();
  c.translate(s.head[0], s.head[1]);
  c.rotate(s.theta);
}

export function drawLumi(c, s, p) {
  const tail = tailCurve(s);
  const legs = s.limbs.map(leg);
  const order = [0, 1, 2, 3].sort((a, b) => s.limbs[a][3][2] - s.limbs[b][3][2]);
  const spine = new Path2D();
  spine.moveTo(s.hip[0], s.hip[1]);
  spine.lineTo(s.chest[0], s.chest[1]);
  spine.lineTo(s.head[0], s.head[1]);
  const torso = 28.4 + p.sit * 2;
  const ears = [ear(s, p, -1), ear(s, p, 1)];
  const face = cheek(s.width);

  // Paint the light rim first. The opaque layers hide all internal joins,
  // without a separate blur buffer or pixel readback each animation frame.
  const rim = 'rgba(255,255,255,0.28)';
  stroke(c, tail, 15.6, rim);
  stroke(c, spine, torso + 3.1, rim);
  for (const i of order) stroke(c, legs[i], i < 2 ? 15.8 : 16.3, rim);
  onHead(c, s);
  for (const e of ears) stroke(c, e.outer, 2.45, rim);
  stroke(c, face, 2.55, rim);
  c.restore();

  body(c, tail, 12.5);
  for (let j = 0; j < 4; j++) {
    if (j === 2) body(c, spine, torso);
    const i = order[j];
    body(c, legs[i], i < 2 ? 12.7 : 13.2);
  }
  onHead(c, s);
  for (const e of ears) {
    c.fillStyle = fur;
    c.fill(e.outer);
    stroke(c, e.outer, 0.85, seam);
    if (e.visible > 0.001) {
      c.save();
      c.globalAlpha *= e.visible;
      c.fillStyle = '#e9e1b9';
      c.fill(e.inner);
      c.restore();
    }
  }
  c.fillStyle = fur;
  c.fill(face);
  stroke(c, face, 0.95, seam);
  c.clip(face);
  eye(c, s, p, -1);
  eye(c, s, p, 1);
  if (p.open > 0.02 && s.reach > 0) {
    const x = s.width * s.profile * 0.88, y = 13.7 + p.nod * 8;
    disk(c, x, y, 4.8 * s.reach, p.open * 4.6, '#b34554');
    disk(c, x, y + 2.2 * p.open, 3.1 * s.reach, p.open * 1.9, '#ffa1aa');
  }
  c.restore();

  // Soften the depth crossing. The paw can pass in front of the cheek,
  // while the shoulder stays behind it throughout the swat.
  const depth = s.tail[Math.floor(s.tail.length / 2)][2] - s.chest[2];
  if (depth > 0) {
    c.save();
    c.globalAlpha *= sat(depth / 8);
    body(c, tail, 12.5);
    c.restore();
  }
  for (const i of order) {
    if (i >= 2 || p.feet[i][1] <= 21) continue;
    const [, b, , d] = s.limbs[i];
    const reach = sat((p.feet[i][1] - 21) / 16) * sat((d[2] - s.head[2] + 8) / 10);
    if (!reach) continue;
    const paw = new Path2D();
    paw.moveTo(d[0] + (b[0] - d[0]) * 0.54, d[1] + (b[1] - d[1]) * 0.54);
    paw.lineTo(d[0], d[1]);
    c.save();
    c.globalAlpha *= reach;
    body(c, paw, 12.7);
    c.restore();
  }
}
