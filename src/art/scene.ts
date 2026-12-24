import { INK, PAPER, YELLOW, heatInks, mix } from './color';
import { randomLook, type Look } from './look';
import { REST, drawHead, drawPerson, inked, type Pose } from './puppet';
import { Rng } from '../core/rng';

type Ctx = CanvasRenderingContext2D;
export type Venue = 'kt' | 'mic' | 'arena';

/** What the show looks like this instant. The screens fill it in, the cameras draw it. */
export interface ShowState {
  venue: Venue;
  t: number;
  heat: number;
  /** Laughter right now, 0 to about 1.6. */
  laugh: number;
  talking: boolean;
  /** 0 when not pausing. 1 is the breaking point. */
  pause: number;
  perfectFrom: number;
  comic: Look;
  /** Seconds since the last punchline landed. */
  sincePunch: number;
  sad: number;
  still: boolean;
  /** The title screen has its own lettering. */
  noSign?: boolean;
}

const bold = (px: number) => `${px}px "Dela Gothic One", sans-serif`;

const crowdRng = new Rng(77);
const BACKS = Array.from({ length: 34 }, () => ({
  look: randomLook(crowdRng), ph: crowdRng.range(0, 6), sp: crowdRng.range(8, 13), s: crowdRng.range(0.86, 1.12), dx: crowdRng.range(-14, 14), arm: crowdRng.next(),
}));
export const FACES_IN_CROWD = Array.from({ length: 14 }, () => ({ look: randomLook(crowdRng), ph: crowdRng.range(0, 6), sp: crowdRng.range(0.8, 1.2) }));

function curtain(ctx: Ctx, w: number, h: number, a: string, b: string, t: number): void {
  ctx.fillStyle = a;
  ctx.fillRect(0, 0, w, h);
  const n = Math.max(7, Math.round(w / 62));
  const s = w / n;
  for (let i = 0; i < n; i++) {
    const sway = Math.sin(t * 0.5 + i * 0.7) * s * 0.05;
    ctx.fillStyle = b;
    ctx.beginPath();
    ctx.moveTo(i * s + s * 0.56, 0);
    ctx.lineTo(i * s + s, 0);
    ctx.quadraticCurveTo(i * s + s * 0.98 + sway, h * 0.6, i * s + s + sway, h);
    ctx.lineTo(i * s + s * 0.44 + sway, h);
    ctx.quadraticCurveTo(i * s + s * 0.62 + sway, h * 0.5, i * s + s * 0.56, 0);
    ctx.fill();
  }
}

function brick(ctx: Ctx, w: number, h: number, a: string, b: string): void {
  ctx.fillStyle = b;
  ctx.fillRect(0, 0, w, h);
  ctx.fillStyle = a;
  const bh = 26;
  const bw = 66;
  for (let y = 0, r = 0; y < h; y += bh, r++) {
    for (let x = r % 2 ? -bw / 2 : 0; x < w; x += bw) {
      ctx.globalAlpha = 0.82 + (((x * 7 + r * 13) | 0) % 5) * 0.045;
      ctx.fillRect(x + 2, y + 2, bw - 4, bh - 4);
    }
  }
  ctx.globalAlpha = 1;
}

function rays(ctx: Ctx, cx: number, cy: number, r: number, color: string, alpha: number, t: number): void {
  if (alpha <= 0.01) return;
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.fillStyle = color;
  ctx.translate(cx, cy);
  ctx.rotate(t * 0.12);
  for (let i = 0; i < 16; i++) {
    const a = (i / 16) * Math.PI * 2;
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r);
    ctx.lineTo(Math.cos(a + 0.2) * r, Math.sin(a + 0.2) * r);
    ctx.fill();
  }
  ctx.restore();
}

