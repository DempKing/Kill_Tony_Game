import { joke } from '../content/jokes';
import { Rng } from '../core/rng';
import type { JokeDef, OwnedJoke, Topic } from './types';

/**
 * The set itself, in real time. No drawing and no sound in here: the screen
 * calls step(dt), forwards taps, and reacts to the events that come back.
 *
 * One joke goes setup -> pause -> punch -> laugh. The player ends the pause:
 * the longer they hold it the bigger the laugh, until the room breaks. While
 * the laugh falls through "the pocket" they can throw a tag or roll into the
 * next joke. The score is the laughter itself, added up over the set.
 */

export type Phase = 'idle' | 'setup' | 'pause' | 'punch' | 'done';
export type PauseGrade = 'rushed' | 'good' | 'perfect' | 'broke';
export type TagGrade = 'pocket' | 'early' | 'late';

export interface MinuteMods {
  /** Multiplies the width of the perfect window. */
  perfect: number;
  /** Adds seconds to every fuse. */
  fuse: number;
  /** Multiplies tag strength. */
  tags: number;
  /** Added to starting heat. */
  heat: number;
  /** Extra nerve for this show. */
  nerve: number;
  /** Multiplies laughs per topic. */
  topic: Partial<Record<Topic, number>>;
  /** Added to callback power. */
  callback: number;
  /** Extra seconds after the kitten before the bear. */
  grace: number;
  /** Multiplies the first joke. */
  opener: number;
  /** Speeds up setups. */
  talk: number;
  /** Multiplies riffs. */
  riff: number;
  /** Softens how fast a quiet room cools. */
  cool: number;
}

export const NO_MODS: MinuteMods = {
  perfect: 1, fuse: 0, tags: 1, heat: 0, nerve: 0, topic: {}, callback: 0, grace: 0, opener: 1, talk: 1, riff: 1, cool: 1,
};

export interface MinuteOptions {
  set: OwnedJoke[];
  seconds: number;
  heat: number;
  loves: Topic | null;
  hates: Topic | null;
  mods?: Partial<MinuteMods>;
  relaxed?: boolean;
  /** Kill Tony crowds have heard last week's jokes. Open mics don't care. */
  remembers?: boolean;
  seed: number;
  /** Raw laughter worth 100 points. */
  par: number;
}

export type MinuteEvent =
  | { type: 'setup'; joke: JokeDef; text: string; seconds: number; rolling: boolean }
  | { type: 'pause'; fuse: number }
  | { type: 'punch'; text: string; seconds: number; grade: PauseGrade }
  | { type: 'laugh'; peak: number; grade: PauseGrade; run: number; joke: JokeDef }
  | { type: 'tag'; text: string; seconds: number; grade: TagGrade }
  | { type: 'tagLaugh'; peak: number; grade: TagGrade }
  | { type: 'riffOffer'; what: string }
  | { type: 'riffGone' }
  | { type: 'riff'; line: string; seconds: number }
  | { type: 'riffLaugh'; peak: number }
  | { type: 'kitten' }
  | { type: 'bear' }
  | { type: 'end'; reason: 'goodnight' | 'bear' | 'empty' };

export interface Bit {
  title: string;
  jokeId: string | null;
  start: number;
  end: number;
  peak: number;
  area: number;
  grade: PauseGrade | 'riff';
  tags: number;
}

export interface MinuteResult {
  score: number;
  laughSeconds: number;
  bits: Bit[];
  wave: number[];
  nerve: number;
  bear: boolean;
  closer: boolean;
  perfects: number;
  length: number;
}

const HAND = 3;
export const POCKET_TOP = 0.66;
export const POCKET_LOW = 0.22;
const RUSH = 0.35;
const PERFECT = 0.84;
const WAVE_DT = 0.1;

const RIFFS: [string, string][] = [
  ['A glass smashes', "Somebody's paying for that. Not me. Look at me."],
  ['A phone rings', "Answer it. If it's my mom, I'm not here."],
  ['A guy heads for the bathroom', "Take your time, sir. I'm not going to."],
  ['One guy claps alone', "Thank you, one guy. Tell the others."],
  ['The mic squeals', "Even the mic wants off this stage."],
  ['Somebody sneezes', "Bless you. That got a better reaction than my last joke."],
  ['A chair collapses', "That's the most support I've had all night."],
  ['Someone yells "WOOO"', "Ma'am, that's the setup. Save it."],
];

