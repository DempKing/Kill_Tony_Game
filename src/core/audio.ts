import { settings } from './save';
import { Rng } from './rng';

/**
 * Every sound is made here, so there's nothing to download. The crowd is a
 * pile of individual laughers whose rate and volume follow the laugh level.
 */
class Sound {
  private ctx: AudioContext | null = null;
  private fx!: GainNode;
  private room!: GainNode;
  private music!: GainNode;
  private roar!: GainNode;
  private hum!: GainNode;
  private tension!: { osc: OscillatorNode; gain: GainNode };
  private laughs: AudioBuffer[] = [];
  private syllables: AudioBuffer[] = [];
  private noise!: AudioBuffer;
  private due = 0;
  private clapDue = 0;
  private rng = new Rng(9);
  private beat = 0;
  private nextBeat = 0;
  private playing = false;

  /** Browsers only allow sound after a tap. */
  unlock(): void {
    if (this.ctx) {
      if (this.ctx.state !== 'running') void this.ctx.resume();
      return;
    }
    try {
      this.build(new AudioContext());
    } catch {
      this.ctx = null;
    }
  }

  private build(ctx: AudioContext): void {
    this.ctx = ctx;
    const master = ctx.createDynamicsCompressor();
    master.threshold.value = -14;
    master.ratio.value = 5;
    master.connect(ctx.destination);
    this.fx = ctx.createGain();
    this.music = ctx.createGain();
    this.fx.connect(master);
    this.music.connect(master);
    this.noise = this.fill(2, (_, r) => r.next() * 2 - 1, 21);
    const verb = ctx.createConvolver();
    const ir = ctx.createBuffer(2, ctx.sampleRate * 0.9, ctx.sampleRate);
    for (let c = 0; c < 2; c++) {
      const d = ir.getChannelData(c);
      for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 3.2) * 0.35;
    }
    verb.buffer = ir;
    verb.connect(this.fx);
    this.room = ctx.createGain();
    this.room.connect(this.fx);
    this.room.connect(verb);

    this.roar = this.bed(900, 0.7);
    this.hum = this.bed(320, 0.5);
    const osc = ctx.createOscillator();
    osc.type = 'triangle';
    const gain = ctx.createGain();
    gain.gain.value = 0;
    osc.connect(gain).connect(this.fx);
    osc.start();
    this.tension = { osc, gain };

