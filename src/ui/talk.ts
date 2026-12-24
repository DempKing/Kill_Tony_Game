import { DESK, type Look } from '../art/look';
import { drawDesk, type Mood } from '../art/scene';
import { sound } from '../core/audio';
import { settings, saveSettings } from '../core/save';
import { COST, Interview, type Answered } from '../game/interview';
import type { Tell } from '../game/types';
import { button, camera, h, show } from './dom';

const TELL: Record<Tell, string> = { fishing: 'is fishing for the truth', teasing: 'is teasing you', swinging: 'is taking a swing' };
const KIND = {
  honest: { name: 'Be honest', color: '#6ba2ff', cost: '+1 nerve' },
  joke: { name: 'Joke', color: '#ffc91f', cost: '1 nerve' },
  roast: { name: 'Roast back', color: '#ff6a4a', cost: '2 nerve' },
};

export function playInterview(iv: Interview, look: Look, name: string): Promise<Interview> {
  return new Promise((resolve) => {
    let mood: Mood = 'talk';
    let level = 0;
    let t = 0;
    let left = 1;
    let live = false;
    let asker = 1;
    let talking = 1.4;
    let syl = 0;
    let youTalk = 0;
    const limit = settings.relaxed ? 0 : 16;

    const grip = h('i');
    const gripWord = h('span', null, 'Interest');
    const gripBar = h('div.heat', null, grip, gripWord);
    const nerve = h('div.nerve');
    const timer = h('i');
    const body = h('div.talk');
    const cam = camera('', 'The panel', (ctx, w, hh, _t, dt) => {
      t += dt;
      talking -= dt;
      youTalk -= dt;
      level *= Math.exp(-dt / 1.5);
      sound.crowd(level, dt);
      if (talking > 0 || youTalk > 0) {
        syl -= dt;
        if (syl <= 0) { sound.syllable(youTalk > 0 ? 1.1 : asker === 1 ? 0.92 : 1.25); syl = 0.13; }
      }
      const seat = (i: number, id: string, label: string) => ({
        look: DESK[id], name: label,
        mood: (youTalk > 0 ? 'lean' : level > 0.2 ? 'laugh' : talking > 0 && i === asker ? 'talk' : mood === 'talk' ? 'watch' : mood) as Mood,
      });
      const you = { look, name, mood: (youTalk > 0 ? 'talk' : level > 0.5 ? 'laugh' : 'watch') as Mood };
      const seats = [seat(0, iv.guest.id, iv.guest.name), seat(1, 'tony', 'Tony'), ...(w > 520 ? [seat(2, 'redban', 'Redban')] : []), you];
      drawDesk(ctx, w, hh, seats, t, iv.grip, level, talking > 0 ? asker : -1);
      if (live && limit) {
        left -= dt / limit;
        timer.style.transform = `scaleX(${Math.max(0, left)})`;
        if (left <= 0) pick(-1);
      }
    });
    const screen = h('div.iv', null, h('div.iv-bar', null, gripBar, nerve), cam, body);

    function meters(): void {
      grip.style.setProperty('--v', `${iv.grip}%`);
      gripWord.textContent = iv.grip < 30 ? 'Tony is drifting' : iv.grip < 55 ? 'Tony is curious' : iv.grip < 78 ? 'Tony is into this' : 'Tony is obsessed';
      nerve.setAttribute('aria-label', `${iv.nerve} nerve`);
      nerve.replaceChildren(...Array.from({ length: 5 }, (_, i) => h('i', { class: i < iv.nerve ? 'on' : '' })));
    }

    function ask(): void {
      asker = iv.round === 2 ? 0 : 1;
      const who = asker === 0 ? iv.guest.name : 'Tony';
      mood = iv.question.tell === 'teasing' ? 'lean' : 'watch';
      talking = Math.min(2.6, iv.question.ask.length * 0.035);
      left = 1;
      timer.style.transform = '';
      const replies = iv.question.replies.map((r, i) => {
        const k = KIND[r.kind];
        const b = button([h('span.kind', null, k.name), h('span.cost', null, k.cost), h('span.t', null, r.text)], () => pick(i), '', { disabled: !iv.canUse(r.kind), style: `--c:${k.color}` });
        b.className = 'reply';
        return b;
      });
      body.replaceChildren(
        h('div.ask', null, h('div.who', null, h('span', null, who), h('span', null, TELL[iv.question.tell])), iv.question.ask),
        ...(limit ? [h('div.timer', null, timer)] : []), ...replies);
      if (!settings.seen.includes('interview')) {
        settings.seen.push('interview');
        saveSettings();
        const el = h('div.coach', { role: 'dialog', 'aria-modal': 'true', 'aria-label': 'The interview' }, h('div', null, h('h2', null, 'The interview'),
          h('p', null, "Read what they're after. Fishing wants the truth, teasing wants a joke, and a swing wants one back."),
          h('p', null, 'Jokes and roasts cost nerve. The truth earns it back, and a good truth becomes a new joke.'),
          button('Bring it on', () => { el.remove(); live = true; }, 'primary')));
        screen.append(el);
        el.querySelector('button')?.focus();
      } else live = true;
    }

    function pick(i: number): void {
      if (!live) return;
      live = false;
      const a = iv.answer(i);
      meters();
      talking = 0;
      youTalk = a.reply ? Math.min(1.7, a.reply.text.length * 0.03) : 0;
      setTimeout(() => land(a), a.reply ? youTalk * 1000 : 200);
      body.replaceChildren(h('div.quote', null, h('div.dim.small', null, name), h('p.back', null, a.reply ? a.reply.text : '...')));
    }

    function land(a: Answered): void {
      level = a.verdict === 'hit' ? 1.25 : a.verdict === 'fine' ? 0.5 : 0.12;
      if (a.verdict === 'hit') sound.rimshot();
      if (a.verdict === 'dead') sound.cough();
      mood = a.verdict === 'miss' || a.verdict === 'dead' ? 'bored' : 'watch';
      const head = a.verdict === 'hit' ? 'Exactly what they wanted' : a.verdict === 'fine' ? 'It lands' : a.verdict === 'miss' ? 'Wrong moment for that' : 'Dead air';
      const next = button(iv.over ? 'Walk off' : 'Next question', () => {
        if (iv.over) {
          sound.quiet();
          resolve(iv);
        } else {
          iv.next();
          ask();
        }
      }, 'primary');
      body.append(
        h('div', { class: `gain ${a.verdict}` }, head),
        h('p.back', null, a.reply ? a.reply.back : 'You say nothing for so long that Redban plays a cricket.'),
        ...(a.guestLoved ? [h('p.dim', null, `${iv.guest.name} loves ${a.reply!.kind === 'honest' ? 'honesty' : a.reply!.kind === 'joke' ? 'a quick joke' : 'a good roast'}.`)] : []),
        ...(a.learned ? [h('p', null, h('b', null, 'On the record: '), a.learned.fact, '.')] : []), next);
      next.focus({ preventScroll: true });
    }

    meters();
    show(screen);
    ask();
  });
}

export { COST };
