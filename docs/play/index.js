// The demo owns only this canvas and the small, movable hit target for the yarn.
import { blend, draw, duration, sample } from './rig.js';
import { makeToy } from './yarn.js';

const { exp, min, max, hypot, atan2, sin, cos, abs, PI } = Math;
const clamp = (x, a = 0, b = 1) => max(a, min(b, x));
const smooth = (t) => clamp(t) ** 2 * (3 - 2 * clamp(t));
const damp = (a, b, speed, dt) => b + (a - b) * exp(-dt * speed);
const turn = (a) => atan2(sin(a), cos(a));
const dist = (a, b) => hypot(a.x - b.x, a.y - b.y);
const now = () => performance.now() / 1000;
const neutral = -0.49;
const ballScale = 0.695;

function voices(base) {
  let muted = true,
    variant = 0;
  const active = new Map();
  function stop(id) {
    const sound = active.get(id);
    if (sound) {
      sound.pause();
      active.delete(id);
    }
  }
  function clear() {
    for (const id of active.keys()) stop(id);
  }
  function play(id) {
    if (muted || document.hidden) return;
    stop(id);
    const name = id === 'meow' ? 'mew-' + (1 + (variant++ % 2)) : id;
    const sound = new Audio(new URL(name + '.mp3', base));
    sound.volume = id === 'meow' ? 0.66 : 0.42;
    sound.onended = () => {
      if (active.get(id) === sound) active.delete(id);
    };
    active.set(id, sound);
    sound.play().catch(() => stop(id));
  }
  return {
    play,
    stop,
    clear,
    setMuted(v) {
      muted = !!v;
      if (muted) clear();
    },
  };
}

