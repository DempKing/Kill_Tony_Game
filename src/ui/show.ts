import { DESK, type Look } from '../art/look';
import { HaField, drawCrowdFaces, drawDesk, drawStage, type Mood, type ShowState, type Venue } from '../art/scene';
import { YELLOW, heatInks } from '../art/color';
import { sound } from '../core/audio';
import { saveSettings, settings } from '../core/save';
import { Minute, POCKET_TOP, type MinuteEvent, type MinuteOptions, type MinuteResult } from '../game/minute';
import type { GuestDef } from '../game/types';
import { joke } from '../content/jokes';
import { button, camera, h, show, svg } from './dom';
import { ICON, TOPIC } from './icons';

export interface ShowSetup {
  venue: Venue;
  look: Look;
  guest: GuestDef | null;
  options: MinuteOptions;
}

const TIPS: Record<string, [string, string, string]> = {
  pick: ['Pick a joke', 'The clock is already running. The pips show how hard each one should hit in this room right now.', 'Got it'],
  pause: ['Hold the pause', "The spotlight is closing in. The longer you wait, the bigger the laugh. Tap while it's inside the gold ring. Wait past it and you lose them.", 'Let me try'],
  tag: ['Ride the laugh', "Let them laugh, then tap when the bar drops into the gold zone. Tag the joke there, or start the next one. Going early steps on your own laugh.", 'Got it'],
  riff: ['Something happened', 'Tap the green bubble to work the crowd. It costs one nerve, and you need nerve for the interview too.', 'Got it'],
};