    const r = new Rng(4);
    for (let i = 0; i < 12; i++) this.laughs.push(this.laugh(r));
    const vowels = [[730, 1190], [530, 1840], [300, 2200], [570, 900], [440, 1100], [640, 1500]];
    for (const [a, b] of vowels) this.syllables.push(this.voice([{ at: 0, len: 0.13, f0: 150, f1: a, f2: b, amp: 1, breath: 0.05 }], 0.15));
    this.volume();
    void ctx.resume();
  }

  private bed(freq: number, q: number): GainNode {
    const ctx = this.ctx!;
    const src = ctx.createBufferSource();
    src.buffer = this.noise;
    src.loop = true;
    const f = ctx.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = freq;
    f.Q.value = q;
    const g = ctx.createGain();
    g.gain.value = 0;
    src.connect(f).connect(g).connect(this.room);
    src.start();
    return g;
  }

  volume(): void {
    if (!this.ctx) return;
    this.fx.gain.value = settings.sound;
    this.music.gain.value = settings.music * 0.5;
  }

  private fill(seconds: number, fn: (t: number, r: Rng) => number, seed: number): AudioBuffer {
    const ctx = this.ctx!;
    const buf = ctx.createBuffer(1, Math.ceil(seconds * ctx.sampleRate), ctx.sampleRate);
    const d = buf.getChannelData(0);
    const r = new Rng(seed);
    for (let i = 0; i < d.length; i++) d[i] = fn(i / ctx.sampleRate, r);
    return buf;
  }

  /** Voiced sounds: harmonics of a pitch, weighted by where a mouth resonates. */
  private voice(parts: { at: number; len: number; f0: number; f1: number; f2: number; amp: number; breath: number }[], seconds: number): AudioBuffer {
    const rate = 22050;
    const buf = this.ctx!.createBuffer(1, Math.ceil(seconds * rate), rate);
    const d = buf.getChannelData(0);
    for (const p of parts) {
      const n = Math.floor(p.len * rate);
      const start = Math.floor(p.at * rate);
      const count = Math.min(22, Math.floor(3800 / p.f0));
      const w: number[] = [];
      for (let k = 1; k <= count; k++) {
        const f = k * p.f0;
        const bump = (c: number, s: number) => Math.exp(-((f - c) ** 2) / (2 * s * s));
        w.push((bump(p.f1, 130) + 0.6 * bump(p.f2, 170) + 0.25 * bump(2700, 260) + 0.08) / Math.sqrt(k));
      }
      for (let i = 0; i < n && start + i < d.length; i++) {
        const t = i / rate;
        const x = i / n;
        const env = Math.min(1, x * 9) * Math.pow(1 - x, 1.3);
        const ph = 2 * Math.PI * p.f0 * (t - (0.12 * t * t) / p.len);
        let v = 0;
        for (let k = 0; k < count; k++) v += w[k] * Math.sin((k + 1) * ph);
        const h = x < 0.3 ? (Math.random() * 2 - 1) * (0.3 - x) : 0;
        d[start + i] += p.amp * env * v * 0.32 + p.amp * p.breath * (h + (Math.random() * 2 - 1) * 0.12 * env);
      }
    }
    return buf;
  }

  private laugh(r: Rng): AudioBuffer {
    const f0 = r.chance(0.5) ? r.range(125, 185) : r.range(210, 330);
    const step = r.range(0.14, 0.2);
    const n = 4 + r.int(5);
    const f1 = r.range(560, 800);
    const parts = Array.from({ length: n }, (_, i) => ({
      at: 0.02 + i * step * (1 + i * 0.02), len: step * r.range(0.62, 0.8), f0: f0 * (1.18 - i * 0.045) * r.range(0.97, 1.03), f1, f2: f1 * r.range(1.6, 2.1), amp: Math.pow(0.9, i), breath: r.range(0.5, 1.2),
    }));
    return this.voice(parts, n * step * 1.2 + 0.2);
  }

  private play(buf: AudioBuffer, gain: number, rate = 1, out: AudioNode = this.fx, pan = 0, when = 0): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const s = ctx.createBufferSource();
    s.buffer = buf;
    s.playbackRate.value = rate;
    const g = ctx.createGain();
    g.gain.value = gain;
    if (pan !== 0 && ctx.createStereoPanner) {
      const p = ctx.createStereoPanner();
      p.pan.value = pan;
      s.connect(g).connect(p).connect(out);
    } else s.connect(g).connect(out);
    s.start(when || ctx.currentTime);
  }

  /** Called every frame of a show with the laugh level. */
  crowd(level: number, dt: number): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const now = ctx.currentTime;
    this.roar.gain.setTargetAtTime(Math.min(0.32, level * level * 0.16), now, 0.08);
    this.hum.gain.setTargetAtTime(0.022, now, 0.4);
    if (level < 0.05) return;
    this.due += dt * (3 + level * 26);
    while (this.due > 1) {
      this.due -= 1;
      this.play(this.rng.pick(this.laughs), (0.1 + level * 0.16) * this.rng.range(0.5, 1), this.rng.range(0.88, 1.2), this.room, this.rng.range(-0.85, 0.85));
    }
    if (level > 0.85) {
      this.clapDue += dt * level * 34;
      while (this.clapDue > 1) {
        this.clapDue -= 1;
        this.hit(this.rng.range(900, 1900), 0.05, 0.1 * level, 1.2, this.room);
      }
    }
  }

  quiet(): void {
    if (!this.ctx) return;
    const now = this.ctx.currentTime;
    this.roar.gain.setTargetAtTime(0, now, 0.2);
    this.hum.gain.setTargetAtTime(0, now, 0.2);
    this.pause(0);
  }

  /** The held breath before a punchline. x runs 0 to 1. */
  pause(x: number): void {
    if (!this.ctx) return;
    const now = this.ctx.currentTime;
    this.tension.gain.gain.setTargetAtTime(x > 0 && x < 1 ? 0.02 + x * 0.05 : 0, now, 0.03);
    this.tension.osc.frequency.setTargetAtTime(110 + x * x * 190, now, 0.02);
  }

  private hit(freq: number, len: number, gain: number, q = 0.8, out: AudioNode = this.fx, when = 0): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const at = when || ctx.currentTime;
    const s = ctx.createBufferSource();
    s.buffer = this.noise;
    const f = ctx.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = freq;
    f.Q.value = q;
    const g = ctx.createGain();
    g.gain.setValueAtTime(gain, at);
    g.gain.exponentialRampToValueAtTime(0.0008, at + len);
    s.connect(f).connect(g).connect(out);
    s.start(at, this.rng.range(0, 1.5), len + 0.02);
  }

  private tone(type: OscillatorType, from: number, to: number, len: number, gain: number, out: AudioNode = this.fx, when = 0): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const at = when || ctx.currentTime;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.setValueAtTime(from, at);
    o.frequency.exponentialRampToValueAtTime(Math.max(20, to), at + len);
    const g = ctx.createGain();
    g.gain.setValueAtTime(0.0008, at);
    g.gain.exponentialRampToValueAtTime(gain, at + 0.008);
    g.gain.exponentialRampToValueAtTime(0.0008, at + len);
    o.connect(g).connect(out);
    o.start(at);
    o.stop(at + len + 0.02);
  }

  /** One mumbled syllable. pitch 1 is an average speaker. */
  syllable(pitch: number): void {
    if (this.syllables.length) this.play(this.rng.pick(this.syllables), 0.24, pitch * this.rng.range(0.92, 1.1));
  }

  click(): void {
    this.hit(2600, 0.035, 0.22, 1.5);
    this.tone('square', 240, 160, 0.04, 0.05);
  }

  paper(): void {
    this.hit(3800, 0.12, 0.16, 0.6);
    this.hit(2100, 0.09, 0.12, 0.6);
  }

  perfect(): void {
    this.tone('triangle', 880, 880, 0.12, 0.12);
    if (this.ctx) this.tone('triangle', 1320, 1320, 0.22, 0.12, this.fx, this.ctx.currentTime + 0.07);
  }

  rimshot(): void {
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    this.tone('sine', 220, 120, 0.12, 0.4, this.fx, t);
    this.tone('sine', 160, 80, 0.14, 0.4, this.fx, t + 0.13);
    this.hit(6500, 0.5, 0.25, 0.4, this.fx, t + 0.3);
  }

  cough(): void {
    if (!this.ctx) return;
    const t = this.ctx.currentTime;
    this.hit(700, 0.12, 0.6, 1.4, this.room, t);
    this.hit(620, 0.16, 0.5, 1.4, this.room, t + 0.22);
  }

  horn(): void {
    if (!this.ctx) return;
    for (const [d, l] of [[0, 0.12], [0.16, 0.12], [0.32, 0.5]]) {
      for (const f of [466, 587, 698]) this.tone('sawtooth', f, f * 0.985, l, 0.07, this.fx, this.ctx.currentTime + d);
    }
  }

  kitten(): void {
    if (!this.ctx) return;
    const buf = this.fill(0.75, (t) => {
      const x = t / 0.75;
      const f = 560 + 420 * Math.sin(Math.PI * Math.min(1, x * 1.15)) ** 1.4;
      const ph = 2 * Math.PI * f * t;
      const env = Math.min(1, x * 8) * Math.pow(1 - x, 0.8);
      return env * (Math.sin(ph) * 0.5 + Math.sin(ph * 2) * 0.35 + Math.sin(ph * 3) * 0.2 * x) * 0.4;
    }, 1);
    this.play(buf, 0.8);
  }

  bear(): void {
    if (!this.ctx) return;
    let low = 0;
    const buf = this.fill(1.5, (t, r) => {
      const x = t / 1.5;
      const env = Math.min(1, x * 6) * Math.pow(1 - x, 0.6);
      low += ((r.next() * 2 - 1) - low) * 0.09;
      const rasp = 0.55 + 0.45 * Math.sin(2 * Math.PI * 27 * t);
      const f = 88 - 24 * x;
      return Math.tanh(env * rasp * (low * 6 + Math.sin(2 * Math.PI * f * t) + 0.6 * Math.sin(4 * Math.PI * f * t)) * 1.6);
    }, 2);
    this.play(buf, 0.75, 1, this.room);
  }

  stamp(): void {
    this.tone('sine', 130, 45, 0.18, 0.6);
    this.hit(1200, 0.08, 0.35);
  }

  /** The house band: a small funk loop between scenes. */
  band(on: boolean): void {
    if (on && !this.playing && this.ctx) this.nextBeat = this.ctx.currentTime + 0.05;
    this.playing = on;
  }

  tick(): void {
    const ctx = this.ctx;
    if (!ctx || !this.playing || ctx.state !== 'running' || settings.music <= 0) return;
    const step = 60 / 104 / 4;
    if (this.nextBeat < ctx.currentTime - 0.3) this.nextBeat = ctx.currentTime + 0.05;
    while (this.nextBeat < ctx.currentTime + 0.18) {
      const t = this.nextBeat + (this.beat % 2 ? step * 0.16 : 0);
      const s = this.beat % 16;
      const bar = Math.floor(this.beat / 16) % 4;
      const root = [41.2, 41.2, 55, 49][bar];
      const out = this.music;
      if ([0, 7, 10].includes(s)) this.tone('sine', 125, 44, 0.16, 0.7, out, t);
      if (s === 4 || s === 12) this.hit(1900, 0.13, 0.42, 0.6, out, t);
      this.hit(8200, s % 4 === 2 ? 0.09 : 0.03, s % 2 ? 0.05 : 0.1, 0.9, out, t);
      const bass: Record<number, number> = { 0: 1, 3: 1, 6: 1.5, 8: 1, 11: 1.782, 14: 2 };
      if (bass[s]) this.tone('sawtooth', root * bass[s] * 2, root * bass[s] * 2, 0.15, 0.2, out, t);
      if ([2, 5, 9, 13].includes(s) && bar % 2 === 0) for (const m of [4, 4.757, 6]) this.tone('square', root * m * 2, root * m * 2, 0.06, 0.03, out, t);
      if (bar === 3 && s >= 12) for (const m of [4, 6]) this.tone('sawtooth', root * m * 2, root * m * 2, 0.1, 0.045, out, t);
      this.beat += 1;
      this.nextBeat += step;
    }
  }
}

export const sound = new Sound();