export function mount(canvas, options = {}) {
  const c = canvas.getContext('2d');
  const sound = voices(
    options.audioBase
      ? new URL(options.audioBase, document.baseURI)
      : new URL('./audio/', import.meta.url)
  );
  const wool = makeToy();
  const reduced = matchMedia('(prefers-reduced-motion: reduce)');
  const toy = document.createElement('button');
  toy.type = 'button';
  toy.setAttribute('aria-label', '毛线球，轻点拍球或拖动甩出');
  toy.style.cssText =
    'position:absolute;left:0;top:0;border:0;padding:0;margin:0;background:transparent;cursor:grab;touch-action:none;border-radius:50%;z-index:2;appearance:none;user-select:none;-webkit-tap-highlight-color:transparent;';
  canvas.after(toy);
  const originalTouch = canvas.style.touchAction;
  canvas.style.touchAction = 'pan-y pinch-zoom';
  const cleanup = [];
  function listen(element, event, callback, opts) {
    element.addEventListener(event, callback, opts);
    cleanup.push(() => element.removeEventListener(event, callback, opts));
  }

  let W = 0,
    H = 0,
    scale = 1,
    unit = 1,
    last = now(),
    epoch = last,
    raf = 0,
    visible = true,
    dead = false;
  let cat = { x: 0, y: 0 },
    target = { x: 0, y: 0 },
    head = { x: 0, y: 0 };
  const ball = { x: 0, y: 0, vx: 0, vy: 0 };
  let arena = {},
    drag = null,
    chase = null,
    action = null,
    touch = null,
    cursor = null;
  let stride = 0,
    speed = 0,
    yaw = neutral,
    lag = 0,
    follow = 0,
    cuddle = 0,
    lookX = 0;
  let clip = 'sit',
    pose = sample('sit', 0),
    before = null,
    transition = 0;
  let previous = '',
    wheelTime = 0,
    batSide = 1,
    hit = null;
  // Keep a dropped ball where the visitor left it. Move the sitting cat
  // slightly to one side if that spot would cover its face or paws.
  function home() {
    let x = W * 0.455;
    const y = H * 0.718;
    if (ball.y > y - 120 && abs(ball.x - x) < 54) {
      x = clamp(ball.x + (ball.x > W * 0.5 ? -55 : 55), 49, W - 53);
    }
    return { x, y };
  }
  function notify(name) {
    if (name === previous) return;
    previous = name;
    canvas.dataset.action = name;
    options.onAction?.(name);
  }
  function alignButton() {
    const size = max(46, scale * ballScale * 53);
    toy.style.width = toy.style.height = size + 'px';
    const x = canvas.offsetLeft + scale * ball.x - size / 2;
    const y = canvas.offsetTop + scale * ball.y - size / 2;
    toy.style.transform = 'translate3d(' + x + 'px,' + y + 'px,0)';
  }
  function resize() {
    const w = canvas.clientWidth,
      h = canvas.clientHeight;
    if (!w || !h) return;
    const dpr = min(3, window.devicePixelRatio || 1);
    const oldW = W,
      oldH = H;
    canvas.width = Math.round(w * dpr);
    canvas.height = Math.round(h * dpr);
    scale = min(h / 214, w / 194);
    unit = scale * dpr;
    W = w / scale;
    H = h / scale;
    if (!oldW) {
      ball.x = W * 0.756;
      ball.y = H * 0.714;
      cat = home();
      target = home();
    } else {
      for (const item of [cat, ball, target]) {
        item.x *= W / oldW;
        item.y *= H / oldH;
      }
    }
    arena = { left: 19, right: W - 19, top: 107, bottom: H - 24 };
    alignButton();
    paint();
  }
  function local(e) {
    const r = canvas.getBoundingClientRect();
    return { x: ((e.clientX - r.left) * W) / r.width, y: ((e.clientY - r.top) * H) / r.height };
  }
  function endAction() {
    if (action) sound.stop(action.key);
    action = null;
    hit = null;
  }
  function interrupt() {
    endAction();
    chase = null;
    cuddle = follow = 0;
    if (drag) release(null, true);
    ball.vx = ball.vy = 0;
    sound.clear();
  }
  function swing(key, t) {
    endAction();
    action = { key, start: t, done: t + duration[key] };
    if (['both', 'left', 'right'].includes(key)) hit = t + 0.335 * duration[key];
    if (['meow', 'roll', 'fall', 'purr'].includes(key)) sound.play(key);
    if (key === 'stretch') sound.play('rub');
  }
  function pursue(t, thrown) {
    const side = ball.x > W / 2 ? -1 : 1;
    chase = {
      step: thrown ? 'chase' : 'approach',
      side,
      since: t,
      facing: thrown ? Math.sign(ball.vx) : Math.sign(ball.x - cat.x),
    };
    notify('play');
  }
  function act(key) {
    if (dead || !W) return;
    if (key !== 'play' && !Object.hasOwn(duration, key)) return;
    interrupt();
    const t = now();
    if (key === 'play') {
      pursue(t, false);
      return;
    }
    swing(key, t);
    notify(key);
  }

  // Integrate the exact distance travelled under exponential rolling friction.
  function roll(dt) {
    const decay = exp(-3.6 * dt),
      travel = (1 - decay) / 3.6;
    const oldX = ball.x,
      oldY = ball.y;
    for (const [axis, v, lo, hi] of [
      ['x', 'vx', arena.left, arena.right],
      ['y', 'vy', arena.top, arena.bottom],
    ]) {
      const pos = ball[axis] + ball[v] * travel;
      const wall = clamp(pos, lo, hi);
      ball[axis] = wall - 0.68 * (pos - wall);
      ball[v] *= decay;
      if (wall !== pos) {
        wool.pulse(min(1, abs(ball[v]) / 420));
        ball[v] *= -0.68;
      }
    }
    if (hypot(ball.vx, ball.vy) < 0.5) ball.vx = ball.vy = 0;
    wool.roll((ball.x - oldX) / ballScale, (ball.y - oldY) / ballScale);
  }
  function playBall(t, dt) {
    if (!drag && (ball.vx || ball.vy)) roll(dt);
    if (chase) {
      const gap = dist(cat, ball),
        age = t - chase.since;
      if (chase.step === 'approach' && (gap < 60 || age > 1)) {
        chase.step = 'bat';
        swing(chase.side > 0 ? 'right' : 'left', t);
      } else if (
        chase.step === 'chase' &&
        age > 0.28 &&
        ((hypot(ball.vx, ball.vy) < 96 && gap < 65) || age > 1.2)
      ) {
        chase.step = 'catch';
        swing('both', t);
      }
    }
    if (hit && t >= hit) {
      hit = null;
      sound.play(action.key === 'both' ? 'pats' : 'pat');
      if (chase?.step === 'bat') {
        ball.vx = chase.side * clamp(W * 1.75, 330, 610);
        ball.vy = (ball.y > H * 0.58 ? -1 : 1) * (batSide > 0 ? 145 : 89);
        batSide *= -1;
        chase.step = 'chase';
        chase.since = t;
        action.done = t + 0.08;
        wool.pulse(1);
      } else if (chase?.step === 'catch') {
        ball.vx = ball.vy = 0;
        chase.step = 'caught';
        wool.pulse(1.3);
      }
    }
    if (action && t >= action.done) {
      if (chase?.step === 'caught') chase = null;
      endAction();
    }
    if (drag || chase || ball.vx || ball.vy) alignButton();
    wool.advance(dt, ball.vx / ballScale, ball.vy / ballScale, !!drag, ball.x / ballScale, {
      left: arena.left / ballScale,
      right: arena.right / ballScale,
    });
  }
  function grab(e) {
    if (e.button !== 0 || drag) return;
    e.preventDefault();
    interrupt();
    const p = local(e);
    drag = { id: e.pointerId, dx: ball.x - p.x, dy: ball.y - p.y, time: now(), moved: false };
    toy.setPointerCapture(e.pointerId);
    toy.style.cursor = 'grabbing';
    wool.pulse(0.3);
    notify('play');
  }
  function carry(e) {
    if (e.pointerId !== drag?.id) return;
    const t = now(),
      dt = clamp(t - drag.time, 0.007, 0.12),
      p = local(e);
    const dx = clamp(p.x + drag.dx, arena.left, arena.right) - ball.x;
    const dy = clamp(p.y + drag.dy, arena.top, arena.bottom) - ball.y;
    if (!drag.moved) {
      if (hypot(dx, dy) * scale < 4) return;
      drag.moved = true;
      sound.play('rub');
    }
    ball.x += dx;
    ball.y += dy;
    ball.vx = damp(ball.vx, dx / dt, 34, dt);
    ball.vy = damp(ball.vy, dy / dt, 34, dt);
    wool.roll(dx / ballScale, dy / ballScale);
    drag.time = t;
    alignButton();
  }
  function release(e, cancelled) {
    if (!drag || (e && e.pointerId !== drag.id)) return;
    const { id, time, moved } = drag;
    drag = null;
    if (toy.hasPointerCapture(id)) toy.releasePointerCapture(id);
    toy.style.cursor = 'grab';
    sound.stop('rub');
    const t = now();
    const factor = cancelled
      ? 0
      : min(1, 680 / max(1, hypot(ball.vx, ball.vy))) * exp(-max(0, t - time - 0.05) * 27);
    ball.vx *= factor;
    ball.vy *= factor;
    if (!cancelled && moved) {
      sound.play('drop');
      wool.pulse(0.6);
    }
    if (hypot(ball.vx, ball.vy) > 6) pursue(t, true);
    else {
      ball.vx = ball.vy = 0;
      if (!cancelled && !moved) pursue(t, false);
    }
  }
  listen(toy, 'pointerdown', grab);
  listen(toy, 'pointermove', carry);
  listen(toy, 'pointerup', (e) => release(e, false));
  for (const event of ['pointercancel', 'lostpointercapture'])
    listen(toy, event, (e) => release(e, true));
  listen(toy, 'click', (e) => {
    if (e.detail === 0 && !drag && !chase) act('play');
  });

  function point(e) {
    if (drag || chase || action) return;
    const p = local(e),
      t = now();
    if (cursor && dist(cursor, p) < 0.25) return;
    const travel = cursor ? dist(cursor, p) : 0;
    cursor = p;
    if (dist(head, p) < 31 && travel < 25 && (pose.sit > 0.45 || cuddle > t)) {
      if (cuddle < t) sound.play('purr');
      cuddle = t + 0.95;
      follow = 0;
    } else if (t >= cuddle) {
      target = p;
      follow = t + 0.9;
    }
  }
  listen(canvas, 'pointerdown', (e) => {
    if (e.pointerType === 'touch') {
      touch = { id: e.pointerId, origin: local(e), moved: false };
    } else if (!drag) {
      act(['left', 'both', 'right'][e.button] || 'left');
    }
  });
  listen(canvas, 'pointermove', (e) => {
    if (e.pointerType === 'touch') {
      if (e.pointerId !== touch?.id) return;
      if (dist(touch.origin, local(e)) * scale > 5) touch.moved = true;
    }
    point(e);
  });
  listen(canvas, 'pointerup', (e) => {
    if (e.pointerId === touch?.id) {
      if (!touch.moved) act(dist(head, local(e)) < 29 ? 'purr' : 'left');
      touch = null;
    }
  });
  listen(canvas, 'pointercancel', () => {
    touch = null;
    follow = 0;
  });
  listen(canvas, 'pointerleave', () => {
    cursor = null;
    follow = 0;
  });
  listen(canvas, 'contextmenu', (e) => e.preventDefault());
  listen(
    canvas,
    'wheel',
    (e) => {
      const t = now();
      if (t - wheelTime > 0.92 && !chase && !drag && abs(e.deltaY) > 1 && !reduced.matches) {
        wheelTime = t;
        act('roll');
      }
    },
    { passive: true }
  );

  function paint() {
    c.setTransform(unit, 0, 0, unit, 0, 0);
    c.clearRect(0, 0, W, H);
    const s = draw(c, {
      pose,
      x: cat.x,
      y: cat.y,
      scale: 1,
      yaw,
      tailLag: lag,
      headTurn: lookX,
      loud: 1,
    });
    head = { x: cat.x + s.head[0], y: cat.y + s.head[1] };
    wool.draw(c, ball.x, ball.y, ballScale);
  }
  function update(t, dt) {
    playBall(t, dt);
    const playing = !!(chase || drag),
      petting = t < cuddle;
    const watching = !playing && !action && !petting && t < follow;
    const moving = playing || watching;
    const snap = hit !== null || chase?.step === 'caught';
    const goal = moving ? (playing ? ball : target) : home();
    let dx = goal.x - cat.x,
      dy = goal.y - cat.y;
    let desired = neutral;
    if (moving) {
      const heading = atan2(dx, dy / 0.38);
      if (playing) desired = dist(goal, cat) > 10 ? heading : yaw;
      else desired = dist(goal, cat) > 36 ? heading : neutral;
    } else if (dist(cat, goal) > 33 && !action) desired = atan2(dx, dy / 0.38);
    if (chase) {
      if (chase.step === 'chase' && abs(ball.vx) > 28) chase.facing = Math.sign(ball.vx);
      if (ball.x < 54) chase.facing = -1;
      if (ball.x > W - 54) chase.facing = 1;
      desired = (chase.facing || 1) * (snap ? 0.95 : 1.15);
    }
    const turnBy = turn(desired - yaw) * (1 - exp(-dt * (snap ? 28 : 13)));
    yaw = turn(yaw + turnBy);
    lag = damp(lag, clamp((turnBy / max(dt, 0.007)) * 0.076, -0.85, 0.85), 8, dt);
    let x = goal.x,
      y = goal.y;
    if (playing) {
      x -= sin(yaw) * (snap ? 51 : 43);
      y -= cos(yaw) * 0.37 * (snap ? 51 : 43) - 5;
    } else if (watching) {
      x -= sin(yaw) * 33;
      y += 33;
    }
    x = clamp(x, 50, W - 50);
    y = clamp(y, 112, H - 26);
    if (petting) {
      x = cat.x;
      y = cat.y;
    }
    const previousX = cat.x,
      previousY = cat.y;
    cat.x = damp(cat.x, x, snap ? 34 : 11, dt);
    cat.y = damp(cat.y, y, snap ? 34 : 11, dt);
    const velocity = hypot(cat.x - previousX, cat.y - previousY) / max(dt, 0.001);
    speed = damp(speed, velocity, 14, dt);
    const next =
      action?.key || (petting ? 'pet' : speed > 24 || moving ? (speed > 305 ? 'run' : 'walk') : 'sit');
    if (clip !== next) {
      if (clip === 'pet') sound.stop('purr');
      transition = snap ? 0.05 : next === 'sit' ? 0.31 : 0.15;
      clip = next;
      epoch = t;
      before = pose;
    }
    let phase = ((t - epoch) / (duration[clip] || 4)) % 1;
    if (clip === 'walk' || clip === 'run') {
      stride =
        (stride + (dt * clamp(speed / (clip === 'run' ? 480 : 180), 0.5, 1.5)) / duration[clip]) % 1;
      phase = stride;
    } else if (action) phase = clamp((t - action.start) / duration[clip]);
    const nextPose = sample(clip === 'pet' ? 'sit' : clip, phase, { dragging: !!drag, seated: true });
    let glance = 0;
    if (clip === 'pet') {
      nextPose.love = nextPose.happy = 0.98;
      nextPose.clock = (t - epoch) * 3;
      nextPose.tilt = -0.12 + 0.1 * sin(10 * t);
      nextPose.skull[1] -= 4 + sin(13 * t) * 1.5;
      nextPose.ear = 0.34;
    } else if (clip === 'sit' && cursor) {
      glance = clamp((cursor.x - head.x) / 104, -0.34, 0.43);
      nextPose.gaze = clamp((cursor.y - head.y) / 70, -1, 1);
    } else if (moving) glance = clamp(turn(desired - yaw) * 0.32, -0.3, 0.3);
    lookX = damp(lookX, glance, 13, dt);
    pose = before ? blend(before, nextPose, smooth((t - epoch) / transition)) : nextPose;
    if (t - epoch >= transition) before = null;
    notify(playing ? 'play' : next === 'pet' ? 'purr' : next);
    paint();
  }
  function frame() {
    if (dead || !visible || document.hidden) return;
    raf = requestAnimationFrame(frame);
    if (!W) return;
    const t = now();
    if (
      clip === 'sit' &&
      !action &&
      !chase &&
      !drag &&
      t > follow &&
      t > cuddle &&
      t - last < (reduced.matches ? 0.12 : 0.032)
    )
      return;
    const dt = clamp(t - last, 0.001, 0.05);
    last = t;
    update(t, dt);
  }
  function schedule() {
    cancelAnimationFrame(raf);
    if (!dead && visible && !document.hidden) {
      last = now();
      raf = requestAnimationFrame(frame);
    } else {
      sound.clear();
      if (drag) release(null, true);
    }
  }
  const resizeObserver = new ResizeObserver(resize);
  resizeObserver.observe(canvas);
  const visibility = new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    schedule();
  });
  visibility.observe(canvas);
  listen(document, 'visibilitychange', schedule);
  resize();
  schedule();
  return {
    act,
    setMuted: sound.setMuted,
    destroy() {
      dead = true;
      schedule();
      cleanup.forEach((fn) => fn());
      resizeObserver.disconnect();
      visibility.disconnect();
      toy.remove();
      canvas.style.touchAction = originalTouch;
      delete canvas.dataset.action;
      c.clearRect(0, 0, W, H);
    },
  };
}
