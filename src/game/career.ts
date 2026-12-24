import { BUCKET, GUESTS, type BucketComic } from '../content/people';
import { DAY_JOBS, STORIES, type Outcome, type StoryEvent } from '../content/events';
import { GEAR, GEARS } from '../content/gear';
import { JOKES, joke } from '../content/jokes';
import { Rng } from '../core/rng';
import type { Look } from '../art/look';
import type { MinuteMods, MinuteOptions, MinuteResult } from './minute';
import { TOPICS, type GearDef, type GuestDef, type JokeDef, type OwnedJoke, type Topic } from './types';

export const MONDAYS = 10;
export const DAYS = 3;
export const SET_SIZE = 6;
export const MIC_SIZE = 4;

export const RANKS = ['Name in the bucket', 'Joke book holder', 'Golden ticket winner', 'Kill Tony regular', 'Arena headliner'];

export interface Archetype {
  id: string;
  name: string;
  text: string;
  perk: string;
  jokes: string[];
}

export const ARCHETYPES: Archetype[] = [
  { id: 'jobber', name: 'The Day Jobber', text: 'Forty jobs, no career.', perk: 'Starts with $80 more', jokes: ['brunch', 'arrival', 'bank', 'mom', 'scooters', 'cb_will', 'one_star'] },
  { id: 'sharer', name: 'The Oversharer', text: 'You tell cashiers things.', perk: 'Interviews start warmer', jokes: ['mom', 'dad_standing', 'profile', 'cat_landlord', 'bank', 'cb_date', 'stepdad'] },
  { id: 'weirdo', name: 'The Weirdo', text: 'The room is never sure.', perk: 'Easier perfect pauses', jokes: ['cat_landlord', 'gym', 'scooters', 'profile', 'arrival', 'cb_therapist', 'raccoon'] },
  { id: 'local', name: 'The Local', text: 'You remember when it was cheap.', perk: 'Starts with a piece of gear', jokes: ['scooters', 'arrival', 'gym', 'brunch', 'dad_standing', 'cb_tattoo', 'bats'] },
];

export type DayKind = 'write' | 'mic' | 'job' | 'punchup' | 'bar' | 'rest' | 'story' | 'pawn';
export interface DayOption {
  kind: DayKind;
  /** Index into DAY_JOBS, or a story id. */
  ref?: string | number;
}

export interface NightLog {
  week: number;
  place: 'kt' | 'mic' | 'arena';
  set: number;
  interview: number | null;
  total: number;
}

export interface Career {
  v: 1;
  seed: number;
  name: string;
  look: Look;
  type: string;
  week: number;
  day: number;
  /** days: choosing how to spend the week. monday: show day. over: the season is done. */
  phase: 'days' | 'monday' | 'over';
  options: DayOption[];
  cash: number;
  jokes: OwnedJoke[];
  set: string[];
  gear: string[];
  nerve: number;
  buzz: number;
  favor: number;
  facts: string[];
  rank: number;
  bigBooks: number;
  strikes: number;
  missed: boolean;
  crowd: { loves: Topic; hates: Topic };
  guest: string;
  usedStories: string[];
  log: NightLog[];
  headlined: boolean;
  /** A joke book that's been won but not opened yet. */
  book: { offers: string[]; picks: number } | null;
}

export interface MondayPlan {
  pulled: boolean;
  arena: boolean;
  regular: boolean;
  before: BucketComic[];
  slips: number;
}

export interface Rewards {
  total: number;
  lines: { icon: string; title: string; text: string }[];
  /** How many jokes the joke book lets you keep. */
  picks: number;
  offers: string[];
  rankUp: boolean;
}

/** Runs a change on the career with its own random stream, and stores the stream back. */
function roll<T>(c: Career, fn: (r: Rng) => T): T {
  const r = new Rng(c.seed);
  const out = fn(r);
  c.seed = r.state;
  return out;
}

export function newCareer(name: string, look: Look, typeId: string, seed: number): Career {
  const type = ARCHETYPES.find((a) => a.id === typeId) ?? ARCHETYPES[0];
  const c: Career = {
    v: 1, seed, name: name.trim() || 'No Name', look, type: type.id,
    week: 1, day: 0, phase: 'monday', options: [], cash: type.id === 'jobber' ? 120 : 40,
    jokes: type.jokes.map((id) => ({ id, level: 1, heard: 0 })),
    set: type.jokes.slice(0, SET_SIZE), gear: [], nerve: 0, buzz: 0, favor: 0, facts: [],
    rank: 0, bigBooks: 0, strikes: 0, missed: false,
    crowd: { loves: joke(type.jokes[type.jokes.length - 1]).topic, hates: 'dating' }, guest: 'dooley',
    usedStories: [], log: [], headlined: false, book: null,
  };
  if (c.crowd.hates === c.crowd.loves) c.crowd.hates = 'work';
  if (type.id === 'local') roll(c, (r) => c.gear.push(r.pick(GEAR.filter((g) => g.cost <= 70)).id));
  return c;
}

