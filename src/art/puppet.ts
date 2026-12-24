import { INK, PAPER, mix } from './color';
import type { Look } from './look';

/**
 * Cartoon people: flat color, thick ink outlines, halftone shadow. Units are
 * roughly pixels at full size with the origin where the neck meets the
 * shoulders. A head is about 200 tall.
 */
export interface Pose {
  /** 0 closed, 1 wide open. */
  mouth: number;
  /** -1 frown, 1 grin. */
  smile: number;
  /** 0 to 1: eyes shut, head back, shoulders going. */
  laugh: number;
  /** -1 angry, 1 raised. */
  brow: number;
  /** 0 open, 1 shut. */
  lids: number;
  lookX: number;
  lookY: number;
  tilt: number;
  bob: number;
  /** Hand targets from the origin. null hangs the arm. */
  left: [number, number] | null;
  right: [number, number] | null;
  mic: 'left' | 'right' | null;
  legs: boolean;
}

export const REST: Pose = {
  mouth: 0, smile: 0.2, laugh: 0, brow: 0, lids: 0, lookX: 0, lookY: 0, tilt: 0, bob: 0, left: null, right: null, mic: null, legs: false,
};

type Ctx = CanvasRenderingContext2D;
const LINE = 9;

let dots: HTMLCanvasElement | null = null;
const patterns = new WeakMap<Ctx, CanvasPattern>();

function halftone(ctx: Ctx): CanvasPattern | string {
  if (!dots) {
    dots = document.createElement('canvas');
    dots.width = dots.height = 14;
    const d = dots.getContext('2d')!;
    d.fillStyle = INK;
    for (const [x, y] of [[3.5, 3.5], [10.5, 10.5]]) {
      d.beginPath();
      d.arc(x, y, 2.7, 0, 7);
      d.fill();
    }
  }
  let p = patterns.get(ctx);
  if (!p) {
    p = ctx.createPattern(dots, 'repeat')!;
    patterns.set(ctx, p);
  }
  return p;
}

/** Fills a shape, shades its right edge with dots, then inks the outline. */
export function inked(ctx: Ctx, path: Path2D, fill: string, opts: { shade?: number; line?: number; dx?: number; dy?: number } = {}): void {
  const { shade = 0.2, line = LINE, dx = -26, dy = -14 } = opts;
  ctx.fillStyle = fill;
  ctx.fill(path);
  if (shade > 0) {
    ctx.save();
    ctx.clip(path);
    const far = new Path2D();
    far.rect(-2000, -2000, 4000, 4000);
    far.addPath(path, new DOMMatrix().translate(dx, dy));
    ctx.globalAlpha *= shade * 2.1;
    ctx.fillStyle = halftone(ctx);
    ctx.fill(far, 'evenodd');
    ctx.restore();
  }
  if (line > 0) {
    ctx.lineWidth = line;
    ctx.strokeStyle = INK;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.stroke(path);
  }
}

const P = (d: string) => new Path2D(d);

const FACES: Record<Look['face'], Path2D> = {
  round: P('M-84 -120 C-88 -196 -44 -218 0 -218 C44 -218 88 -196 84 -120 C82 -58 48 -22 0 -22 C-48 -22 -82 -58 -84 -120Z'),
  long: P('M-70 -140 C-74 -208 -38 -226 0 -226 C38 -226 74 -208 70 -140 C68 -84 52 -6 0 -4 C-52 -6 -68 -84 -70 -140Z'),
  square: P('M-84 -150 C-86 -206 -46 -218 0 -218 C46 -218 86 -206 84 -150 L80 -62 C76 -28 48 -14 0 -14 C-48 -14 -76 -28 -80 -62Z'),
  pear: P('M-68 -156 C-68 -210 -36 -220 0 -220 C36 -220 68 -210 68 -156 C70 -130 98 -108 92 -70 C86 -30 48 -14 0 -14 C-48 -14 -86 -30 -92 -70 C-98 -108 -70 -130 -68 -156Z'),
};
const EAR_X: Record<Look['face'], number> = { round: 84, long: 70, square: 84, pear: 76 };
const BEARD_FULL = P('M-88 -112 C-70 -98 -60 -84 -34 -86 C-14 -92 14 -92 34 -86 C60 -84 70 -98 88 -112 C98 -50 60 10 0 14 C-60 10 -98 -50 -88 -112Z');

