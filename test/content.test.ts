import { describe, expect, it } from 'vitest';
import { STORIES } from '../src/content/events';
import { CLOSERS, GENERAL, OPENERS, THREADS } from '../src/content/interview';
import { JOKES, JOKE } from '../src/content/jokes';
import { ARCHETYPES, SET_SIZE } from '../src/game/career';
import { Interview } from '../src/game/interview';
import { GUESTS } from '../src/content/people';

describe('content', () => {
  it('has unique, complete jokes', () => {
    expect(JOKE.size).toBe(JOKES.length);
    for (const j of JOKES) {
      expect(j.tags.length, j.id).toBeGreaterThan(0);
      expect(j.setup.split(' ').length, j.id).toBeLessThanOrEqual(24);
      expect(j.punch.split(' ').length, j.id).toBeLessThanOrEqual(20);
      expect(j.punch.includes('{cb}'), j.id).toBe(Boolean(j.callback));
      expect(j.cb.length, j.id).toBeGreaterThan(2);
    }
  });
  it('starts every comic with a full set of real jokes', () => {
    for (const a of ARCHETYPES) {
      expect(new Set(a.jokes).size).toBeGreaterThanOrEqual(SET_SIZE);
      a.jokes.forEach((id) => expect(JOKE.has(id), id).toBe(true));
    }
  });
  it('gives every question one honest, one joke and one roast reply', () => {
    const all = [...Object.values(OPENERS).flat(), ...GENERAL, ...CLOSERS, ...THREADS.flatMap((t) => [t.root, t.follow, t.again])];
    for (const q of all) expect(q.replies.map((r) => r.kind), q.ask).toEqual(['honest', 'joke', 'roast']);
    THREADS.forEach((t) => expect(JOKE.get(t.joke)?.from, t.id).toBe('fact'));
  });
  it('gives every story two choices with text', () => {
    for (const s of STORIES) expect(s.choices.filter(([a, o]) => a && o.text)).toHaveLength(2);
  });
});

describe('the interview', () => {
  it('always leaves an answer you can afford, and runs four questions', () => {
    for (let s = 0; s < 80; s++) {
      const iv = new Interview(s, 0, GUESTS[s % GUESTS.length], THREADS.slice(0, s % 9).map((t) => t.fact), s);
      let n = 1;
      for (;;) {
        const usable = iv.question.replies.map((r, i) => (iv.canUse(r.kind) ? i : -1)).filter((i) => i >= 0);
        expect(usable.length).toBeGreaterThan(0);
        iv.answer(usable[usable.length - 1]);
        if (iv.over) break;
        iv.next();
        n++;
      }
      expect(n).toBe(4);
      expect(iv.score).toBeGreaterThanOrEqual(0);
      expect(iv.score).toBeLessThanOrEqual(100);
    }
  });
  it('follows up when you tell the truth', () => {
    const iv = new Interview(50, 3, GUESTS[0], [], 1);
    iv.answer(0);
    iv.next();
    const a = iv.answer(0);
    expect(a.learned).not.toBeNull();
    expect(iv.next()).toBe(a.learned!.follow);
  });
});