function marquee(ctx: Ctx, cx: number, y: number, w: number, text: string, t: number, on: string): void {
  const h = w * 0.26;
  const p = new Path2D();
  p.roundRect(cx - w / 2, y, w, h, h * 0.16);
  inked(ctx, p, '#2a1220', { shade: 0, line: 5 });
  ctx.fillStyle = on;
  ctx.font = bold(h * 0.62);
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  const fit = Math.min(1, (w * 0.86) / ctx.measureText(text).width);
  ctx.save();
  ctx.translate(cx, y + h * 0.53);
  ctx.scale(fit, fit);
  ctx.fillText(text, 0, 0);
  ctx.restore();
  const n = Math.round(w / 17);
  for (let i = 0; i < n; i++) {
    for (const yy of [y, y + h]) {
      ctx.fillStyle = (i + Math.floor(t * 3)) % 3 === 0 ? '#fff' : YELLOW;
      ctx.beginPath();
      ctx.arc(cx - w / 2 + (i + 0.5) * (w / n), yy, 3.4, 0, 7);
      ctx.fill();
    }
  }
}

function sign(ctx: Ctx, w: number, h: number, cx: number, u: number, s: ShowState): void {
  if (s.venue === 'kt') marquee(ctx, cx, Math.max(6, h * 0.025), Math.min(w * 0.78, 380 * u + 60), 'KILL TONY', s.t, '#ff5a3c');
  else if (s.venue === 'mic') marquee(ctx, cx, Math.max(6, h * 0.03), Math.min(w * 0.6, 300 * u + 40), 'OPEN MIC', s.t, '#7fe0ff');
  else marquee(ctx, cx, Math.max(6, h * 0.02), Math.min(w * 0.9, 560 * u), 'KILL TONY LIVE', s.t, '#ffc91f');
}

function comicPose(s: ShowState): Pose {
  const { t } = s;
  const talk = s.talking ? 0.25 + 0.55 * Math.abs(Math.sin(t * 13) * Math.sin(t * 5.3 + 1)) : 0;
  const beat = Math.sin(t * 2.1);
  const grin = Math.min(1, s.laugh);
  const nervous = s.pause > 0 ? s.pause : 0;
  const pose: Pose = {
    ...REST, legs: true, mic: 'right',
    mouth: talk, smile: s.sad > 0.3 ? -0.9 : 0.2 + grin * 0.8, brow: s.talking ? 0.4 + beat * 0.4 : s.pause > 0 ? 0.9 : s.sad > 0.3 ? 0.7 : 0.3,
    tilt: s.talking ? beat * 0.06 : Math.sin(t * 1.2) * 0.02, bob: s.talking ? Math.abs(Math.sin(t * 6.5)) * -7 : Math.sin(t * 2) * 2,
    lookX: s.pause > 0 ? Math.sin(t * 3.2) * 0.8 : Math.sin(t * 0.7) * 0.5, lookY: s.pause > 0 ? 0 : 0.1,
    lids: Math.sin(t * 1.7) > 0.985 ? 1 : s.sad > 0.3 ? 0.3 : 0.08,
    right: [66, 2], left: [-150, 150],
  };
  if (s.talking) {
    pose.left = [-172 + Math.sin(t * 3.4) * 34, 40 + Math.sin(t * 2.6) * 66];
  } else if (s.pause > 0) {
    pose.left = [-186, 6];
    if (nervous > 0.7) pose.bob += Math.sin(t * 46) * (nervous - 0.7) * 9;
  } else if (s.laugh > 0.55) {
    pose.left = [-196, -96 + Math.sin(t * 5) * 10];
  } else if (s.sad > 0.3) {
    pose.left = [-120, 210];
  } else pose.left = [-126, 176];
  return pose;
}

export interface Ha { x: number; y: number; vx: number; vy: number; r: number; s: number; age: number; text: string }