function hairBack(ctx: Ctx, l: Look): void {
  const c = l.hairColor;
  if (l.hair === 'long') inked(ctx, P('M-92 -150 C-110 -240 110 -240 92 -150 C104 -80 122 -10 104 44 C70 60 40 40 0 40 C-40 40 -70 60 -104 44 C-122 -10 -104 -80 -92 -150Z'), c);
  else if (l.hair === 'bob') inked(ctx, P('M-94 -140 C-112 -248 112 -248 94 -140 C112 -90 116 -50 98 -34 C60 -18 -60 -18 -98 -34 C-116 -50 -112 -90 -94 -140Z'), c);
  else if (l.hair === 'bun') inked(ctx, P('M-44 -236 C-52 -290 52 -290 44 -236 C36 -208 -36 -208 -44 -236Z'), c);
  else if (l.hair === 'mullet') inked(ctx, P('M-88 -150 C-104 -90 -112 -10 -92 36 C-50 22 50 22 92 36 C112 -10 104 -90 88 -150Z'), c);
}

function hairFront(ctx: Ctx, l: Look): void {
  const c = l.hairColor;
  switch (l.hair) {
    case 'short':
      inked(ctx, P('M-88 -128 C-108 -236 -30 -254 18 -246 C82 -244 104 -190 88 -128 C80 -150 74 -164 62 -176 C20 -166 -30 -170 -62 -182 C-74 -166 -82 -150 -88 -128Z'), c);
      break;
    case 'slick':
      inked(ctx, P('M-78 -136 C-96 -226 -50 -262 6 -258 C66 -258 96 -214 78 -136 C74 -160 66 -182 48 -196 C10 -210 -30 -204 -50 -190 C-66 -176 -74 -160 -78 -136Z'), c);
      ctx.strokeStyle = mix(c, '#ffffff', 0.35);
      ctx.lineWidth = 6;
      ctx.stroke(P('M-46 -222 C-20 -240 20 -242 44 -228'));
      break;
    case 'curly': {
      const p = new Path2D();
      const blobs = [[-84, -150, 28], [-86, -194, 32], [-56, -230, 34], [-12, -246, 36], [34, -240, 34], [72, -212, 32], [88, -168, 28], [46, -200, 30], [0, -206, 30], [-44, -196, 28]];
      for (const [x, y, r] of blobs) {
        p.moveTo(x + r, y);
        p.arc(x, y, r, 0, 7);
      }
      ctx.lineWidth = LINE * 2;
      ctx.strokeStyle = INK;
      ctx.stroke(p);
      inked(ctx, p, c, { line: 0 });
      break;
    }
    case 'long':
    case 'bob':
      inked(ctx, P('M-94 -110 C-108 -246 -30 -254 4 -248 C80 -252 108 -196 94 -110 C86 -150 70 -180 26 -200 C-8 -176 -60 -166 -82 -150 C-88 -138 -92 -126 -94 -110Z'), c);
      break;
    case 'bun':
      inked(ctx, P('M-86 -138 C-96 -236 -36 -246 0 -246 C36 -246 96 -236 86 -138 C70 -180 40 -198 0 -198 C-40 -198 -70 -180 -86 -138Z'), c);
      break;
    case 'mullet':
      inked(ctx, P('M-90 -122 C-108 -232 -44 -252 0 -250 C44 -252 108 -232 90 -122 C84 -148 78 -160 68 -172 C44 -158 30 -178 12 -164 C-4 -180 -26 -156 -42 -172 C-60 -160 -80 -156 -90 -122Z'), c);
      break;
    case 'mohawk':
      inked(ctx, P('M-30 -204 C-46 -256 -36 -290 -22 -306 C-14 -290 -8 -296 2 -318 C10 -298 18 -300 30 -306 C42 -284 44 -250 30 -204 C12 -214 -12 -214 -30 -204Z'), c);
      break;
    case 'bald':
      ctx.strokeStyle = 'rgba(255,255,255,.65)';
      ctx.lineWidth = 9;
      ctx.stroke(P('M-46 -184 C-36 -198 -22 -204 -8 -206'));
  }
}