export function guestOf(c: Career): GuestDef {
  return GUESTS.find((g) => g.id === c.guest) ?? GUESTS[0];
}

// --- Between Mondays ---------------------------------------------------------

function dealDay(c: Career): void {
  roll(c, (r) => {
    const pool: DayOption[] = [
      { kind: 'job', ref: r.int(DAY_JOBS.length) },
      { kind: 'punchup' },
      { kind: 'bar' },
      { kind: 'rest' },
    ];
    const story = STORIES.filter((s) => !c.usedStories.includes(s.id));
    if (story.length) pool.push({ kind: 'story', ref: r.pick(story).id });
    if (story.length) pool.push({ kind: 'story', ref: r.pick(story).id });
    if (c.cash >= 40 && c.gear.length < GEAR.length) pool.push({ kind: 'pawn' }, { kind: 'pawn' });
    // There's always a way to get better material.
    const first: DayOption = { kind: c.day % 2 === 0 ? 'write' : 'mic' };
    const rest: DayOption[] = [];
    for (const o of r.shuffle(pool)) {
      if (rest.length < 2 && !rest.some((x) => x.kind === o.kind)) rest.push(o);
    }
    c.options = r.shuffle([first, ...rest]);
  });
}

export function endDay(c: Career): void {
  c.day += 1;
  if (c.day >= DAYS) {
    c.phase = 'monday';
    c.options = [];
  } else dealDay(c);
}

export function startWeek(c: Career): void {
  if (c.week >= MONDAYS) {
    c.phase = 'over';
    c.options = [];
    return;
  }
  c.week += 1;
  c.day = 0;
  c.phase = 'days';
  for (const j of c.jokes) j.heard = Math.max(0, j.heard - 1);
  roll(c, (r) => {
    const [loves, hates] = r.sample(TOPICS, 2);
    c.crowd = { loves, hates };
    c.guest = r.pick(GUESTS.filter((g) => g.id !== c.guest)).id;
  });
  dealDay(c);
}

/** New jokes the player could write or be handed. Better ones show up later in the season. */
export function offerJokes(c: Career, n: number, good = false): string[] {
  return roll(c, (r) => {
    const have = new Set(c.jokes.map((j) => j.id));
    const pool = JOKES.filter((j) => j.from !== 'fact' && !have.has(j.id));
    const cap = good ? 10 : 6.5 + c.week * 0.35;
    const floor = good ? 6.5 : 0;
    const fits = pool.filter((j) => (j.power <= cap && j.power >= floor) || j.callback);
    const from = fits.length >= n ? fits : pool;
    return r.sample(from, n).map((j) => j.id);
  });
}

export function addJoke(c: Career, id: string): void {
  if (c.jokes.some((j) => j.id === id)) return;
  c.jokes.push({ id, level: 1, heard: 0 });
}

export function sharpen(c: Career, id: string): boolean {
  const j = c.jokes.find((x) => x.id === id);
  if (!j || j.level >= 3) return false;
  j.level = (j.level + 1) as OwnedJoke['level'];
  return true;
}

export function owned(c: Career, id: string): OwnedJoke | undefined {
  return c.jokes.find((j) => j.id === id);
}

export function storyOf(o: DayOption): StoryEvent {
  return STORIES.find((s) => s.id === o.ref) ?? STORIES[0];
}

export interface Applied {
  notes: string[];
  offers: string[];
  shop: string[];
}

/** Applies an event outcome and says what changed, in words. */
export function applyOutcome(c: Career, o: Outcome): Applied {
  const notes: string[] = [];
  let offers: string[] = [];
  if (o.cash) {
    c.cash = Math.max(0, c.cash + o.cash);
    notes.push(o.cash > 0 ? `+$${o.cash}` : `-$${-o.cash}`);
  }
  if (o.nerve) {
    c.nerve = Math.max(-1, Math.min(3, c.nerve + o.nerve));
    notes.push(`${o.nerve > 0 ? '+' : ''}${o.nerve} nerve on Monday`);
  }
  if (o.buzz) {
    c.buzz = Math.min(30, c.buzz + o.buzz);
    notes.push(`Monday's room starts warmer (+${o.buzz})`);
  }
  if (o.gear) {
    const g = roll(c, (r) => {
      const left = GEAR.filter((x) => !c.gear.includes(x.id));
      return left.length ? r.pick(left) : null;
    });
    if (g) {
      c.gear.push(g.id);
      notes.push(`Found: ${g.name}. ${g.text}`);
    } else {
      c.cash += 60;
      notes.push('+$60');
    }
  }
  for (let i = 0; i < (o.sharpen ?? 0); i++) {
    const id = roll(c, (r) => {
      const can = c.jokes.filter((j) => j.level < 3);
      return can.length ? r.pick(can).id : null;
    });
    if (id && sharpen(c, id)) notes.push(`"${joke(id).title}" got sharper`);
  }
  if (o.joke) offers = offerJokes(c, 2);
  return { notes, offers, shop: [] };
}