export class Minute {
  readonly mods: MinuteMods;
  phase: Phase = 'idle';
  time = 0;
  heat: number;
  nerve: number;
  /** Jokes still to come. The first three are the hand. */
  queue: OwnedJoke[];
  level = 0;
  peak = 0;
  current: { own: OwnedJoke; def: JokeDef; tagsLeft: string[] } | null = null;
  bits: Bit[] = [];
  wave: number[] = [];
  riff: { what: string; line: string; left: number } | null = null;

  private rng: Rng;
  private phaseTime = 0;
  private phaseLength = 0;
  private fuse = 1;
  private grade: PauseGrade = 'good';
  private saying: 'punch' | 'tag' | 'riff' = 'punch';
  private tagGrade: TagGrade = 'pocket';
  private pending = 0;
  private hold = 0;
  private rise = 0;
  private from = 0;
  private area = 0;
  private laughing = 0;
  private waveClock = 0;
  private events: MinuteEvent[] = [];
  private lastTopic: Topic | null = null;
  private run = 0;
  private kittenDone = false;
  private bear = false;
  private riffAt: number[];
  private riffDeck: [string, string][];
  private lastPeakAt = -9;

  constructor(readonly opt: MinuteOptions) {
    this.mods = { ...NO_MODS, ...opt.mods };
    this.rng = new Rng(opt.seed);
    this.heat = clamp(opt.heat + this.mods.heat, 5, 100);
    this.nerve = 3 + this.mods.nerve;
    this.queue = [...opt.set];
    this.riffDeck = this.rng.shuffle(RIFFS);
    this.riffAt = [this.rng.range(0.22, 0.42) * opt.seconds];
    if (opt.seconds > 45) this.riffAt.push(this.rng.range(0.6, 0.82) * opt.seconds);
  }

  get hand(): OwnedJoke[] {
    return this.queue.slice(0, HAND);
  }

  get raw(): number {
    return this.area;
  }

  get score(): number {
    return toScore(this.area, this.opt.par);
  }

  /** 0 to 1 is the closing spotlight; past 1 the room has broken. */
  get pauseProgress(): number {
    return this.phase === 'pause' ? this.phaseTime / this.fuse : 0;
  }

  get perfectFrom(): number {
    return 1 - (1 - PERFECT) * this.mods.perfect * (this.opt.relaxed ? 1.6 : 1);
  }

  get talkProgress(): number {
    return this.phaseLength > 0 ? Math.min(1, this.phaseTime / this.phaseLength) : 1;
  }

  get falling(): boolean {
    return this.level > 0 && this.rise <= 0 && this.hold <= 0;
  }

  get inPocket(): boolean {
    if (!this.falling || this.peak <= 0) return false;
    const f = this.level / this.peak;
    return f <= POCKET_TOP && f >= this.pocketLow;
  }

  get pocketLow(): number {
    return this.opt.relaxed ? POCKET_LOW * 0.6 : POCKET_LOW;
  }

  get canTag(): boolean {
    return this.phase === 'idle' && this.current !== null && this.current.tagsLeft.length > 0 && this.level > 0.02;
  }

  get canLeave(): boolean {
    return this.phase === 'idle' && (this.time >= this.opt.seconds * 0.7 || this.queue.length === 0);
  }

  private get bearAt(): number {
    return this.opt.seconds + 7 + this.mods.grace;
  }

  // --- What the player does ----------------------------------------------

  tell(index: number): boolean {
    if (this.phase !== 'idle' || index < 0 || index >= this.hand.length) return false;
    const rolling = this.inPocket;
    if (rolling) this.heat = clamp(this.heat + 5, 0, 100);
    const own = this.queue.splice(index, 1)[0];
    const def = joke(own.id);
    this.current = { own, def, tagsLeft: def.tags.slice(0, own.level >= 3 ? 2 : 1) };
    this.closeBit();
    const seconds = talkTime(def.setup, 0.235, 1.7, 4.6) / this.mods.talk;
    this.enter('setup', seconds);
    this.events.push({ type: 'setup', joke: def, text: def.setup, seconds, rolling });
    return true;
  }