function extras(ctx: Ctx, l: Look): void {
  if (l.extra === 'cap') {
    inked(ctx, P('M-90 -160 C-96 -250 -40 -262 0 -262 C40 -262 96 -250 90 -160 C40 -178 -40 -178 -90 -160Z'), l.top === '#24222e' ? '#e4311f' : '#24222e');
    inked(ctx, P('M-92 -162 C-60 -186 60 -186 92 -162 C116 -150 112 -138 94 -140 C50 -154 -50 -154 -94 -140 C-112 -138 -116 -150 -92 -162Z'), l.top === '#24222e' ? '#b8200f' : '#3a3648');
  } else if (l.extra === 'beanie') {
    inked(ctx, P('M-88 -168 C-92 -270 92 -270 88 -168Z'), '#ef6a2c');
    inked(ctx, P('M-94 -186 L94 -186 C100 -172 100 -164 94 -152 L-94 -152 C-100 -164 -100 -172 -94 -186Z'), '#c84d14');
  } else if (l.extra === 'headphones') {
    ctx.strokeStyle = INK;
    ctx.lineWidth = 26;
    const band = P('M-96 -130 C-104 -276 104 -276 96 -130');
    ctx.stroke(band);
    ctx.strokeStyle = '#4a4658';
    ctx.lineWidth = 10;
    ctx.stroke(band);
    for (const s of [-1, 1]) {
      const p = new Path2D();
      p.ellipse(s * 98, -118, 24, 38, 0, 0, 7);
      inked(ctx, p, '#e4311f');
    }
  } else if (l.extra === 'earrings') {
    for (const s of [-1, 1]) {
      const p = new Path2D();
      p.arc(s * EAR_X[l.face] * 1.06, -72, 10, 0, 7);
      inked(ctx, p, '#ffc91f', { shade: 0, line: 6 });
    }
  }
}

function eyes(ctx: Ctx, l: Look, p: Pose): void {
  const y = -138;
  const shut = p.laugh > 0.45;
  for (const s of [-1, 1]) {
    const x = s * 31;
    if (shut) {
      ctx.strokeStyle = INK;
      ctx.lineWidth = 11;
      ctx.lineCap = 'round';
      ctx.beginPath();
      ctx.moveTo(x - 20, y + 8);
      ctx.quadraticCurveTo(x, y - 24, x + 20, y + 8);
      ctx.stroke();
      continue;
    }
    const e = new Path2D();
    e.ellipse(x, y, 27, 31, 0, 0, 7);
    ctx.fillStyle = '#fff';
    ctx.fill(e);
    ctx.save();
    ctx.clip(e);
    ctx.fillStyle = INK;
    ctx.beginPath();
    ctx.arc(x + p.lookX * 13 - s * 3, y + p.lookY * 12, 11.5, 0, 7);
    ctx.fill();
    const lid = Math.min(1, p.lids);
    if (lid > 0.02) {
      ctx.fillStyle = mix(l.skin, INK, 0.18);
      ctx.fillRect(x - 32, y - 34, 64, 66 * lid);
      ctx.fillStyle = INK;
      ctx.fillRect(x - 32, y - 34 + 66 * lid - 4, 64, 7);
    }
    ctx.restore();
    ctx.strokeStyle = INK;
    ctx.lineWidth = 7;
    ctx.stroke(e);
  }
  // Brows sell the mood.
  ctx.strokeStyle = l.brow;
  ctx.lineWidth = 14;
  ctx.lineCap = 'round';
  const lift = p.brow * 12 + p.laugh * 10;
  for (const s of [-1, 1]) {
    ctx.beginPath();
    ctx.moveTo(s * 13, y - 40 - lift + (p.brow < 0 ? -p.brow * 12 : 0));
    ctx.quadraticCurveTo(s * 34, y - 52 - lift, s * 56, y - 38 - lift * 0.6);
    ctx.stroke();
  }
}

