import { describe, expect, it } from 'vitest';
import { PLAYER_DEFAULT } from '../src/art/look';
import { Rng } from '../src/core/rng';
import * as C from '../src/game/career';
import { Interview } from '../src/game/interview';
import { playMinute } from '../src/game/bot';
import type { ReplyKind, Tell } from '../src/game/types';

const BEST: Record<Tell, ReplyKind> = { fishing: 'honest', teasing: 'joke', swinging: 'roast' };

/** Plays ten weeks the way a person of this skill might. */
function season(seed: number, skill: number, type: string): C.Career {
  const r = new Rng(seed + 9);
  const c = C.newCareer('Test', PLAYER_DEFAULT, type, seed);
  for (let guard = 0; c.phase !== 'over'; guard++) {
    if (guard > 200) throw new Error('the season never ended');
    if (c.phase === 'days') {
      expect(c.options).toHaveLength(3);
      expect(c.options.some((o) => o.kind === 'write' || o.kind === 'mic')).toBe(true);
      const o = r.chance(skill) ? c.options.find((x) => x.kind === 'write' || x.kind === 'mic')! : r.pick(c.options);
      if (o.kind === 'write') C.addJoke(c, C.offerJokes(c, 3)[0]);
      else if (o.kind === 'mic') C.finishMic(c, playMinute(C.minuteFor(c, 'mic', C.bestSet(c, C.MIC_SIZE), null, false), skill, r.int(1e9)));
      else if (o.kind === 'job') C.applyOutcome(c, { text: '', cash: 70 });
      else if (o.kind === 'punchup') C.applyOutcome(c, { text: '', sharpen: 1 });
      else if (o.kind === 'rest') C.applyOutcome(c, { text: '', nerve: 1 });
      else if (o.kind === 'story') {
        const s = C.storyOf(o);
        c.usedStories.push(s.id);
        const a = C.applyOutcome(c, r.pick(s.choices)[1]);
        if (a.offers[0]) C.addJoke(c, a.offers[0]);
      } else if (o.kind === 'pawn') {
        const g = C.pawnStock(c).find((x) => x.cost <= c.cash);
        if (g) C.buyGear(c, g.id);
      }
      C.endDay(c);
      expect(c.cash).toBeGreaterThanOrEqual(0);
      continue;
    }
    const p = C.planMonday(c);
    const set = C.bestSet(c);
    expect(new Set(set).size).toBe(C.SET_SIZE);
    if (!p.pulled) C.finishMissedMonday(c, playMinute(C.minuteFor(c, 'mic', set.slice(0, C.MIC_SIZE), null, false), skill, r.int(1e9)));
    else {
      const m = playMinute(C.minuteFor(c, p.arena ? 'arena' : 'kt', set, p.before[1], false), skill, r.int(1e9));
      const iv = new Interview(m.score, m.nerve, C.guestOf(c), c.facts, r.int(1e9), c.favor);
      for (;;) {
        let i = r.chance(0.35 + skill * 0.5) ? iv.question.replies.findIndex((x) => x.kind === BEST[iv.question.tell]) : r.int(3);
        if (!iv.canUse(iv.question.replies[i].kind)) i = 0;
        iv.answer(i);
        if (iv.over) break;
        iv.next();
      }
      const rw = C.finishKillTony(c, p, m, iv.score, iv.learned.map((t) => ({ fact: t.fact, joke: t.joke })));
      rw.offers.slice(0, rw.picks).forEach((o) => C.addJoke(c, o));
    }
    C.startWeek(c);
  }
  return c;
}

const seasons = (skill: number, n = 60) => Array.from({ length: n }, (_, s) => season(s * 77 + 1, skill, C.ARCHETYPES[s % 4].id));

describe('a season', () => {
  it('finishes, never misses two Mondays in a row, and never duplicates a joke', () => {
    for (const c of seasons(0.4)) {
      expect(c.log).toHaveLength(C.MONDAYS);
      c.log.forEach((l, i) => expect(l.place === 'mic' && c.log[i + 1]?.place === 'mic').toBe(false));
      expect(c.log[0].place).toBe('kt');
      expect(new Set(c.jokes.map((j) => j.id)).size).toBe(c.jokes.length);
    }
  });
  it('is winnable with skill and not without it', () => {
    const wins = (skill: number) => seasons(skill).filter((c) => c.rank === 4).length / 60;
    expect(wins(0.1)).toBeLessThan(0.1);
    expect(wins(0.9)).toBeGreaterThan(0.5);
  });
  it('replays the same way from the same save', () => {
    const a = season(42, 0.5, 'weirdo');
    expect(season(42, 0.5, 'weirdo')).toEqual(a);
    const c = C.newCareer('Save', PLAYER_DEFAULT, 'local', 3);
    const copy = JSON.parse(JSON.stringify(c)) as C.Career;
    expect(C.planMonday(copy)).toEqual(C.planMonday(c));
  });
});
