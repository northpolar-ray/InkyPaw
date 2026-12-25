// Rolling wool toy. The winding lives in ball space, the light stays in screen space.
export function makeToy() {
  const { min, max, abs, sqrt, floor, sin, cos, hypot, PI, exp } = Math;
  const clamp = (v, lo = 0, hi = 1) => min(hi, max(lo, v));
  const size = 160,
    radius = 21,
    tau = 2 * PI;
  const surface = document.createElement('canvas');
  surface.width = surface.height = size;
  const ctx = surface.getContext('2d'),
    image = ctx.createImageData(size, size);
  const data = image.data;
  // Store the unchanging projection of the visible hemisphere once.
  const pixels = new Float32Array(size * size * 5);
  let used = 0;
  for (let j = 0; j < size; j++)
    for (let i = 0; i < size; i++) {
      const x = (2 * i + 1) / size - 1,
        y = (2 * j + 1) / size - 1,
        q = x * x + y * y;
      if (q > 1) continue;
      const z = sqrt(1 - q),
        light = 0.54 - 0.24 * x - 0.35 * y + 0.31 * z;
      const offset = (j * size + i) * 4;
      data[offset + 3] = clamp((1 - q) * size * 0.25 + 0.45) * 255;
      pixels[used++] = offset;
      pixels[used++] = x;
      pixels[used++] = y;
      pixels[used++] = z;
      pixels[used++] = light;
    }
  // Each winding is a family of parallel planes intersecting the sphere.
  // Later bundles lie over earlier ones, with a darker crease along the join.
  const pitch = 0.168;
  const bands = [
    [-0.51, 0.8, -0.04, 0, 6],
    [0.753, 0.49, 0.44, 0, 4],
    [-0.44, 0.87, -0.22, 0.32, 2],
    [-0.9, 0.21, 0.38, -0.35, 2],
    [0.18, 0.93, 0.32, 0.54, 1.5],
    [0.61, 0.72, -0.33, -0.2, 2],
  ].map(([x, y, z, center, count], k) => {
    const length = hypot(x, y, z);
    x /= length;
    y /= length;
    z /= length;
    return {
      x, y, z, center: center / pitch, count, phase: 2 * k,
      lit: 0.17 * (x + y) - 0.1 * z,
      nx: 0, ny: 0, nz: 0, px: 0, py: 0, pz: 0,
    };
  });
  const rotation = [1, 0, 0, 0, 1, 0, 0, 0, 1];
  let dirty = true,
    press = 0,
    compression = 0,
    spring = 0,
    side = 1,
    drift = 1,
    lift = 0,
    twist = 0;
  function roll(dx, dy) {
    const d = hypot(dx, dy);
    if (d < 0.002) return;
    // Rotate the local axes about a tangent perpendicular to the travel.
    const a = -dy / d,
      b = dx / d,
      ca = cos(d / radius),
      sa = sin(d / radius);
    for (let i = 0; i < 9; i += 3) {
      const u = rotation[i],
        v = rotation[i + 1],
        w = rotation[i + 2],
        dot = (a * u + b * v) * (1 - ca);
      rotation[i] = ca * u + sa * b * w + dot * a;
      rotation[i + 1] = ca * v - sa * a * w + dot * b;
      rotation[i + 2] = ca * w + sa * (a * v - b * u);
    }
    twist = (twist + d * 0.08) % tau;
    dirty = true;
  }
  // The dot product is invariant under rotation. Move the six planes and
  // their ply directions into screen space once per rolling frame.
  function project() {
    const [a, b, c, d, e, f, g, h, i] = rotation;
    for (const m of bands) {
      const { x, y, z } = m;
      m.nx = (x * a + y * d + z * g) / pitch;
      m.ny = (x * b + y * e + z * h) / pitch;
      m.nz = (x * c + y * f + z * i) / pitch;
      m.px = 68 * (y * a - x * d) + 26 * g;
      m.py = 68 * (y * b - x * e) + 26 * h;
      m.pz = 68 * (y * c - x * f) + 26 * i;
    }
  }
  // Evaluate the fine twist at full texture resolution. Use sin(a + d) with
  // the nearest tabulated angle a. Since |d| <= pi/1024, the first omitted
  // Taylor term is smaller than 3e-15. The physical rotation still uses sin/cos.
  const period = 1024;
  const frequency = period / tau;
  const step = tau / period;
  const arc = new Float64Array(period);
  for (let j = 0; j < period; j++) arc[j] = sin(j * step);
  function wave(angle) {
    const r = Math.round(angle * frequency),
      j = r & (period - 1);
    const delta = angle - r * step,
      sq = delta * delta;
    return (
      arc[j] * (1 - sq * (0.5 - sq / 24)) +
      arc[(j + period / 4) & (period - 1)] * (delta * (1 - sq / 6))
    );
  }
  function distance(m, x, y, z) {
    return m.nx * x + m.ny * y + m.nz * z - m.center;
  }
  function shade() {
    if (!dirty) return;
    project();
    for (let p = 0; p < used; p += 5) {
      const off = pixels[p],
        sx = pixels[p + 1],
        sy = pixels[p + 2],
        sz = pixels[p + 3],
        light = pixels[p + 4];
      // Six fixed layers, unrolled in top-down order for this hot path.
      // Only the closest missed edge can contribute to the seam shadow.
      let band, u, edge, nearest = 1;
      cover: {
        band = bands[5];
        u = distance(band, sx, sy, sz);
        edge = abs(u) - band.count;
        if (edge <= 0) break cover;
        nearest = min(nearest, edge);
        band = bands[4];
        u = distance(band, sx, sy, sz);
        edge = abs(u) - band.count;
        if (edge <= 0) break cover;
        nearest = min(nearest, edge);
        band = bands[3];
        u = distance(band, sx, sy, sz);
        edge = abs(u) - band.count;
        if (edge <= 0) break cover;
        nearest = min(nearest, edge);
        band = bands[2];
        u = distance(band, sx, sy, sz);
        edge = abs(u) - band.count;
        if (edge <= 0) break cover;
        nearest = min(nearest, edge);
        band = bands[1];
        u = distance(band, sx, sy, sz);
        edge = abs(u) - band.count;
        if (edge <= 0) break cover;
        nearest = min(nearest, edge);
        band = bands[0];
        u = distance(band, sx, sy, sz);
      }
      const seam = max(0, 0.24 * (1 - nearest * 1.85));
      const v = u + band.count;
      const s = 2 * (v - floor(v)) - 1;
      const ply = wave(band.px * sx + band.py * sy + band.pz * sz + 5 * s + band.phase);
      const ridge = sqrt(max(0, 1 - s * s));
      const lit = band.lit;
      const spec = clamp(1 - abs(s + 0.33) * 3.3);
      // A round cord, a pair of twisted plies, then a broad spherical light.
      const n = clamp(
        0.58 * light + 0.51 * ridge - 0.27 + lit * s + 0.055 * ply + spec * (0.05 + 0.06 * ply) - seam
      );
      const glow = clamp((n - 0.46) / 0.54);
      data[off] = 142 + min(113, n * 167);
      data[off + 1] = 32 + 58 * n + 83 * glow;
      data[off + 2] = 77 + 29 * n + 50 * glow;
    }
    ctx.putImageData(image, 0, 0);
    dirty = false;
  }
  function pulse(force = 1) {
    spring = clamp(spring + force * 4, -4.4, 5.6);
  }
  function advance(dt, vx, vy, held, x, arena) {
    if (x > arena.right - 33) side = -1;
    else if (x < arena.left + 33) side = 1;
    else if (abs(vx) > 130) side = vx > 0 ? -1 : 1;
    const blend = 1 - exp(-dt * 15);
    drift = clamp(
      drift + (side - drift) * blend,
      (arena.left - x - 24) / 43,
      (arena.right - x + 24) / 43
    );
    lift += (clamp(-vy * 0.021, -6, 9) - lift) * blend;
    press += ((held ? 1 : 0) - press) * (1 - exp(-dt * 21));
    // Analytic damped spring so impact recovery looks the same on slow frames.
    const w = 27,
      decay = exp(-14 * dt),
      ca = cos(w * dt),
      sa = sin(w * dt);
    const u = compression,
      v = (spring + 14 * u) / w;
    compression = decay * (u * ca + v * sa);
    spring = decay * w * (v * ca - u * sa) - 14 * compression;
  }
  function thread(c) {
    const x = drift * 43,
      y = 17 + lift,
      w = sin(twist) * 2.35;
    c.beginPath();
    c.moveTo(0, 14);
    c.bezierCurveTo(x * 0.2, 24 + w, x * 0.34, 25 + w, x * 0.56, 20 + lift * 0.4);
    c.bezierCurveTo(x * 0.76, 15 - w + lift * 0.7, x * 0.8, 23 + lift, x, y);
    c.lineCap = 'round';
    for (const [width, color] of [
      [6.4, '#faf9f7'],
      [3.35, '#962343'],
      [2.3, '#f5617a'],
    ]) {
      c.lineWidth = width;
      c.strokeStyle = color;
      c.stroke();
    }
    c.save();
    c.translate(0, -0.55);
    c.strokeStyle = '#ffb299';
    c.lineWidth = 0.92;
    c.setLineDash([2.2, 1.5]);
    c.stroke();
    c.restore();
  }
  function draw(c, x, y, scale = 1, showThread = true) {
    shade();
    c.save();
    c.translate(x, y);
    c.scale(scale, scale);
    c.save();
    c.translate(1.5, radius);
    c.scale(1, 0.25);
    const shadow = c.createRadialGradient(0, 0, 1, 0, 0, 26);
    shadow.addColorStop(0, 'rgba(57,18,38,.22)');
    shadow.addColorStop(1, 'rgba(57,18,38,0)');
    c.fillStyle = shadow;
    c.fillRect(-26, -26, 52, 52);
    c.restore();
    if (showThread) thread(c);
    const squeeze = compression + press * 0.059;
    c.translate(0, radius * compression - press * 1.4);
    c.scale(1 + squeeze * 0.76, 1 - squeeze);
    c.beginPath();
    c.arc(0, 0, radius + 2.75, 0, tau);
    c.fillStyle = '#faf9f7';
    c.fill();
    c.drawImage(surface, -radius, -radius, 2 * radius, 2 * radius);
    c.restore();
  }
  return { draw, advance, roll, pulse };
}