export function pawnStock(c: Career): GearDef[] {
  return roll(c, (r) => r.sample(GEAR.filter((g) => !c.gear.includes(g.id)), 3));
}

export function buyGear(c: Career, id: string): boolean {
  const g = GEARS.get(id);
  if (!g || c.gear.includes(id) || c.cash < g.cost) return false;
  c.cash -= g.cost;
  c.gear.push(id);
  return true;
}

// --- Show night -----------------------------------------------------------------

export function modsFor(c: Career): MinuteMods {
  const has = (id: string) => c.gear.includes(id);
  const topic: MinuteMods['topic'] = {};
  const boost = (ts: Topic[]) => ts.forEach((t) => (topic[t] = 1.15));
  if (has('wedding_ring')) boost(['dating', 'family']);
  if (has('hardhat')) boost(['work', 'money']);
  if (has('tinfoil')) boost(['weird', 'austin']);
  return {
    perfect: (has('watch') ? 1.4 : 1) * (c.type === 'weirdo' ? 1.25 : 1),
    fuse: has('gum') ? 0.25 : 0,
    tags: has('stool') ? 1.12 : 1,
    heat: has('hoodie') ? 10 : 0,
    nerve: (has('boots') ? 1 : 0) + c.nerve,
    topic,
    callback: has('notebook') ? 2 : 0,
    grace: has('bearspray') ? 4 : 0,
    opener: has('jacket') ? 1.25 : 1,
    talk: has('energy') ? 1.15 : 1,
    riff: has('cowbell') ? 1.5 : 1,
    cool: has('candle') ? 0.5 : 1,
  };
}

export function planMonday(c: Career): MondayPlan {
  return roll(c, (r) => {
    const regular = c.rank >= 3;
    const arena = regular && c.week >= MONDAYS;
    const sure = regular || c.rank === 2 || c.week === 1 || c.week >= MONDAYS || c.missed;
    const pulled = sure || r.chance(0.62);
    return { pulled, arena, regular, before: r.sample(BUCKET, pulled ? 2 : 3), slips: 90 + r.int(140) };
  });
}

export function parFor(c: Career, place: NightLog['place']): number {
  if (place === 'arena') return 66;
  const kt = 27 + (c.week - 1) * 4.2;
  return place === 'kt' ? kt : kt * 0.5;
}

export function minuteFor(c: Career, place: NightLog['place'], set: string[], before: BucketComic | null, relaxed: boolean): MinuteOptions {
  const warm = before ? [-6, 0, 8][before.result] : 0;
  return roll(c, (r) => ({
    set: set.map((id) => ({ ...owned(c, id)! })),
    seconds: place === 'mic' ? 35 : 60,
    heat: 34 + (place === 'mic' ? 0 : c.buzz + warm),
    loves: place === 'mic' ? null : c.crowd.loves,
    hates: place === 'mic' ? null : c.crowd.hates,
    mods: modsFor(c),
    relaxed,
    remembers: place !== 'mic',
    seed: r.int(2 ** 31),
    par: parFor(c, place),
  }));
}

/** An open mic: the two bits that hit hardest get sharper. */
export function finishMic(c: Career, res: MinuteResult): { cash: number; sharper: string[] } {
  const sharper: string[] = [];
  for (const b of [...res.bits].sort((a, z) => z.area - a.area)) {
    if (sharper.length < 2 && b.jokeId && b.grade !== 'broke' && sharpen(c, b.jokeId)) sharper.push(b.jokeId);
  }
  const cash = 5 + Math.round(res.score / 4);
  c.cash += cash;
  return { cash, sharper };
}

export function finishMissedMonday(c: Career, res: MinuteResult): { cash: number; sharper: string[] } {
  const out = finishMic(c, res);
  c.missed = true;
  c.nerve = 0;
  c.buzz = Math.min(30, c.buzz + 6);
  c.log.push({ week: c.week, place: 'mic', set: res.score, interview: null, total: res.score });
  return out;
}