/** The set. Resolves when the comic walks off. */
export function playSet(s: ShowSetup): Promise<MinuteResult> {
  return new Promise((resolve) => {
    const m = new Minute(s.options);
    const has = new HaField();
    const state: ShowState = {
      venue: s.venue, t: 0, heat: m.heat, laugh: 0, talking: false, pause: 0, perfectFrom: m.perfectFrom,
      comic: s.look, sincePunch: 9, sad: 0, still: settings.still,
    };
    const pitch = 0.8 + ((s.look.skin.charCodeAt(2) + s.look.hair.length * 7 + s.look.nose * 5) % 10) / 14;
    let frozen = false;
    let done = false;
    let talkClock = 0;
    let cut = 0;
    let badgeUntil = 0;
    let clock = 0;
    let lastFlash = 0;
    let desk: { mood: Mood; until: number } = { mood: 'watch', until: 0 };

    // --- Pieces of the screen ---------------------------------------------------
    const timeEl = h('div.clock', { role: 'timer' }, '1:00');
    const heatBar = h('i');
    const heatWord = h('span');
    const heat = h('div.heat', { role: 'img' }, heatBar, heatWord);
    const nerveEl = h('div.nerve');
    const pauseBtn = button(svg(ICON.gear), () => pauseMenu(), 'icon quiet', { 'aria-label': 'Pause and settings' });
    const caption = h('div.caption', { 'aria-live': 'polite' });
    const badgeBox = h('div');
    const main = camera('main', 'You on stage', (ctx, w, hh, _t, dt) => {
      tick(dt);
      state.t = clock;
      state.heat += (m.heat - state.heat) * Math.min(1, dt * 4);
      drawStage(ctx, w, hh, state, has);
      if (lastFlash > 0) {
        ctx.globalAlpha = lastFlash;
        ctx.fillStyle = '#fff';
        ctx.fillRect(0, 0, w, hh);
        ctx.globalAlpha = 1;
      }
    });
    main.append(badgeBox, caption);
    const side = camera('desk', 'The desk and the crowd', (ctx, w, hh) => {
      if (s.venue === 'mic' || clock < cut) drawCrowdFaces(ctx, w, hh, clock, state.heat, m.level);
      else {
        const mood: Mood = clock < desk.until ? desk.mood : m.level > 0.22 ? 'laugh' : 'watch';
        const seat = (id: string, name: string, calm: Mood) => ({ look: DESK[id], name, mood: mood === 'watch' ? calm : mood });
        drawDesk(ctx, w, hh, [
          ...(s.guest ? [seat(s.guest.id, s.guest.name, m.heat < 30 ? 'bored' : 'watch')] : []),
          seat('tony', 'Tony', m.phase === 'pause' ? 'lean' : 'watch'),
          seat('redban', 'Redban', 'watch'),
        ], clock, state.heat, m.level);
      }
    });
    const wave = camera('wave', 'Your laughter so far', (ctx, w, hh) => drawWave(ctx, w, hh, m.wave, s.options.seconds, m.time, state.heat));
    const hand = h('div.hand');
    const fill = h('div.fill');
    const zone = h('div.zone');
    const label = h('span');
    const big = h('button.big', { type: 'button' }, fill, zone, label) as HTMLButtonElement;
    const ctl = h('div.ctl', null, hand, big);
    const screen = h('div.show', null, h('div.bar', null, timeEl, heat, nerveEl, pauseBtn), main, wave, side, ctl);
    zone.style.left = `${m.pocketLow * 100}%`;
    zone.style.width = `${(POCKET_TOP - m.pocketLow) * 100}%`;

    // --- Input ----------------------------------------------------------------------
    const act = () => {
      if (frozen || done) return;
      sound.unlock();
      if (m.hit()) return;
      if (m.phase === 'idle' && m.canLeave && !m.canTag) m.leave();
    };
    big.addEventListener('pointerdown', (e) => { e.preventDefault(); act(); });
    main.addEventListener('pointerdown', (e) => {
      if (m.phase === 'pause' && !(e.target as HTMLElement).closest('button')) act();
    });
    const tell = (i: number) => {
      if (frozen || done) return;
      sound.unlock();
      if (m.tell(i)) sound.paper();
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.repeat || document.querySelector('.scrim')) return;
      if (frozen) return;
      if (e.code === 'Space' || e.code === 'Enter') { e.preventDefault(); act(); }
      else if (['1', '2', '3'].includes(e.key)) tell(Number(e.key) - 1);
      else if (e.key.toLowerCase() === 'r') m.takeRiff();
      else if (e.key === 'Escape') pauseMenu();
    };
    window.addEventListener('keydown', onKey);
    const onHide = () => { if (document.hidden && !frozen && !done) pauseMenu(); };
    document.addEventListener('visibilitychange', onHide);

    function pauseMenu(): void {
      if (done || frozen) return;
      frozen = true;
      sound.quiet();
      const el = h('div.coach', { role: 'dialog', 'aria-modal': 'true', 'aria-label': 'Paused' }, h('div', null,
        h('h2', null, 'Paused'),
        h('p', null, 'The room is holding its breath for you.'),
        button('Back to the mic', () => { el.remove(); frozen = false; }, 'primary', { 'data-focus': true })));
      screen.append(el);
      el.querySelector('button')?.focus();
    }

    function tip(id: string): void {
      if (settings.seen.includes(id) || frozen) return;
      settings.seen.push(id);
      saveSettings();
      frozen = true;
      const [title, text, ok] = TIPS[id];
      const el = h('div.coach', { role: 'dialog', 'aria-modal': 'true', 'aria-label': title }, h('div', null, h('h2', null, title), h('p', null, text),
        button(ok, () => { el.remove(); frozen = false; }, 'primary')));
      screen.append(el);
      el.querySelector('button')?.focus();
    }

    // --- Things that happen ----------------------------------------------------------
    let words: HTMLElement[] = [];
    let speechMs = 1;
    let speechAt = 0;
    function say(text: string, seconds: number, punch: boolean): void {
      words = text.split(' ').map((w) => h('span.off', null, w + ' '));
      caption.className = punch ? 'caption punch' : 'caption';
      caption.replaceChildren(...words);
      speechMs = seconds;
      speechAt = 0;
    }
    function badge(text: string, cls = '', secs = 1.1): void {
      badgeBox.replaceChildren(h('div', { class: `badge ${cls}` }, text));
      badgeUntil = clock + secs;
    }
    function react(mood: Mood, secs: number): void {
      desk = { mood, until: clock + secs };
    }

    function on(e: MinuteEvent): void {
      switch (e.type) {
        case 'setup':
          say(e.text, e.seconds * 0.96, false);
          if (e.rolling) badge('Rolling', '', 0.8);
          state.sad = 0;
          break;
        case 'pause':
          tip('pause');
          break;
        case 'punch':
          say(e.text, e.seconds, true);
          sound.pause(0);
          if (e.grade === 'perfect') { badge('Perfect pause'); sound.perfect(); lastFlash = settings.still ? 0 : 0.5; }
          else if (e.grade === 'broke') { badge('Lost them', 'cold'); sound.cough(); }
          else if (e.grade === 'rushed') badge('Rushed it', 'cold');
          break;
        case 'laugh':
          state.sincePunch = 0;
          state.sad = e.peak < 0.3 ? 1 : 0;
          if (e.peak > 0.95) { cut = clock + 1.3; sound.rimshot(); }
          if (e.peak < 0.3) react('bored', 2);
          if (e.peak > 1.25 && s.venue !== 'mic') sound.horn();
          if (e.run > 0 && e.grade !== 'broke') badge(`${TOPIC[e.joke.topic].name} run x${e.run + 1}`, '', 0.9);
          build();
          break;
        case 'tag':
          say(e.text, e.seconds, true);
          if (e.grade === 'early') badge('Stepped on it', 'cold');
          else if (e.grade === 'late') badge('Too late', 'cold');
          break;
        case 'tagLaugh':
          state.sincePunch = 0;
          if (e.grade === 'pocket') { badge('Tagged it'); if (e.peak > 1) cut = clock + 1; }
          build();
          break;
        case 'riffOffer':
          offerRiff(e.what);
          break;
        case 'riffGone':
          riffEl?.remove();
          riffEl = null;
          break;
        case 'riff':
          riffEl?.remove();
          riffEl = null;
          say(e.line, e.seconds, true);
          break;
        case 'riffLaugh':
          state.sincePunch = 0;
          badge('Crowd work');
          build();
          break;
        case 'kitten':
          sound.kitten();
          badge('Meow! Time.', 'red', 1.8);
          break;
        case 'bear':
          sound.bear();
          badge('THE BEAR', 'red', 3);
          react('shock', 3);
          break;
        case 'end':
          done = true;
          sound.pause(0);
          state.talking = false;
          caption.replaceChildren();
          setTimeout(finish, e.reason === 'bear' ? 2100 : 900);
      }
    }

    function finish(): void {
      window.removeEventListener('keydown', onKey);
      document.removeEventListener('visibilitychange', onHide);
      sound.quiet();
      resolve(m.result());
    }

    let riffEl: HTMLElement | null = null;
    let riffTimer: HTMLElement | null = null;
    function offerRiff(what: string): void {
      riffTimer = h('i');
      riffEl = button([h('b', null, what), 'Say something', riffTimer], () => { if (!frozen) m.takeRiff(); }, '', {});
      riffEl.className = 'riff';
      main.append(riffEl);
      tip('riff');
    }

    // --- Cards ----------------------------------------------------------------------------
    function build(): void {
      const cards = m.hand.map((own, i) => {
        const d = joke(own.id);
        const t = TOPIC[d.topic];
        const taste = m.taste(d.topic);
        const note = own.heard > 1 && s.options.remembers ? 'They heard it last week' : own.heard === 1 && s.options.remembers ? 'They might remember it' : d.callback ? 'Callback' : taste > 1 ? 'They love these' : taste < 1 ? 'Tough sell' : '';
        const c = h('button.card', { type: 'button', style: `--c:${t.color}` },
          h('span.topic', null, svg(t.icon), h('span', null, t.name), taste !== 1 ? h('em', null, svg(taste > 1 ? ICON.heart : ICON.x)) : null),
          h('h3', null, d.title), note ? h('span.note', null, note) : null, pips(strength(m.jokePower(own))));
        c.addEventListener('click', () => tell(i));
        return c;
      });
      while (cards.length < 3 && hand.children.length) cards.push(h('div'));
      hand.replaceChildren(...cards);
    }

    let mode = '';
    function setMode(id: string, text: string, sub: string, cls: string): void {
      const key = id + sub;
      if (key === mode) return;
      mode = key;
      big.className = `big ${cls}`;
      label.replaceChildren(text, sub ? h('small', null, sub) : '');
    }

    function refresh(): void {
      const left = Math.ceil(s.options.seconds - m.time);
      timeEl.textContent = left >= 0 ? `${Math.floor(left / 60)}:${String(left % 60).padStart(2, '0')}` : `+${-left}`;
      timeEl.classList.toggle('late', left <= 5);
      heat.style.setProperty('--v', `${m.heat}%`);
      heatBar.style.setProperty('--v', `${m.heat}%`);
      heatWord.textContent = heatName(m.heat);
      if (nerveEl.children.length !== Math.max(3, m.nerve) || nerveEl.dataset.n !== String(m.nerve)) {
        nerveEl.dataset.n = String(m.nerve);
        nerveEl.replaceChildren(...Array.from({ length: Math.max(3, m.nerve) }, (_, i) => h('i', { class: i < m.nerve ? 'on' : '' })));
        nerveEl.setAttribute('aria-label', `${m.nerve} nerve`);
        nerveEl.title = 'Nerve';
      }
      const pausing = m.phase === 'pause';
      ctl.classList.toggle('pausing', pausing);
      fill.style.setProperty('--v', `${m.peak > 0 && m.phase === 'idle' ? (m.level / m.peak) * 100 : 0}%`);
      zone.style.display = m.canTag ? '' : 'none';
      const idle = m.phase === 'idle';
      const roll = idle && m.inPocket;
      for (const c of Array.from(hand.children)) {
        if (!(c instanceof HTMLButtonElement)) continue;
        c.disabled = !idle;
        c.classList.toggle('roll', roll && !m.canTag);
      }
      if (pausing) setMode('pause', 'Wait for it...', 'Tap to land the punchline', '');
      else if (m.canTag) setMode(m.inPocket ? 'tag!' : 'tag', m.inPocket ? 'Tag it now' : m.falling && m.level / m.peak < POCKET_TOP ? 'Add a tag' : 'Let them laugh', '', m.inPocket ? 'go' : '');
      else if (idle && m.canLeave) setMode('leave', "That's my time", 'End on this laugh', m.level > 0.2 ? 'go' : '');
      else if (idle) setMode('pick', m.bits.length ? 'Next joke' : 'Pick your opener', '', 'wait');
      else setMode('talk', '...', '', 'wait');
      if (m.riff && riffTimer) riffTimer.style.transform = `scaleX(${m.riff.left / (s.options.relaxed ? 6 : 3.6)})`;
      // Sitting on a riff offer while telling a joke hides it, it doesn't queue it.
      if (riffEl) riffEl.style.display = idle ? '' : 'none';
    }

    function tick(dt: number): void {
      if (!screen.isConnected) return;
      clock += dt;
      if (!frozen && !done) {
        const before = m.phase;
        for (const e of m.step(dt)) on(e);
        if (before !== m.phase && m.phase === 'idle') build();
        state.talking = m.phase === 'setup' || m.phase === 'punch';
        state.pause = m.pauseProgress;
        state.perfectFrom = m.perfectFrom;
        sound.pause(m.pauseProgress);
        if (state.talking) {
          talkClock -= dt;
          if (talkClock <= 0) {
            sound.syllable(pitch);
            talkClock = 0.13;
          }
          speechAt += dt;
        } else speechAt += dt * 4;
        const shown = Math.ceil((speechAt / speechMs) * words.length);
        words.forEach((w, i) => { w.className = i < shown ? (i === shown - 1 && m.phase === 'setup' ? 'hot' : '') : 'off'; });
        if (m.phase === 'idle' && m.level > 0 && m.falling && m.level / m.peak < 0.85 && m.canTag) tip('tag');
        refresh();
      }
      if (done) m.level *= Math.exp(-dt / 0.9);
      state.laugh = m.level;
      state.sincePunch += dt;
      lastFlash = Math.max(0, lastFlash - dt * 3);
      if (clock > badgeUntil && badgeBox.firstChild) badgeBox.replaceChildren();
      if (!frozen) {
        sound.crowd(m.level, dt);
        if (!settings.still) has.step(dt, m.level);
      }
    }

    build();
    sound.band(false);
    show(screen);
    // The screen is up before the first tip so there's something to point at.
    setTimeout(() => tip('pick'), 350);
  });
}