/** Laughter you can see: cut-out HAs thrown up from the crowd. */
export class HaField {
  list: Ha[] = [];
  private due = 0;
  private r = new Rng(5);
  step(dt: number, laugh: number): void {
    this.due += dt * laugh * 13;
    while (this.due > 1) {
      this.due -= 1;
      if (this.list.length < 26) {
        const side = this.r.chance(0.5) ? this.r.range(0.02, 0.3) : this.r.range(0.7, 0.98);
        this.list.push({ x: side, y: 0.86, vx: this.r.range(-0.03, 0.03), vy: this.r.range(-0.5, -0.3), r: this.r.range(-0.4, 0.4), s: this.r.range(0.6, 1) * (0.6 + laugh * 0.6), age: 0, text: this.r.pick(['HA', 'HA', 'HAHA', 'HA!']) });
      }
    }
    for (const h of this.list) {
      h.age += dt;
      h.x += h.vx * dt;
      h.y += h.vy * dt;
      h.vy *= Math.exp(-dt * 1.1);
    }
    this.list = this.list.filter((h) => h.age < 1.5);
  }
  draw(ctx: Ctx, w: number, h: number, color: string): void {
    const u = Math.min(w, h * 1.2);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.lineJoin = 'round';
    for (const a of this.list) {
      const pop = Math.min(1, a.age * 7);
      ctx.save();
      ctx.globalAlpha = Math.min(1, (1.5 - a.age) * 2.4);
      ctx.translate(a.x * w, a.y * h);
      ctx.rotate(a.r);
      ctx.scale(pop, pop);
      ctx.font = bold(u * 0.085 * a.s);
      ctx.strokeStyle = INK;
      ctx.lineWidth = u * 0.02;
      ctx.strokeText(a.text, 0, 0);
      ctx.fillStyle = color;
      ctx.fillText(a.text, 0, 0);
      ctx.restore();
    }
  }
}

/** The main camera: a comic in a spotlight, seen over the crowd. */
export function drawStage(ctx: Ctx, w: number, h: number, s: ShowState, has: HaField | null): void {
  const ink = heatInks(s.heat);
  const floorY = h * 0.97;
  const cx = w * 0.5;
  // Waist-up, like the show shoots it, with room for the sign above.
  const u = Math.min(h / 640, w / 480);
  const headY = h * (s.noSign ? 0.66 : 0.6);

  if (s.venue === 'mic') brick(ctx, w, floorY, mix(ink.curtain, '#6b3a2a', 0.35), mix(ink.fold, INK, 0.45));
  else if (s.venue === 'arena') {
    ctx.fillStyle = mix(INK, ink.fold, 0.4);
    ctx.fillRect(0, 0, w, floorY);
    for (let i = 0; i < 260; i++) {
      const x = ((i * 97.13) % 1000) / 1000;
      const y = ((i * 57.77) % 1000) / 1000;
      const tw = Math.sin(s.t * 2 + i) * 0.5 + 0.5;
      ctx.fillStyle = i % 9 === 0 && tw > 0.8 ? '#fff' : mix(ink.fold, ink.glow, 0.15 + tw * 0.2);
      ctx.fillRect(x * w, floorY * (0.16 + y * 0.8) - (s.laugh > 0.2 ? Math.abs(Math.sin(s.t * 9 + i)) * 4 : 0), 5, 5);
    }
    for (const k of [-1, -0.5, 0.5, 1]) {
      ctx.save();
      ctx.translate(cx + k * w * 0.42, 0);
      ctx.rotate(Math.sin(s.t * 0.6 + k * 3) * 0.3 - k * 0.3);
      ctx.globalAlpha = 0.2;
      ctx.fillStyle = ink.accent;
      ctx.beginPath();
      ctx.moveTo(-6, 0);
      ctx.lineTo(6, 0);
      ctx.lineTo(70, h);
      ctx.lineTo(-70, h);
      ctx.fill();
      ctx.restore();
    }
  } else curtain(ctx, w, floorY, ink.curtain, ink.fold, s.still ? 0 : s.t);

  rays(ctx, cx, headY - 70 * u, Math.max(w, h), ink.accent, Math.max(0, (s.heat - 58) / 42) * 0.32 + Math.min(0.2, s.laugh * 0.16), s.still ? 0 : s.t);

  // Floor, with the spotlight pooled on it.
  ctx.fillStyle = ink.floor;
  ctx.fillRect(0, floorY - 26 * u, w, h);
  ctx.fillStyle = mix(ink.floor, INK, 0.35);
  for (let i = -8; i <= 8; i++) {
    ctx.beginPath();
    ctx.moveTo(cx + i * w * 0.09, floorY - 26 * u);
    ctx.lineTo(cx + i * w * 0.09 + 3, floorY - 26 * u);
    ctx.lineTo(cx + i * w * 0.16 + 5, h);
    ctx.lineTo(cx + i * w * 0.16, h);
    ctx.fill();
  }
  ctx.save();
  ctx.globalAlpha = 0.2;
  ctx.fillStyle = ink.glow;
  ctx.beginPath();
  ctx.moveTo(cx - w * 0.03, -10);
  ctx.lineTo(cx + w * 0.03, -10);
  ctx.lineTo(cx + 250 * u, floorY);
  ctx.lineTo(cx - 250 * u, floorY);
  ctx.fill();
  ctx.globalAlpha = 0.5;
  ctx.beginPath();
  ctx.ellipse(cx, floorY + 6 * u, 215 * u, 30 * u, 0, 0, 7);
  ctx.fill();
  ctx.restore();

  if (!s.noSign) sign(ctx, w, h, cx, u, s);
  ctx.save();
  ctx.translate(cx, headY);
  ctx.scale(u, u);
  const pop = s.sincePunch < 0.22 ? 1 + Math.sin((s.sincePunch / 0.22) * Math.PI) * 0.05 : 1;
  ctx.translate(0, 240);
  ctx.scale(2 - pop, pop);
  ctx.translate(0, -240);
  drawPerson(ctx, s.comic, comicPose(s), s.t);
  ctx.restore();

  crowdBacks(ctx, w, h, s);
  if (has) has.draw(ctx, w, h, mix(YELLOW, '#ffffff', 0.15));
  if (s.pause > 0) iris(ctx, w, h, cx, headY - 118 * u, u, s);
}

