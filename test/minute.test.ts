import { describe, expect, it } from 'vitest';
import { playMinute } from '../src/game/bot';
import { Minute, pausePower, toScore, type MinuteEvent, type MinuteOptions } from '../src/game/minute';

const own = (id: string, heard = 0) => ({ id, level: 1 as const, heard });
const opt = (o: Partial<MinuteOptions> = {}): MinuteOptions => ({
  set: ['brunch', 'mom', 'arrival', 'bank', 'scooters', 'cb_will'].map((id) => own(id)), seconds: 60, heat: 40, loves: null, hates: null, seed: 5, par: 40, ...o,
});
function until(m: Minute, done: () => boolean, max = 30): MinuteEvent[] {
  const out: MinuteEvent[] = [];
  for (let t = 0; t < max && !done(); t += 1 / 60) out.push(...m.step(1 / 60));
  return out;
}
/** Tells the first joke and ends the pause at x of its fuse. */
function tellAt(m: Minute, x: number): MinuteEvent[] {
  m.tell(0);
  const out = until(m, () => m.phase === 'pause');
  out.push(...until(m, () => m.pauseProgress >= x || m.phase !== 'pause'));
  m.hit();
  return [...out, ...until(m, () => m.phase === 'idle')];
}
const peakAt = (x: number) => {
  const e = tellAt(new Minute(opt()), x).find((v) => v.type === 'laugh');
  return e && e.type === 'laugh' ? e : null;
};

describe('the pause', () => {
  it('pays more the longer you hold it, until it breaks', () => {
    expect(peakAt(0.1)!.grade).toBe('rushed');
    expect(peakAt(0.6)!.peak).toBeGreaterThan(peakAt(0.1)!.peak);
    expect(peakAt(0.92)!.grade).toBe('perfect');
    expect(peakAt(0.92)!.peak).toBeGreaterThan(peakAt(0.6)!.peak);
    expect(peakAt(1.2)!.grade).toBe('broke');
    expect(peakAt(1.2)!.peak).toBeLessThan(peakAt(0.1)!.peak);
  });
  it('delivers by itself if nobody taps, and costs nerve', () => {
    const m = new Minute(opt());
    m.tell(0);
    until(m, () => m.phase === 'pause');
    until(m, () => m.phase === 'idle');
    expect(m.bits[0].grade).toBe('broke');
    expect(m.nerve).toBe(2);
  });
  it('never jumps down before the breaking point', () => {
    let last = 0;
    for (let x = 0; x < 0.84; x += 0.02) {
      const v = pausePower(x, x < 0.35 ? 'rushed' : 'good', 0.84);
      expect(v).toBeGreaterThanOrEqual(last);
      last = v;
    }
  });
});

describe('the laugh', () => {
  it('rewards a tag in the pocket and punishes an early one', () => {
    const run = (wait: (m: Minute) => boolean) => {
      const m = new Minute(opt());
      tellAt(m, 0.92);
      const first = m.peak;
      until(m, () => wait(m));
      expect(m.hit()).toBe(true);
      until(m, () => m.phase === 'idle');
      return m.peak / first;
    };
    expect(run((m) => m.inPocket)).toBeGreaterThan(1);
    expect(run((m) => m.level > 0.1)).toBeLessThan(0.7);
  });
  it('names the best joke of the night in a callback', () => {
    const m = new Minute(opt({ set: [own('brunch'), own('cb_will')] }));
    tellAt(m, 0.92);
    until(m, () => m.level < 0.1);
    const punch = tellAt(m, 0.9).find((e) => e.type === 'punch');
    expect(punch && punch.type === 'punch' && punch.text).toContain('the empty plate');
  });
  it('respects what the crowd likes and what it has heard', () => {
    const base = new Minute(opt()).jokePower(own('brunch'));
    expect(new Minute(opt({ loves: 'work' })).jokePower(own('brunch'))).toBeGreaterThan(base);
    expect(new Minute(opt({ hates: 'work' })).jokePower(own('brunch'))).toBeLessThan(base);
    expect(new Minute(opt({ remembers: true })).jokePower(own('brunch', 2))).toBeLessThan(base);
    expect(new Minute(opt()).jokePower(own('brunch', 2))).toBe(base);
  });
});

describe('the clock', () => {
  it('lets a joke that lands after the kitten get its laugh', () => {
    const m = new Minute(opt());
    until(m, () => m.time > 58, 70);
    tellAt(m, 0.9);
    expect(m.time).toBeGreaterThan(60);
    until(m, () => m.phase === 'done');
    expect(m.bits[0].area).toBeGreaterThan(0.3);
  });
  it('plays the kitten at time and lets the bear cut off a comic who keeps going', () => {
    const m = new Minute(opt());
    const seen: string[] = [];
    until(m, () => m.time > 59.5 || m.phase === 'done', 70);
    // Keep the room alive: with nothing told yet, the set is still open at the kitten.
    expect(m.phase).toBe('idle');
    m.tell(0);
    for (let t = 0; t < 20 && m.phase !== 'done'; t += 1 / 60) {
      for (const e of m.step(1 / 60)) seen.push(e.type);
      if (m.phase === 'pause') m.hit();
      if (m.phase === 'idle' && m.hand.length) m.tell(0);
    }
    expect(seen).toContain('kitten');
    expect(seen).toContain('bear');
    expect(m.result().bear).toBe(true);
  });
  it('always ends', () => {
    for (let s = 0; s < 40; s++) expect(playMinute(opt({ seed: s }), s / 40, s).length).toBeLessThan(75);
  });
});

describe('scoring', () => {
  it('goes up with skill', () => {
    const avg = (skill: number) => Array.from({ length: 40 }, (_, s) => playMinute(opt({ seed: s }), skill, s).score).reduce((a, b) => a + b) / 40;
    const [bad, ok, good] = [avg(0.05), avg(0.45), avg(0.85)];
    expect(ok).toBeGreaterThan(bad + 5);
    expect(good).toBeGreaterThan(ok + 5);
  });
  it('stays between 0 and 100', () => {
    expect(toScore(0, 40)).toBe(0);
    expect(toScore(9999, 40)).toBeLessThanOrEqual(100);
  });
});