  /** The one big button: end the pause, or throw a tag. */
  hit(): boolean {
    if (this.phase === 'pause') {
      this.deliver();
      return true;
    }
    if (this.canTag) {
      this.throwTag();
      return true;
    }
    return false;
  }

  takeRiff(): boolean {
    if (!this.riff || this.phase !== 'idle' || this.nerve <= 0) return false;
    const { line } = this.riff;
    this.riff = null;
    this.nerve -= 1;
    this.current = null;
    this.closeBit();
    this.saying = 'riff';
    const seconds = talkTime(line, 0.2, 1.1, 2.4);
    this.enter('punch', seconds);
    this.events.push({ type: 'riff', line, seconds });
    return true;
  }

  leave(): boolean {
    if (!this.canLeave) return false;
    this.finish('goodnight');
    return true;
  }

  // --- Time ------------------------------------------------------------------

  step(dt: number): MinuteEvent[] {
    if (this.phase !== 'done') {
      let left = Math.min(dt, 0.25);
      while (left > 1e-6 && this.current_phase() !== 'done') {
        const d = Math.min(left, 1 / 60);
        this.tick(d);
        left -= d;
      }
    }
    const out = this.events;
    this.events = [];
    return out;
  }

  private current_phase(): Phase {
    return this.phase;
  }

  private tick(dt: number): void {
    this.time += dt;
    this.phaseTime += dt;
    this.tickLaugh(dt);
    this.tickRiff(dt);

    if (this.phase === 'setup' && this.phaseTime >= this.phaseLength) {
      const relax = this.opt.relaxed ? 1.5 : 1;
      this.fuse = (this.current!.def.fuse + this.mods.fuse) * relax;
      this.enter('pause', 0);
      this.events.push({ type: 'pause', fuse: this.fuse });
    } else if (this.phase === 'pause') {
      // Nobody waits forever: the punchline falls out on its own.
      if (this.phaseTime >= this.fuse * (this.opt.relaxed ? 1.6 : 1.3)) this.deliver();
    } else if (this.phase === 'punch' && this.phaseTime >= this.phaseLength) {
      this.land();
    } else if (this.phase === 'idle' && this.level < 0.06) {
      this.heat = clamp(this.heat - 4 * this.mods.cool * dt, 0, 100);
    }

    if (!this.kittenDone && this.time >= this.opt.seconds) {
      this.kittenDone = true;
      this.events.push({ type: 'kitten' });
    }
    if (this.time >= this.bearAt && this.phase !== 'done') {
      // The bear doesn't interrupt a laugh. It interrupts you.
      if (this.phase !== 'idle' || (this.level < 0.06 && this.rise <= 0)) {
        if (this.phase !== 'idle') {
          this.bear = true;
          this.events.push({ type: 'bear' });
        }
        this.finish(this.bear ? 'bear' : 'goodnight');
      }
    } else if (this.phase === 'idle' && this.level < 0.03 && this.rise <= 0) {
      if (this.kittenDone) this.finish('goodnight');
      else if (this.queue.length === 0 && !this.riff && this.phaseTime > 1.2) this.finish('empty');
    }
  }

  private tickLaugh(dt: number): void {
    if (this.rise > 0) {
      this.rise -= dt;
      const k = 1 - Math.max(0, this.rise) / 0.32;
      this.level = this.from + (this.peak - this.from) * (1 - (1 - k) * (1 - k));
    } else if (this.hold > 0) {
      this.hold -= dt;
    } else if (this.level > 0) {
      // Talking over a laugh hushes it.
      const talking = this.phase === 'setup' || this.phase === 'pause';
      const tau = talking ? 0.4 : 1.15 + this.peak * 0.45;
      this.level *= Math.exp(-dt / tau);
      if (this.level < 0.012) this.level = 0;
    }
    this.area += this.level * dt;
    if (this.level > 0.1) this.laughing += dt;
    const bit = this.bits[this.bits.length - 1];
    if (bit && bit.end < 0) bit.area += this.level * dt;
    this.waveClock += dt;
    while (this.waveClock >= WAVE_DT) {
      this.waveClock -= WAVE_DT;
      this.wave.push(this.level);
    }
  }