function nose(ctx: Ctx, l: Look): void {
  const shapes = [
    P('M-9 -112 C-16 -92 16 -92 9 -112'),
    P('M-6 -128 C-32 -84 32 -82 14 -106'),
    P('M-8 -134 C-14 -112 -36 -92 -12 -88 C6 -84 22 -90 16 -100'),
  ];
  const s = shapes[l.nose];
  ctx.fillStyle = mix(l.skin, '#e4311f', 0.16);
  ctx.fill(s);
  ctx.strokeStyle = INK;
  ctx.lineWidth = 7;
  ctx.lineCap = 'round';
  ctx.stroke(s);
}

function mouth(ctx: Ctx, p: Pose): void {
  const open = Math.max(p.mouth, p.laugh * 0.95);
  const smile = Math.max(p.smile, p.laugh);
  const y = -68;
  if (open < 0.08) {
    ctx.strokeStyle = INK;
    ctx.lineWidth = 9;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(-28, y - smile * 6);
    ctx.quadraticCurveTo(0, y + smile * 20, 28, y - smile * 6);
    ctx.stroke();
    return;
  }
  const w = 24 + open * 12 + smile * 10;
  const h = 10 + open * 48;
  const m = new Path2D();
  m.moveTo(-w, y - 6 - smile * 5);
  m.quadraticCurveTo(0, y - 2 + smile * 5, w, y - 6 - smile * 5);
  m.bezierCurveTo(w, y + h * 0.9, w * 0.5, y + h, 0, y + h);
  m.bezierCurveTo(-w * 0.5, y + h, -w, y + h * 0.9, -w, y - 6 - smile * 5);
  m.closePath();
  ctx.fillStyle = '#6b1022';
  ctx.fill(m);
  ctx.save();
  ctx.clip(m);
  ctx.fillStyle = '#f0566a';
  ctx.beginPath();
  ctx.ellipse(0, y + h, w * 0.7, h * 0.42, 0, 0, 7);
  ctx.fill();
  ctx.fillStyle = '#fff';
  ctx.beginPath();
  ctx.rect(-w, y - 14, w * 2, 10 + h * 0.26);
  ctx.fill();
  ctx.restore();
  ctx.strokeStyle = INK;
  ctx.lineWidth = 8;
  ctx.lineJoin = 'round';
  ctx.stroke(m);
}

export function drawHead(ctx: Ctx, l: Look, p: Pose): void {
  const face = FACES[l.face];
  if (l.extra !== 'cap' && l.extra !== 'beanie') hairBack(ctx, l);
  else if (l.hair === 'long' || l.hair === 'mullet' || l.hair === 'bob') hairBack(ctx, l);
  for (const s of [-1, 1]) {
    const e = new Path2D();
    e.ellipse(s * EAR_X[l.face], -116, 19, 27, 0, 0, 7);
    inked(ctx, e, l.skin, { shade: 0 });
  }
  // The jaw drops with a big mouth.
  const drop = Math.max(p.mouth, p.laugh) * 0.07;
  ctx.save();
  ctx.scale(1 - drop * 0.3, 1);
  inked(ctx, face, l.skin);
  if (l.beard === 'full') inked(ctx, BEARD_FULL, l.hairColor === '#1d1720' && l.hair === 'bald' ? '#2b2230' : l.hairColor);
  else if (l.beard === 'stubble') {
    ctx.save();
    ctx.clip(face);
    ctx.globalAlpha = 0.22;
    ctx.fillStyle = INK;
    ctx.fill(BEARD_FULL);
    ctx.restore();
  }
  ctx.restore();
  if (l.beard === 'full') {
    ctx.fillStyle = l.skin;
    ctx.beginPath();
    ctx.ellipse(0, -60, 37, 17, 0, 0, 7);
    ctx.fill();
  }
  ctx.globalAlpha *= 1;
  mouth(ctx, p);
  if (l.beard === 'stache') inked(ctx, P('M0 -88 C-18 -98 -46 -84 -52 -66 C-34 -72 -16 -70 0 -78 C16 -70 34 -72 52 -66 C46 -84 18 -98 0 -88Z'), l.hairColor, { shade: 0, line: 6 });
  eyes(ctx, l, p);
  nose(ctx, l);
  if (l.glasses !== 'none') {
    const dark = l.glasses === 'shades';
    for (const s of [-1, 1]) {
      const g = new Path2D();
      if (dark) g.roundRect(s * 34 - 34, -164, 68, 48, 14);
      else g.ellipse(s * 34, -138, 35, 36, 0, 0, 7);
      ctx.fillStyle = dark ? '#1b1626' : 'rgba(190,225,255,.22)';
      ctx.fill(g);
      ctx.strokeStyle = INK;
      ctx.lineWidth = 9;
      ctx.stroke(g);
      if (dark) {
        ctx.strokeStyle = 'rgba(255,255,255,.7)';
        ctx.lineWidth = 6;
        ctx.stroke(P(`M${s * 34 - 18} -132 L${s * 34 - 2} -152`));
      }
    }
  }
  if (l.extra === 'cap' || l.extra === 'beanie') {
    extras(ctx, l);
  } else {
    hairFront(ctx, l);
    extras(ctx, l);
  }
}

