// The demo owns only this canvas and the small, movable hit target for the yarn.
import { blend, draw, duration, sample } from './rig.js?v=3';
import { makeToy } from './yarn.js?v=3';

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
  const ready = new Map();
  function prepare(name) {
    if (!ready.has(name)) ready.set(name, new Audio(new URL(name + '.mp3', base)));
    return ready.get(name);
  }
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
    const sound = prepare(name);
    ready.delete(name);
    sound.volume = id === 'meow' ? 0.66 : 0.42;
    sound.onended = () => {
      if (active.get(id) === sound) active.delete(id);
    };
    active.set(id, sound);
    sound.play().catch(() => {
      if (active.get(id) === sound) stop(id);
    });
  }
  return {
    play,
    stop,
    clear,
    setMuted(v) {
      muted = !!v;
      if (muted) clear();
      else for (const name of ['mew-1', 'mew-2', 'purr', 'roll']) prepare(name);
    },
  };
}

export function mount(canvas, options = {}) {
  let appearance = options.cat === 'ink' ? 'ink' : 'lumi';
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
    lookX = 0,
    lookY = 0,
    vx = 0,
    vy = 0,
    spin = 0,
    heading = neutral,
    gait = 0,
    holdUntil = 0,
    strokeSince = 0,
    strokeLength = 0,
    pointerTime = 0;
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
  let toyLeft = 0, toyTop = 0, prevX, prevY;
  function alignButton() {
    const x = toyLeft + scale * ball.x;
    const y = toyTop + scale * ball.y;
    if (x === prevX && y === prevY) return;
    prevX = x;
    prevY = y;
    toy.style.transform = 'translate3d(' + x + 'px,' + y + 'px,0)';
  }
  function resize() {
    const w = canvas.clientWidth,
      h = canvas.clientHeight;
    if (!w || !h) return;
    const dpr = min(2.5, window.devicePixelRatio || 1);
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
    const size = max(46, scale * ballScale * 53);
    toyLeft = canvas.offsetLeft - size / 2;
    toyTop = canvas.offsetTop - size / 2;
    toy.style.width = toy.style.height = size + 'px';
    arena = { left: 19, right: W - 19, top: 107, bottom: H - 24 };
    alignButton();
    paint();
  }
  function local(e) {
    const r = canvas.getBoundingClientRect();
    return { x: ((e.clientX - r.left) * W) / r.width, y: ((e.clientY - r.top) * H) / r.height };
  }
  function endAction(finished = false) {
    // Leave short samples time to finish even on a slow initial fetch.
    if (action && (!finished || action.key === 'purr')) sound.stop(action.key);
    action = null;
    hit = null;
  }
  function interrupt() {
    endAction();
    chase = null;
    cuddle = follow = 0;
    strokeSince = strokeLength = 0;
    if (drag) release(null, true);
    ball.vx = ball.vy = 0;
    sound.clear();
  }
  function swing(key, t) {
    endAction();
    if (clip === key) {
      before = pose;
      epoch = t;
      transition = 0.12;
    }
    action = { key, start: t, done: t + duration[key] };
    if (['both', 'left', 'right'].includes(key)) hit = t + 0.335 * duration[key];
    if (['meow', 'roll', 'fall', 'purr'].includes(key)) sound.play(key);
    if (key === 'stretch') sound.play('rub');
  }
  function pursue(t, thrown) {
    chase = {
      step: thrown ? 'chase' : 'approach',
      since: t,
      facing: Math.sign(ball.x - cat.x) || (ball.x > W / 2 ? 1 : -1),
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
      const aligned = abs(turn(chase.facing * 1.14 - yaw)) < 0.6;
      if (chase.step === 'approach' && ((gap < 57 && aligned) || age > 0.88)) {
        chase.step = 'bat';
        swing(chase.facing > 0 ? 'right' : 'left', t);
      } else if (
        chase.step === 'chase' &&
        age > 0.28 &&
        ((hypot(ball.vx, ball.vy) < 105 && gap < 61 && aligned) || age > 1.2)
      ) {
        chase.step = 'catch';
        swing('both', t);
      }
    }
    if (hit && t >= hit) {
      hit = null;
      sound.play(action.key === 'both' ? 'pats' : 'pat');
      if (chase?.step === 'bat') {
        // Kick away from the paw. Close to a wall, let the rebound
        // carry the ball back across the playing area.
        const room = chase.facing > 0 ? arena.right - ball.x : ball.x - arena.left;
        const travel = room < W * 0.32 ? (room * 1.68 + W * 0.23) / 0.68 : room * 0.91;
        ball.vx = chase.facing * clamp(travel * 3.6, 370, 960);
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
      if (!chase) holdUntil = t + 0.35;
      endAction(true);
    }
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
    const interval = t - pointerTime;
    const near = dist(head, p);
    cursor = p;
    pointerTime = t;
    // Require a short, deliberate stroke. Crossing the forehead while
    // moving to the other side should never lock out pointer tracking.
    if (near < 29 && (pose.sit > 0.62 || cuddle > t) &&
        travel < 16 && travel < 355 * max(interval, 0.006)) {
      if (!strokeSince || interval > 0.19) {
        strokeSince = t;
        strokeLength = 0;
      }
      strokeLength += travel;
      if ((t - strokeSince > 0.115 && strokeLength > 9) || cuddle > t) {
        if (cuddle < t) sound.play('purr');
        cuddle = t + 0.65;
        follow = 0;
      }
      if (clip === 'sit' || cuddle > t) return;
    } else {
      strokeSince = strokeLength = 0;
    }
    if (near > 41) cuddle = 0;
    if (t < cuddle) return;
    target = p;
    if (clip !== 'sit' || dist(cat, p) > 54 || follow > t) follow = t + 1.2;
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
  listen(canvas, 'pointerleave', (e) => {
    if (e.relatedTarget === toy) return;
    cursor = null;
    strokeSince = strokeLength = 0;
    follow = min(follow, now() + 0.22);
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
    alignButton();
    c.setTransform(unit, 0, 0, unit, 0, 0);
    c.clearRect(0, 0, W, H);
    const s = draw(c, {
      cat: appearance,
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
  // Steer from the velocity of the body. Facing is independent of the final
  // pointer offset, so a tiny move around the nose cannot flip it by 180°.
  function update(t, dt) {
    playBall(t, dt);
    const playing = !!(chase || drag);
    const petting = t < cuddle;
    const watching = !playing && !action && !petting && t < follow;
    const contact = chase?.step === 'bat' || chase?.step === 'catch' || chase?.step === 'caught';
    const hold = !playing && !watching && (petting || action || t < holdUntil);
    const goal = playing ? ball : watching ? target : hold ? cat : home();
    let x = goal.x, y = goal.y;
    if (playing) {
      // Approach the ball from its free side and keep that side through
      // impact. Turn only once the rolling ball has passed the shoulders.
      if (chase && !contact) {
        if (chase.step === 'chase' && abs(ball.vx) > 145 && abs(ball.x - cat.x) < 60)
          chase.facing = Math.sign(ball.vx);
        else if (ball.x < 63) chase.facing = -1;
        else if (ball.x > W - 63) chase.facing = 1;
        else if (abs(ball.x - cat.x) > 17) chase.facing = Math.sign(ball.x - cat.x);
      }
      const side = chase ? chase.facing : Math.sign(ball.x - cat.x) || 1;
      if (chase) {
        x -= side * (contact ? 46 : 40);
        y -= contact ? 3 : 1;
      } else {
        const r = max(45, dist(ball, cat));
        x -= 40 * (ball.x - cat.x) / r;
        y -= 17 * (ball.y - cat.y) / r;
      }
    } else if (watching) {
      // Map the full input height to usable floor space under the ears.
      y = 100 + goal.y * (H - 124) / H;
      const offset = clamp((x - cat.x) / 44, -1, 1);
      x -= offset * 18;
    }
    // Let Lumi turn without cropping a cheek or the seated tail on the
    // right. During play the front paw still reaches the ball at either wall.
    if (appearance === 'lumi') x = clamp(x, 65, W - (playing ? 65 : 72));
    else x = clamp(x, 44, W - 44);
    y = clamp(y, playing ? 99 : 101, H - 23);
    const dx = x - cat.x, dy = y - cat.y;
    const gap = hypot(dx, dy);
    // Limit velocity and acceleration separately. A long pointer jump no
    // longer moves the body most of the way across the stage in a few frames.
    const maxSpeed = contact ? 420 : playing ? 555 : watching ? 462 : 345;
    const rate = contact ? 32 : playing ? 16 : watching ? 13 : 10;
    const drive = min(rate, maxSpeed / max(0.01, gap));
    const ax = dx * drive - vx, ay = dy * drive - vy;
    const accel = contact ? 7200 : playing ? 5300 : 3950;
    const k = min(1 - exp(-dt * (contact ? 80 : 38)), accel * dt / max(0.01, hypot(ax, ay)));
    vx += ax * k;
    vy += ay * k;
    cat.x += vx * dt;
    cat.y += vy * dt;
    const velocity = hypot(vx, vy);
    speed = damp(speed, velocity, 20, dt);

    if (chase) heading = chase.facing * (contact ? 1.14 : 1.22);
    else if (drag && dist(ball, cat) > 14) heading = atan2(ball.x - cat.x, (ball.y - cat.y) / 0.45);
    else if (hold || (!playing && gap < 4 && speed < 38)) heading = neutral;
    else if (velocity > 36 && gap > 7) heading = atan2(vx, vy / 0.61);
    const error = turn(heading - yaw);
    const maxTurn = playing ? 12.6 : 9.2;
    const aim = clamp(error * (contact ? 22 : 13), -maxTurn, maxTurn);
    spin = damp(spin, aim, contact ? 48 : 29, dt);
    yaw += spin * dt;
    lag = damp(lag, clamp(spin * 0.072, -0.85, 0.85), 9, dt);

    // One foot cycle runs continuously from walk into run. A little hysteresis
    // keeps small variations in input speed from restarting transitions.
    const stepping = clip === 'walk' || clip === 'run';
    const moving = speed > (stepping ? 14 : 32) || (playing && !contact);
    const next = action?.key || (petting ? 'pet' : moving ?
      (speed > (clip === 'run' ? 235 : 295) ? 'run' : 'walk') : 'sit');
    const onFeet = next === 'walk' || next === 'run';
    if (clip !== next) {
      if (clip === 'pet' && next !== 'purr') sound.stop('purr');
      if (!stepping || !onFeet) {
        transition = contact ? 0.085 : next === 'sit' ? 0.32 : onFeet ? 0.16 : 0.14;
        epoch = t;
        before = pose;
      }
      clip = next;
    }
    let nextPose;
    if (onFeet) {
      gait = damp(gait, smooth((speed - 158) / 175), 15, dt);
      const cadence = clamp(0.68 + speed / 152, 0.7, 3.55);
      stride = (stride + cadence * dt) % 1;
      const opts = { dragging: !!drag };
      const walk = sample('walk', stride, opts);
      nextPose = blend(walk, sample('run', stride, opts), gait);
      // The run and walk clips originally used opposite tail phases.
      // Keep a single continuous wave as the gait changes.
      nextPose.tip = -stride * PI * 2;
    } else {
      const phase = action ? clamp((t - action.start) / duration[clip])
        : ((t - epoch) / (duration[clip] || 4)) % 1;
      nextPose = sample(clip === 'pet' ? 'sit' : clip, phase, { seated: true });
    }
    let glance = 0, elevation = 0;
    if (clip === 'pet') {
      nextPose.love = nextPose.happy = 0.98;
      nextPose.clock = (t - epoch) * 3;
      nextPose.tilt = -0.12 + 0.1 * sin(10 * t);
      nextPose.skull[1] -= 4 + sin(13 * t) * 1.5;
      nextPose.ear = 0.34;
    } else if (clip === 'sit' && cursor) {
      glance = clamp((cursor.x - head.x) / 104, -0.34, 0.43);
      elevation = clamp((cursor.y - head.y) / 70, -1, 1);
    } else if (moving) glance = clamp(spin * 0.034, -0.3, 0.3);
    lookX = damp(lookX, glance, 13, dt);
    lookY = damp(lookY, elevation, 14, dt);
    nextPose.gaze += lookY;
    pose = before ? blend(before, nextPose, smooth((t - epoch) / transition)) : nextPose;
    if (t - epoch >= transition) before = null;
    notify(playing ? 'play' : next === 'pet' ? 'purr' : next);
  }
  function frame(timestamp) {
    if (dead || !visible || document.hidden) return;
    raf = requestAnimationFrame(frame);
    if (!W) return;
    const t = timestamp / 1000;
    if (t <= last) return;
    if (reduced.matches && clip === 'sit' && !action && !chase && !drag &&
        t > follow && t > cuddle && !before && t - last < 0.12) return;
    // Integrate at most 1/120 s per step, paint once per display callback.
    // Resume from a bounded interval after a long task or a background tab.
    const elapsed = min(t - last, 0.05);
    const count = Math.ceil(elapsed * 120 - 1e-6) || 1;
    const dt = elapsed / count;
    last = t;
    for (let i = 1; i <= count; i++) update(t - (count - i) * dt, dt);
    paint();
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
    setCat(id) {
      if (dead || id === appearance || (id !== 'lumi' && id !== 'ink')) return;
      appearance = id;
      if (W) paint();
    },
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