function crowdBacks(ctx: Ctx, w: number, h: number, s: ShowState): void {
  const rows = [{ y: 0.945, k: 0.3, c: 0.62 }, { y: 1.05, k: 0.4, c: 0.86 }];
  const glow = heatInks(s.heat).accent;
  const unit = Math.min(h / 520, w / 380);
  let i = 0;
  for (const row of rows) {
    const step = 128 * row.k * unit * 1.02;
    const n = Math.ceil(w / step) + 1;
    for (let k = 0; k < n; k++) {
      const b = BACKS[i++ % BACKS.length];
      const x = k * step + b.dx * row.k * unit - (row.k > 0.35 ? step / 2 : 0);
      const bounce = s.laugh > 0.04 ? Math.abs(Math.sin(s.t * b.sp + b.ph)) * Math.min(1.2, s.laugh) * 34 : Math.sin(s.t * 1.1 + b.ph) * 3;
      const z = row.k * b.s * unit;
      ctx.save();
      ctx.translate(x, h * row.y - bounce * z);
      ctx.scale(z, z);
      ctx.fillStyle = mix(INK, heatInks(s.heat).fold, 0.55 - row.c * 0.5);
      ctx.beginPath();
      ctx.arc(0, -70, 66, 0, 7);
      if (b.look.hair === 'curly') for (const [bx, by] of [[-52, -90], [-30, -126], [10, -134], [48, -106], [62, -66]]) ctx.arc(bx, by, 32, 0, 7);
      if (b.look.hair === 'bun') ctx.arc(0, -146, 28, 0, 7);
      if (b.look.hair === 'long' || b.look.hair === 'bob') ctx.roundRect(-72, -100, 144, 130, 40);
      ctx.fill();
      ctx.beginPath();
      ctx.roundRect(-104, -8, 208, 400, 60);
      ctx.fill();
      // Hands go up when it really hits.
      if (s.laugh > 0.85 && b.arm > 0.72) {
        ctx.lineWidth = 34;
        ctx.lineCap = 'round';
        ctx.strokeStyle = ctx.fillStyle;
        ctx.beginPath();
        ctx.moveTo(84, 30);
        ctx.lineTo(112 + Math.sin(s.t * 11 + b.ph) * 16, -150);
        ctx.stroke();
      }
      ctx.strokeStyle = glow;
      ctx.globalAlpha = 0.55;
      ctx.lineWidth = 6;
      ctx.beginPath();
      ctx.arc(0, -70, 63, -2.5, -0.64);
      if (!['curly', 'bun'].includes(b.look.hair)) ctx.stroke();
      ctx.restore();
    }
  }
}