function limb(ctx: Ctx, ax: number, ay: number, bx: number, by: number, bend: number, width: number, color: string): void {
  // Two-bone reach: the elbow goes wherever the hand needs it to.
  const len = 118;
  let dx = bx - ax;
  let dy = by - ay;
  const d = Math.min(Math.hypot(dx, dy) || 1, len * 2 - 4);
  const a = Math.atan2(dy, dx);
  dx = Math.cos(a) * d;
  dy = Math.sin(a) * d;
  const h = Math.sqrt(Math.max(0, len * len - (d * d) / 4));
  const ex = ax + dx / 2 + Math.cos(a + Math.PI / 2) * h * bend;
  const ey = ay + dy / 2 + Math.sin(a + Math.PI / 2) * h * bend;
  const path = new Path2D();
  path.moveTo(ax, ay);
  path.quadraticCurveTo(ex + (ex - (ax + dx / 2)) * 0.35, ey + (ey - (ay + dy / 2)) * 0.35, ax + dx, ay + dy);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.strokeStyle = INK;
  ctx.lineWidth = width + LINE * 2;
  ctx.stroke(path);
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke(path);
}

function hand(ctx: Ctx, x: number, y: number, skin: string, side: number): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.scale(side, 1);
  const h = P('M-22 8 C-28 -20 -12 -30 0 -30 C10 -34 22 -28 24 -16 C32 -12 30 6 24 12 C16 28 -14 28 -22 8Z');
  inked(ctx, h, skin, { shade: 0, line: 8 });
  ctx.lineWidth = 5;
  ctx.strokeStyle = INK;
  ctx.stroke(P('M6 -8 L22 -10 M6 4 L22 4'));
  ctx.restore();
}

export function drawMic(ctx: Ctx, x: number, y: number, angle: number): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  const stick = new Path2D();
  stick.roundRect(-10, 0, 20, 78, 8);
  inked(ctx, stick, '#3a3648', { shade: 0, line: 7 });
  const ball = new Path2D();
  ball.arc(0, -8, 23, 0, 7);
  inked(ctx, ball, '#c9c6d2', { shade: 0.3, line: 7, dx: -10, dy: -6 });
  ctx.restore();
}

