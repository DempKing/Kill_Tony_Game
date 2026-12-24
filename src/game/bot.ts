import { Rng } from '../core/rng';
import { Minute, type MinuteOptions, type MinuteResult } from './minute';

/** Plays a set the way a person of a given skill would. Used by tests and for tuning. */
export function playMinute(opt: MinuteOptions, skill: number, seed: number): MinuteResult {
  const m = new Minute(opt);
  const rng = new Rng(seed);
  let aim = 0.9;
  let pocketAim = 0.45;
  let react = 0;
  const dt = 1 / 30;
  for (let t = 0; t < 200 && m.phase !== 'done'; t += dt) {
    for (const e of m.step(dt)) {
      if (e.type === 'pause') {
        // Human error is in seconds, so short fuses are harder.
        const err = (1 - skill) * 0.55 + 0.05;
        const mid = (m.perfectFrom + 1) / 2 - (1 - skill) * 0.12;
        aim = mid + (rng.range(-1, 1) * err) / e.fuse;
      }
      if (e.type === 'laugh' || e.type === 'tagLaugh' || e.type === 'riffLaugh') {
        pocketAim = 0.45 + rng.range(-1, 1) * (1 - skill) * 0.5;
        react = rng.range(0, (1 - skill) * 1.2);
      }
    }
    if (m.phase === 'pause' && m.pauseProgress >= aim) m.hit();
    else if (m.phase === 'idle') {
      const f = m.peak > 0 ? m.level / m.peak : 0;
      const ready = m.falling || m.level === 0 ? f <= pocketAim : pocketAim > 0.95;
      if (!ready) continue;
      if (m.level > 0.02 || (react -= dt) <= 0) {
        if (m.riff && rng.chance(skill)) m.takeRiff();
        else if (m.canTag) m.hit();
        else if (m.time > opt.seconds - 2) m.leave();
        else if (m.hand.length > 0) {
          let best = rng.int(m.hand.length);
          if (rng.chance(skill)) {
            m.hand.forEach((j, i) => {
              if (m.jokePower(j) > m.jokePower(m.hand[best])) best = i;
            });
          }
          m.tell(best);
        }
      }
    }
  }
  return m.result();
}