/** The pause: the spotlight closes on the comic. Let go just before it meets the ring. */
function iris(ctx: Ctx, w: number, h: number, cx: number, cy: number, u: number, s: ShowState): void {
  const target = 128 * u;
  const start = Math.min(Math.max(w, h) * 0.62, target * 3.2);
  const radius = (x: number) => Math.max(target * 0.55, start + (target - start) * x);
  const r = radius(s.pause);
  const broke = s.pause > 1;
  ctx.save();
  ctx.fillStyle = INK;
  ctx.globalAlpha = 0.36 + Math.min(1, s.pause) * 0.42;
  ctx.beginPath();
  ctx.rect(0, 0, w, h);
  ctx.arc(cx, cy, r, 0, Math.PI * 2, true);
  ctx.fill('evenodd');
  ctx.globalAlpha = 1;
  // The gold band is the perfect zone.
  const outer = radius(s.perfectFrom);
  ctx.strokeStyle = YELLOW;
  ctx.globalAlpha = 0.9;
  ctx.lineWidth = Math.max(5, outer - target);
  ctx.beginPath();
  ctx.arc(cx, cy, (outer + target) / 2, 0, 7);
  ctx.globalAlpha = 0.42;
  ctx.stroke();
  ctx.globalAlpha = 1;
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.arc(cx, cy, target, 0, 7);
  ctx.stroke();
  const hot = s.pause >= s.perfectFrom && !broke;
  ctx.strokeStyle = broke ? '#7f93d8' : hot ? YELLOW : PAPER;
  ctx.lineWidth = hot ? 10 : 6;
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, 7);
  ctx.stroke();
  ctx.restore();
}

// --- The other camera ---------------------------------------------------------------

export type Mood = 'watch' | 'laugh' | 'bored' | 'lean' | 'talk' | 'shock';

export function seatedPose(mood: Mood, t: number, ph: number, level: number): Pose {
  const p: Pose = { ...REST, left: [-96, 168], right: [96, 168], lookX: 0.7, tilt: Math.sin(t * 0.9 + ph) * 0.03, lids: Math.sin(t * 1.3 + ph * 2) > 0.985 ? 1 : 0.1 };
  if (mood === 'laugh') {
    const l = Math.min(1, level);
    return { ...p, laugh: l, tilt: Math.sin(t * 3 + ph) * 0.1, right: l > 0.7 ? [70, 120 + Math.sin(t * 17 + ph) * 26] : p.right, bob: -4 };
  }
  if (mood === 'bored') return { ...p, lids: 0.55, smile: -0.5, brow: -0.1, tilt: 0.14, right: [84, -36], lookX: -0.3, lookY: 0.4 };
  if (mood === 'lean') return { ...p, brow: 0.8, smile: 0.5, bob: 10, lookX: 0.9 };
  if (mood === 'shock') return { ...p, brow: 1, mouth: 0.7, smile: -0.2, left: [-130, -10], right: [130, -10] };
  if (mood === 'talk') return { ...p, mouth: 0.2 + 0.6 * Math.abs(Math.sin(t * 12 + ph) * Math.sin(t * 4.7)), brow: 0.3 + Math.sin(t * 2.4) * 0.5, tilt: Math.sin(t * 2.2) * 0.06, right: [130 + Math.sin(t * 3) * 20, 70 + Math.sin(t * 2.3) * 40] };
  return p;
}

