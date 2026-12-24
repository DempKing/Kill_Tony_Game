export type Topic = 'dating' | 'money' | 'family' | 'work' | 'austin' | 'weird';
export const TOPICS: Topic[] = ['dating', 'money', 'family', 'work', 'austin', 'weird'];

export interface JokeDef {
  id: string;
  title: string;
  topic: Topic;
  setup: string;
  /** For callback jokes, {cb} is replaced by the best-landed joke of the night. */
  punch: string;
  tags: string[];
  /** 1 to 10. How hard it can hit before any performance. */
  power: number;
  /** Seconds of silence the punchline can take before the room breaks. */
  fuse: number;
  /** What a callback calls this joke. */
  cb: string;
  callback?: boolean;
  /** start: only in opening notebooks. fact: only earned in an interview. */
  from?: 'start' | 'fact';
}

/** A joke in the player's notebook. */
export interface OwnedJoke {
  id: string;
  level: 1 | 2 | 3;
  /** Kill Tony audiences remember. Counts down one per Monday. */
  heard: number;
}

export type ReplyKind = 'honest' | 'joke' | 'roast';
/** What the person asking wants out of you. Shown on screen as their tell. */
export type Tell = 'fishing' | 'teasing' | 'swinging';

export interface Reply {
  kind: ReplyKind;
  text: string;
  /** What the panel says or does back. */
  back: string;
}

export interface Question {
  ask: string;
  tell: Tell;
  replies: [Reply, Reply, Reply];
}

export interface Thread {
  id: string;
  /** How the fact reads in your file, e.g. "Lives in a storage unit". */
  fact: string;
  joke: string;
  root: Question;
  follow: Question;
  /** Asked on a later visit, once the fact is on the record. */
  again: Question;
}

export interface GuestDef {
  id: string;
  name: string;
  line: string;
  loves: ReplyKind;
  good: string[];
  bad: string[];
}

export interface GearDef {
  id: string;
  name: string;
  text: string;
  cost: number;
}