export function finishKillTony(c: Career, plan: MondayPlan, res: MinuteResult, interview: number, newFacts: { fact: string; joke: string }[]): Rewards {
  const total = Math.round(res.score * 0.6 + interview * 0.4);
  const place = plan.arena ? 'arena' : 'kt';
  const lines: Rewards['lines'] = [];
  const rankBefore = c.rank;
  let picks = 0;

  c.missed = false;
  c.nerve = 0;
  c.buzz = 0;
  c.favor = 0;
  c.log.push({ week: c.week, place, set: res.score, interview, total });
  for (const b of res.bits) {
    const j = b.jokeId ? owned(c, b.jokeId) : undefined;
    if (j) j.heard = 3;
  }
  for (const f of newFacts) {
    if (!c.facts.includes(f.fact)) c.facts.push(f.fact);
    addJoke(c, f.joke);
    lines.push({ icon: 'fact', title: 'New joke from your life', text: `You said it out loud, so now it's material: "${joke(f.joke).title}."` });
  }

  if (plan.arena) {
    if (total >= 68) {
      c.rank = 4;
      c.headlined = true;
      lines.unshift({ icon: 'arena', title: 'You did it in an arena', text: 'Fifteen thousand people and one of them was your mom.' });
    } else {
      lines.unshift({ icon: 'arena', title: 'You played an arena', text: 'It got away from you a little. It was still an arena.' });
    }
    return { total, lines, picks: 0, offers: [], rankUp: c.rank > rankBefore };
  }

  if (total >= 65) {
    picks = 2;
    c.bigBooks += 1;
    lines.unshift({ icon: 'bigbook', title: 'Big joke book', text: 'Tony hands it over himself. Keep two new jokes.' });
  } else if (total >= 42) {
    picks = 1;
    lines.unshift({ icon: 'book', title: 'Small joke book', text: 'It fits in a pocket. Keep one new joke.' });
  } else {
    lines.unshift({ icon: 'nobook', title: 'No joke book', text: 'You get a handshake from the bass player. Firm.' });
  }
  if (picks > 0 && c.rank === 0) c.rank = 1;

  if (c.rank === 3) {
    if (total < 45) {
      c.strikes += 1;
      if (c.strikes >= 2) {
        c.rank = 1;
        c.strikes = 0;
        lines.push({ icon: 'strike', title: 'Off the regular list', text: "Two rough weeks. It's back to the bucket, and the bucket's fine." });
      } else {
        lines.push({ icon: 'strike', title: 'Strike one', text: 'Regulars bring a real minute. One more like that and you lose the spot.' });
      }
    } else if (total >= 65) c.strikes = 0;
  } else if (c.rank === 2 && total >= 62) {
    c.rank = 3;
    lines.push({ icon: 'regular', title: "You're a regular now", text: 'A spot every Monday, no bucket. Stay on until the last Monday and you play the arena.' });
  } else if (c.rank < 2 && (total >= 80 || (total >= 65 && c.bigBooks >= 2))) {
    c.rank = 2;
    lines.push({ icon: 'ticket', title: 'Golden ticket', text: 'No more waiting on the bucket. Follow it up with a strong night to become a regular.' });
  }
  const cash = Math.round(total * 0.8);
  c.cash += cash;
  lines.push({ icon: 'cash', title: `$${cash} in merch sales`, text: 'You sold a shirt with your face on it. The buyer asked who it was.' });
  const offers = picks > 0 ? offerJokes(c, picks === 2 ? 4 : 3, picks === 2) : [];
  c.book = picks > 0 && offers.length ? { offers, picks } : null;
  return { total, lines, picks, offers, rankUp: c.rank > rankBefore };
}

export function gearList(c: Career): GearDef[] {
  return c.gear.map((id) => GEARS.get(id)!).filter(Boolean);
}

export function jokeList(c: Career): { own: OwnedJoke; def: JokeDef }[] {
  return c.jokes.map((own) => ({ own, def: joke(own.id) }));
}

/** Keeps the set list valid: owned, unique, right size, filled with the best of the rest. */
export function tidySet(c: Career, size = SET_SIZE): string[] {
  const have = new Set(c.jokes.map((j) => j.id));
  const out = [...new Set(c.set)].filter((id) => have.has(id)).slice(0, size);
  const worth = (j: OwnedJoke) => {
    const d = joke(j.id);
    return d.power + j.level - (j.heard > 1 ? 4 : j.heard ? 1.5 : 0) + (d.topic === c.crowd.loves ? 2 : d.topic === c.crowd.hates ? -2.5 : 0);
  };
  for (const j of [...c.jokes].sort((a, b) => worth(b) - worth(a))) {
    if (out.length >= size) break;
    if (!out.includes(j.id)) out.push(j.id);
  }
  return out;
}

export function bestSet(c: Career, size = SET_SIZE): string[] {
  return tidySet({ ...c, set: [] }, size);
}
