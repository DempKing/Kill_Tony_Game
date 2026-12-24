export const INK = '#17131f';
export const PAPER = '#fbf7ee';
export const YELLOW = '#ffc91f';
export const RED = '#e4311f';

function parse(hex: string): [number, number, number] {
  const n = parseInt(hex.slice(1), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}

export function mix(a: string, b: string, t: number): string {
  const p = parse(a);
  const q = parse(b);
  const k = Math.max(0, Math.min(1, t));
  return '#' + p.map((v, i) => Math.round(v + (q[i] - v) * k).toString(16).padStart(2, '0')).join('');
}

/** Cold rooms print in blue, warm ones in red, hot ones in orange. */
export function heatInks(heat: number): { curtain: string; fold: string; floor: string; glow: string; accent: string } {
  const stops = [
    { curtain: '#3557c9', fold: '#223a96', floor: '#1b2a63', glow: '#a9c6ff', accent: '#8fb4ff' },
    { curtain: '#d42c1e', fold: '#9c1a18', floor: '#5c1420', glow: '#ffd9a0', accent: '#ffc91f' },
    { curtain: '#ff6a1a', fold: '#e23c12', floor: '#8a1d14', glow: '#fff0b0', accent: '#fff3c4' },
  ];
  const x = heat <= 45 ? Math.max(0, (heat - 12) / 33) : 1 + Math.min(1, (heat - 45) / 45);
  const i = Math.min(1, Math.floor(x));
  const t = x - i;
  const a = stops[i];
  const b = stops[i + 1];
  return {
    curtain: mix(a.curtain, b.curtain, t), fold: mix(a.fold, b.fold, t), floor: mix(a.floor, b.floor, t),
    glow: mix(a.glow, b.glow, t), accent: mix(a.accent, b.accent, t),
  };
}
