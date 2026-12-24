import type { Career } from '../game/career';

export interface Settings {
  music: number;
  sound: number;
  relaxed: boolean;
  still: boolean;
  /** Coaching tips already shown. */
  seen: string[];
  bestMinute: number;
}

const DEFAULTS: Settings = { music: 0.5, sound: 0.9, relaxed: false, still: false, seen: [], bestMinute: 0 };
const CAREER = 'ktg2.career';
const SETTINGS = 'ktg2.settings';

function read<T>(key: string): T | null {
  try {
    const raw = localStorage.getItem(key);
    return raw ? (JSON.parse(raw) as T) : null;
  } catch {
    return null;
  }
}

function write(key: string, value: unknown): void {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Private browsing or a full disk. The game still plays, it just won't remember.
  }
}

export const settings: Settings = {
  ...DEFAULTS,
  still: typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches,
  ...(read<Partial<Settings>>(SETTINGS) ?? {}),
};

export function saveSettings(): void {
  write(SETTINGS, settings);
}

export function loadCareer(): Career | null {
  const c = read<Career>(CAREER);
  return c && c.v === 1 && Array.isArray(c.jokes) ? c : null;
}

export function saveCareer(c: Career): void {
  write(CAREER, c);
}