export interface Seat { look: Look; mood: Mood; name?: string }

export function drawDesk(ctx: Ctx, w: number, h: number, seats: Seat[], t: number, heat: number, level: number, focus = -1): void {
  const ink = heatInks(heat);
  curtain(ctx, w, h, mix(ink.fold, INK, 0.15), mix(ink.fold, INK, 0.45), t * 0.4);
  const n = seats.length;
  const gap = w / n;
  const u = Math.min(gap / 292, h / 450);
  const deskY = h * 0.84;
  seats.forEach((s, i) => {
    const big = i === focus ? 1.12 : 1;
    ctx.save();
    ctx.translate(gap * (i + 0.5), deskY - 86 * u);
    ctx.scale(u * big, u * big);
    if (focus >= 0 && i !== focus) ctx.globalAlpha = 1;
    drawPerson(ctx, s.look, seatedPose(s.mood, t, i * 2.1, level), t + i);
    ctx.restore();
  });
  ctx.fillStyle = INK;
  ctx.fillRect(0, deskY - 4, w, h);
  ctx.fillStyle = '#8c3f1c';
  ctx.fillRect(0, deskY, w, h);
  ctx.fillStyle = '#b5592a';
  ctx.fillRect(0, deskY, w, Math.max(5, h * 0.035));
  seats.forEach((s, i) => {
    const x = gap * (i + 0.5) + gap * 0.26;
    ctx.strokeStyle = INK;
    ctx.lineWidth = 8 * u;
    ctx.beginPath();
    ctx.moveTo(x, deskY + 4);
    ctx.lineTo(x - 26 * u, deskY - 62 * u);
    ctx.stroke();
    ctx.fillStyle = INK;
    ctx.beginPath();
    ctx.ellipse(x - 28 * u, deskY - 70 * u, 15 * u, 20 * u, -0.4, 0, 7);
    ctx.fill();
    if (s.name && h > 86) {
      ctx.font = `800 ${Math.max(10, Math.min(15, gap * 0.1))}px "Bricolage Grotesque Variable", sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillStyle = PAPER;
      ctx.fillText(s.name, gap * (i + 0.5), deskY + (h - deskY) * 0.6);
    }
  });
}

export function drawCrowdFaces(ctx: Ctx, w: number, h: number, t: number, heat: number, level: number): void {
  const ink = heatInks(heat);
  ctx.fillStyle = mix(ink.fold, INK, 0.5);
  ctx.fillRect(0, 0, w, h);
  const cols = Math.max(4, Math.round(w / Math.max(70, h * 0.62)));
  const gap = w / cols;
  const u = gap / 205;
  for (let row = 0; row < 2; row++) {
    for (let i = 0; i <= cols; i++) {
      const f = FACES_IN_CROWD[(row * 5 + i * 3) % FACES_IN_CROWD.length];
      const l = Math.min(1, level * f.sp);
      ctx.save();
      ctx.translate(gap * (i + (row ? 0.5 : 0)), h * (row ? 1.08 : 0.74) + (l > 0.1 ? Math.sin(t * 19 + f.ph) * 9 * u * l : 0));
      ctx.scale(u, u);
      ctx.rotate(Math.sin(t * 2.4 + f.ph) * 0.1 * (0.3 + l));
      const body = new Path2D();
      body.roundRect(-104, 6, 208, 200, 60);
      inked(ctx, body, f.look.top, { shade: 0.2 });
      drawHead(ctx, f.look, { ...REST, laugh: l, mouth: l * 0.8, smile: l > 0.2 ? 1 : -0.2, lids: l < 0.1 ? 0.35 : 0, lookY: -0.4 });
      ctx.restore();
      if (row === 0) {
        ctx.fillStyle = mix(ink.fold, INK, 0.5);
        ctx.globalAlpha = 0.12;
        ctx.fillRect(0, 0, w, h);
        ctx.globalAlpha = 1;
      }
    }
  }
}

/** The bucket, with slips in it. `lift` raises a slip out of it, 0 to 1. */
export function drawBucket(ctx: Ctx, cx: number, base: number, u: number, t: number, shake = 0): void {
  ctx.save();
  ctx.translate(cx + Math.sin(t * 40) * shake * 6 * u, base);
  ctx.rotate(Math.sin(t * 31) * shake * 0.05);
  ctx.scale(u, u);
  const r = new Rng(3);
  for (let i = 0; i < 16; i++) {
    ctx.save();
    ctx.translate(r.range(-112, 112), -262 + r.range(-26, 12));
    ctx.rotate(r.range(-0.9, 0.9));
    const s = new Path2D();
    s.rect(-34, -14, 68, 30);
    inked(ctx, s, i % 5 === 0 ? '#ffe9a0' : PAPER, { shade: 0, line: 5 });
    ctx.restore();
  }
  const handle = new Path2D('M-140 -250 C-190 -420 190 -420 140 -250');
  ctx.strokeStyle = INK;
  ctx.lineWidth = 22;
  ctx.stroke(handle);
  ctx.strokeStyle = '#c9c6d2';
  ctx.lineWidth = 8;
  ctx.stroke(handle);
  const body = new Path2D('M-148 -250 L-108 -8 C-104 8 104 8 108 -8 L148 -250 C100 -226 -100 -226 -148 -250Z');
  inked(ctx, body, '#e4311f', { shade: 0.3, dx: -60, dy: 0 });
  inked(ctx, new Path2D('M-152 -258 C-100 -230 100 -230 152 -258 L150 -230 C100 -204 -100 -204 -150 -230Z'), '#ff6a4a', { shade: 0 });
  ctx.fillStyle = PAPER;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = bold(46);
  ctx.fillText('SIGN', 0, -146);
  ctx.fillText('UPS', 0, -92);
  ctx.restore();
}

export type Feeling = 'proud' | 'shock' | 'tired' | 'shrug' | 'think';

/** Your comic on a poster burst, for the moments between shows. */
export function drawMoment(ctx: Ctx, w: number, h: number, look: Look, feeling: Feeling, a: string, b: string, t: number, still: boolean): void {
  ctx.fillStyle = a;
  ctx.fillRect(0, 0, w, h);
  rays(ctx, w / 2, h * 0.55, w + h, b, 1, still ? 0 : t);
  const u = h / 440;
  const blink = Math.sin(t * 1.7) > 0.985 ? 1 : 0;
  const poses: Record<Feeling, Partial<Pose>> = {
    proud: { smile: 0.9, brow: 0.5, left: [-190, -70 + Math.sin(t * 4) * 8], right: [150, 130], mouth: 0.35 },
    shock: { mouth: 0.8, smile: -0.3, brow: 1, left: [-150, -20], right: [150, -20], bob: Math.sin(t * 24) * 1.5 },
    tired: { lids: 0.6, smile: -0.4, brow: -0.1, tilt: 0.16 + Math.sin(t) * 0.02, bob: 14 },
    shrug: { smile: 0.1, brow: 0.9, left: [-200, 30], right: [200, 30], tilt: 0.12, bob: Math.sin(t * 2) * 4 },
    think: { smile: 0, brow: 0.4, right: [44, 6], lookX: Math.sin(t * 0.9) * 0.9, lookY: -0.6, tilt: -0.06 },
  };
  const p: Pose = { ...REST, lids: blink, ...poses[feeling] };
  ctx.save();
  ctx.translate(w / 2, h * 0.68);
  ctx.scale(u, u);
  drawPerson(ctx, look, p, t);
  ctx.restore();
}