  private tickRiff(dt: number): void {
    if (this.riff) {
      this.riff.left -= dt;
      if (this.riff.left <= 0) {
        this.riff = null;
        this.events.push({ type: 'riffGone' });
      }
    } else if (this.phase === 'idle' && this.nerve > 0 && this.riffAt.length > 0 && this.time >= this.riffAt[0] && this.time < this.opt.seconds - 3 && this.bits.length > 0) {
      this.riffAt.shift();
      const [what, line] = this.riffDeck.pop()!;
      this.riff = { what, line, left: this.opt.relaxed ? 6 : 3.6 };
      this.events.push({ type: 'riffOffer', what });
    }
  }

  private enter(p: Phase, seconds: number): void {
    this.phase = p;
    this.phaseTime = 0;
    this.phaseLength = seconds;
  }

  private deliver(): void {
    const x = this.pauseProgress;
    this.grade = x > (this.opt.relaxed ? 1.15 : 1.02) ? 'broke' : x >= this.perfectFrom ? 'perfect' : x < RUSH ? 'rushed' : 'good';
    this.pending = pausePower(x, this.grade, this.perfectFrom);
    if (this.grade === 'broke') this.nerve = Math.max(0, this.nerve - 1);
    this.saying = 'punch';
    const text = this.punchText();
    const seconds = talkTime(text, 0.17, 0.7, 2.1);
    this.enter('punch', seconds);
    this.events.push({ type: 'punch', text, seconds, grade: this.grade });
  }

  private punchText(): string {
    const def = this.current!.def;
    if (!def.callback) return def.punch;
    const best = this.bestLanded();
    return def.punch.replace('{cb}', best ? joke(best).cb : 'this. This right here');
  }

  private bestLanded(): string | null {
    let top: Bit | null = null;
    for (const b of this.bits) {
      if (b.jokeId && b.jokeId !== this.current?.def.id && (!top || b.peak > top.peak)) top = b;
    }
    return top ? top.jokeId : null;
  }

  private throwTag(): void {
    const cur = this.current!;
    const text = cur.tagsLeft.shift()!;
    const f = this.level / Math.max(0.01, this.peak);
    this.tagGrade = this.inPocket ? 'pocket' : !this.falling || f > POCKET_TOP ? 'early' : 'late';
    const k = this.tagGrade === 'pocket' ? 1.06 : this.tagGrade === 'early' ? 0.55 : 0.6;
    this.pending = this.peak * k * this.mods.tags;
    if (this.tagGrade === 'early') {
      this.rise = 0;
      this.hold = 0;
      this.level *= 0.55;
    }
    this.saying = 'tag';
    const seconds = talkTime(text, 0.15, 0.6, 1.7);
    this.enter('punch', seconds);
    this.events.push({ type: 'tag', text, seconds, grade: this.tagGrade });
  }

  private land(): void {
    this.enter('idle', 0);
    if (this.saying === 'riff') {
      const peak = (0.45 + this.heat / 170) * this.mods.riff;
      this.openBit('Crowd work', null, 'riff');
      this.startLaugh(peak);
      this.heat = clamp(this.heat + 9, 0, 100);
      this.events.push({ type: 'riffLaugh', peak });
      return;
    }
    const cur = this.current!;
    if (this.saying === 'tag') {
      const bit = this.bits[this.bits.length - 1];
      if (bit) bit.tags += 1;
      this.startLaugh(this.pending);
      this.heat = clamp(this.heat + (this.tagGrade === 'pocket' ? 6 : -3), 0, 100);
      this.events.push({ type: 'tagLaugh', peak: this.pending, grade: this.tagGrade });
      return;
    }
    this.run = cur.def.topic === this.lastTopic ? this.run + 1 : 0;
    this.lastTopic = cur.def.topic;
    const peak = this.jokePower(cur.own, true) * this.pending;
    this.openBit(cur.def.title, cur.def.id, this.grade);
    this.startLaugh(peak);
    this.heat = clamp(this.heat + (this.grade === 'broke' ? -12 : (peak - 0.42) * 20), 0, 100);
    this.events.push({ type: 'laugh', peak, grade: this.grade, run: this.run, joke: cur.def });
  }