export function strength(peak: number): number {
  return Math.max(1, Math.min(5, Math.round(peak / 0.19)));
}

export function pips(n: number, label = 'Strength'): HTMLElement {
  return h('span.pips', { role: 'img', 'aria-label': `${label} ${n} of 5` }, ...Array.from({ length: 5 }, (_, i) => h('i', { class: i < n ? 'on' : '' })));
}

export function heatName(heat: number): string {
  return heat < 18 ? 'Freezing' : heat < 34 ? 'Cold room' : heat < 52 ? 'Listening' : heat < 72 ? 'Warm' : heat < 88 ? 'Hot' : 'On fire';
}

/** The set as an audio clip: laughter over time, one bar per slice. */
export function drawWave(ctx: CanvasRenderingContext2D, w: number, hh: number, wave: number[], seconds: number, now: number, heat: number, marks: { t: number; n: number }[] = []): void {
  ctx.fillStyle = '#251f33';
  ctx.fillRect(0, 0, w, hh);
  const span = Math.max(seconds + 6, now);
  const mid = hh / 2;
  const n = Math.floor(w / 4);
  ctx.fillStyle = 'rgba(228,49,31,.35)';
  ctx.fillRect((seconds / span) * w, 0, w, hh);
  for (let i = 0; i < n; i++) {
    const a = (i / n) * span * 10;
    const b = ((i + 1) / n) * span * 10;
    let v = 0;
    for (let k = Math.floor(a); k < b && k < wave.length; k++) v = Math.max(v, wave[k]);
    const heard = a / 10 < now;
    const jag = 0.72 + 0.28 * Math.abs(Math.sin(i * 12.9898));
    const y = Math.max(1.5, Math.min(1, v / 1.45) * mid * 0.92 * jag);
    ctx.fillStyle = heard ? (v > 0.9 ? YELLOW : v > 0.04 ? (heat < 30 ? '#8fa8f5' : '#ff6a4a') : '#6c6385') : '#3a3350';
    ctx.fillRect((i / n) * w + 0.5, mid - y, 3, y * 2);
  }
  if (now < span) {
    ctx.fillStyle = heatInks(100).accent;
    ctx.fillRect((now / span) * w, 0, 2, hh);
  }
  ctx.font = '11px "Dela Gothic One", sans-serif';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'top';
  for (const k of marks) {
    ctx.fillStyle = YELLOW;
    ctx.fillText(String(k.n), Math.max(3, (k.t / span) * w + 3), 6);
    ctx.fillRect((k.t / span) * w, 0, 1.5, hh);
  }
}
