import { CLOSERS, GENERAL, OPENERS, THREADS } from '../content/interview';
import { Rng } from '../core/rng';
import type { GuestDef, Question, Reply, ReplyKind, Tell, Thread } from './types';

/**
 * Four questions with Tony. Each has a tell: he's fishing, teasing or
 * swinging. Matching it grows the room's interest. Jokes cost one nerve,
 * roasts cost two, honesty gives one back and turns into new material.
 */

export const COST: Record<ReplyKind, number> = { honest: -1, joke: 1, roast: 2 };
export const MAX_NERVE = 5;
const FIT: Record<Tell, Record<ReplyKind, number>> = {
  fishing: { honest: 11, joke: 3, roast: -7 },
  teasing: { honest: 2, joke: 12, roast: 4 },
  swinging: { honest: 3, joke: -5, roast: 14 },
};

export type Verdict = 'hit' | 'fine' | 'miss' | 'dead';

export interface Answered {
  reply: Reply | null;
  verdict: Verdict;
  gain: number;
  guestLoved: boolean;
  learned: Thread | null;
}

export class Interview {
  grip: number;
  nerve: number;
  round = 0;
  readonly rounds = 4;
  question: Question;
  learned: Thread[] = [];

  private rng: Rng;
  private thread: Thread | null = null;
  private lastKind: ReplyKind | null = null;
  private wantsFollow = false;
  private general: Question[];

  constructor(setScore: number, nerve: number, readonly guest: GuestDef, private facts: string[], seed: number, bonus = 0) {
    this.rng = new Rng(seed);
    this.grip = Math.min(65, 16 + setScore * 0.26 + bonus);
    this.nerve = Math.max(1, Math.min(MAX_NERVE, nerve));
    const tier = setScore < 38 ? 'bad' : setScore < 70 ? 'ok' : 'great';
    this.question = this.rng.pick(OPENERS[tier]);
    this.general = this.rng.shuffle(GENERAL);
  }

  canUse(kind: ReplyKind): boolean {
    return COST[kind] <= this.nerve;
  }

  /** index -1 means the clock ran out. */
  answer(index: number): Answered {
    if (index < 0) {
      this.grip = Math.max(0, this.grip - 9);
      this.lastKind = null;
      return { reply: null, verdict: 'dead', gain: -9, guestLoved: false, learned: null };
    }
    const reply = this.question.replies[index];
    let gain = FIT[this.question.tell][reply.kind];
    const verdict: Verdict = gain >= 10 ? 'hit' : gain > 0 ? 'fine' : 'miss';
    const guestLoved = this.guest.loves === reply.kind && gain > 0;
    if (guestLoved) gain += 4;
    if (this.lastKind === reply.kind) gain -= 3;
    this.lastKind = reply.kind;
    this.nerve = Math.min(MAX_NERVE, Math.max(0, this.nerve - COST[reply.kind]));
    this.grip = Math.max(0, Math.min(100, this.grip + gain));
    let learned: Thread | null = null;
    if (this.thread && this.question === this.thread.root) {
      if (reply.kind === 'honest') {
        learned = this.thread;
        this.learned.push(this.thread);
        this.wantsFollow = true;
      } else this.thread = null;
    }
    return { reply, verdict, gain, guestLoved, learned };
  }

  get over(): boolean {
    return this.round >= this.rounds - 1;
  }

  next(): Question {
    this.round += 1;
    this.question = this.choose();
    return this.question;
  }

  private choose(): Question {
    if (this.round >= this.rounds - 1) return this.rng.pick(CLOSERS);
    if (this.wantsFollow && this.thread) {
      this.wantsFollow = false;
      return this.thread.follow;
    }
    if (this.round === 1) {
      const known = THREADS.filter((t) => this.facts.includes(t.fact));
      const fresh = THREADS.filter((t) => !this.facts.includes(t.fact));
      if (known.length && (!fresh.length || this.rng.chance(0.4))) return this.rng.pick(known).again;
      if (fresh.length) {
        this.thread = this.rng.pick(fresh);
        return this.thread.root;
      }
    }
    return this.general.pop()!;
  }

  get score(): number {
    return Math.round(this.grip);
  }
}