function torso(ctx: Ctx, l: Look, long: boolean): void {
  const b = long ? 236 : 330;
  const body = P(`M-46 -8 C-96 0 -128 18 -134 64 C-134 140 -112 190 -106 ${b} L106 ${b} C112 190 134 140 134 64 C128 18 96 0 46 -8 C30 14 -30 14 -46 -8Z`);
  inked(ctx, body, l.top, { shade: 0.26, dx: -40, dy: 0 });
  ctx.save();
  ctx.clip(body);
  ctx.lineCap = 'round';
  if (l.topStyle === 'flannel') {
    ctx.globalAlpha = 0.34;
    ctx.fillStyle = INK;
    for (let x = -150; x < 150; x += 52) ctx.fillRect(x, -20, 20, 360);
    for (let y = 6; y < 340; y += 52) ctx.fillRect(-150, y, 300, 20);
    ctx.globalAlpha = 1;
    ctx.fillStyle = PAPER;
    ctx.fill(P('M-30 -20 L30 -20 L18 340 L-18 340Z'));
    ctx.strokeStyle = INK;
    ctx.lineWidth = 7;
    ctx.stroke(P('M-30 -12 L-18 340 M30 -12 L18 340'));
  } else if (l.topStyle === 'suit' || l.topStyle === 'jacket') {
    ctx.fillStyle = l.topStyle === 'suit' ? '#ffffff' : mix(l.top, '#ffffff', 0.72);
    ctx.fill(P('M-44 -16 L44 -16 L0 190Z'));
    if (l.topStyle === 'suit') {
      ctx.fillStyle = '#e4311f';
      ctx.fill(P('M-10 14 L10 14 L16 120 L0 146 L-16 120Z'));
    }
    ctx.strokeStyle = INK;
    ctx.lineWidth = 8;
    ctx.stroke(P(`M-46 -10 L-66 60 L-40 66 L0 196 M46 -10 L66 60 L40 66 L0 196 L0 340`));
  } else if (l.topStyle === 'hoodie') {
    ctx.strokeStyle = INK;
    ctx.lineWidth = 8;
    ctx.fillStyle = mix(l.top, INK, 0.28);
    const hood = P('M-70 -14 C-60 48 60 48 70 -14 C40 14 -40 14 -70 -14Z');
    ctx.fill(hood);
    ctx.stroke(hood);
    ctx.lineWidth = 6;
    ctx.strokeStyle = PAPER;
    ctx.stroke(P('M-22 30 L-24 92 M22 30 L24 86'));
  } else {
    ctx.strokeStyle = INK;
    ctx.lineWidth = 8;
    ctx.stroke(P('M-50 -8 C-30 30 30 30 50 -8'));
  }
  ctx.restore();
}

function legs(ctx: Ctx): void {
  for (const s of [-1, 1]) {
    inked(ctx, P(`M${s * 104} 220 L${s * 96} 470 L${s * 30} 470 L${s * 4} 260 L${s * 4} 220Z`), '#2b3a66', { shade: 0.3 });
    inked(ctx, P(`M${s * 26} 462 L${s * 98} 462 C${s * 132} 474 ${s * 146} 492 ${s * 142} 506 L${s * 26} 506Z`), PAPER, { shade: 0.15 });
  }
}

export function drawPerson(ctx: Ctx, l: Look, p: Pose, t = 0): void {
  ctx.save();
  const heave = p.laugh > 0.05 ? Math.sin(t * 21) * 9 * p.laugh : 0;
  ctx.translate(0, p.bob + heave);
  if (p.legs) legs(ctx);
  const shoulderY = 52;
  const arm = (side: -1 | 1, target: [number, number] | null) => {
    const to: [number, number] = target ?? [side * 150, 232];
    limb(ctx, side * 112, shoulderY, to[0], to[1], side === 1 ? -0.8 : 0.8, 50, mix(l.top, INK, side === 1 ? 0.14 : 0));
    return to;
  };
  // Hanging arms sit behind the body, raised ones in front.
  const lh = p.left ? null : arm(-1, null);
  const rh = p.right ? null : arm(1, null);
  if (lh) hand(ctx, lh[0], lh[1], l.skin, -1);
  if (rh) hand(ctx, rh[0], rh[1], l.skin, 1);
  const neck = P('M-32 -44 L-36 10 C-20 24 20 24 36 10 L32 -44Z');
  torso(ctx, l, p.legs);
  inked(ctx, neck, mix(l.skin, INK, 0.16), { shade: 0 });
  ctx.save();
  ctx.translate(0, -18 + p.laugh * 4);
  ctx.rotate(p.tilt - p.laugh * 0.13 * (Math.sign(p.tilt) || 1));
  drawHead(ctx, l, p);
  ctx.restore();
  for (const [side, target, name] of [[-1, p.left, 'left'], [1, p.right, 'right']] as const) {
    if (!target) continue;
    const at = arm(side, target);
    if (p.mic === name) drawMic(ctx, at[0] - side * 8, at[1] - 46, side * 0.32);
    hand(ctx, at[0], at[1], l.skin, side);
  }
  ctx.restore();
}