  /** Peak laugh for a joke right now, before the pause. Also drives the strength shown on cards. */
  jokePower(own: OwnedJoke, live = false): number {
    const def = joke(own.id);
    let power = def.power + (own.level - 1) * 1.1;
    if (def.callback) power += Math.min(4.5, this.bits.filter((b) => b.jokeId && b.peak > 0.4).length * 1.3) + this.mods.callback;
    let k = (power / 10) * (0.55 + (this.heat / 100) * 0.8);
    k *= this.taste(def.topic);
    k *= this.mods.topic[def.topic] ?? 1;
    const run = live ? this.run : def.topic === this.lastTopic ? this.run + 1 : 0;
    k *= 1 + Math.min(run, 3) * 0.15;
    if (this.opt.remembers && own.heard > 0) k *= own.heard > 1 ? 0.55 : 0.8;
    if (this.bits.length === 0) k *= this.mods.opener;
    return k;
  }

  taste(topic: Topic): number {
    return topic === this.opt.loves ? 1.3 : topic === this.opt.hates ? 0.65 : 1;
  }

  private startLaugh(peak: number): void {
    this.from = this.level;
    this.peak = Math.max(peak, this.level * 0.7);
    this.rise = 0.32;
    this.hold = 0.15 + 0.4 * Math.min(peak, 1.5);
    this.lastPeakAt = this.time;
    const bit = this.bits[this.bits.length - 1];
    if (bit) bit.peak = Math.max(bit.peak, peak);
  }

  private openBit(title: string, jokeId: string | null, grade: Bit['grade']): void {
    this.closeBit();
    this.bits.push({ title, jokeId, start: this.time, end: -1, peak: 0, area: 0, grade, tags: 0 });
  }

  private closeBit(): void {
    const bit = this.bits[this.bits.length - 1];
    if (bit && bit.end < 0) bit.end = this.time;
  }

  private finish(reason: 'goodnight' | 'bear' | 'empty'): void {
    this.closeBit();
    if (this.closer) this.area *= 1.08;
    if (this.bear) this.area *= 0.88;
    this.phase = 'done';
    this.riff = null;
    this.events.push({ type: 'end', reason });
  }

  /** Ending on a real laugh right around the kitten. */
  get closer(): boolean {
    return !this.bear && this.lastPeakAt >= this.opt.seconds - 7 && this.peak >= 0.6;
  }

  result(): MinuteResult {
    return {
      score: this.score,
      laughSeconds: Math.round(this.laughing),
      bits: this.bits.map((b) => ({ ...b })),
      wave: [...this.wave],
      nerve: this.nerve,
      bear: this.bear,
      closer: this.closer,
      perfects: this.bits.filter((b) => b.grade === 'perfect').length,
      length: this.time,
    };
  }
}

/** How much a pause of length x (1 is the breaking point) multiplies the laugh. */
export function pausePower(x: number, grade: PauseGrade, perfectFrom: number): number {
  if (grade === 'broke') return 0.42;
  if (grade === 'perfect') return 1.5;
  if (x < RUSH) return 0.6 + (x / RUSH) * 0.12;
  return 0.75 + ((x - RUSH) / Math.max(0.01, perfectFrom - RUSH)) * 0.5;
}

export function talkTime(text: string, perWord: number, min: number, max: number): number {
  return clamp(text.split(/\s+/).length * perWord, min, max);
}

/** Straight line to 70, then it gets harder: nobody stumbles into a 95. */
export function toScore(area: number, par: number): number {
  const x = area / par;
  const s = x <= 0.7 ? x * 100 : 70 + 30 * (1 - Math.exp(-(x - 0.7) / 0.42));
  return Math.round(clamp(s, 0, 100));
}

export function clamp(v: number, a: number, b: number): number {
  return v < a ? a : v > b ? b : v;
}
