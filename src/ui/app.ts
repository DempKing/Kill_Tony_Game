import {
  BEARDS, EXTRAS, FACES, GLASSES, HAIRS, HAIR_COLORS, PLAYER_DEFAULT, SKINS, TOPS, TOP_STYLES, randomLook, DESK, type Look,
} from '../art/look';
import { HaField, drawBucket, drawDesk, drawMoment, drawStage, type Feeling, type Mood, type ShowState } from '../art/scene';
import { INK, PAPER, YELLOW } from '../art/color';
import { drawPerson, REST, inked } from '../art/puppet';
import { sound } from '../core/audio';
import { Rng } from '../core/rng';
import { loadCareer, saveCareer, saveSettings, settings } from '../core/save';
import * as C from '../game/career';
import type { Career, DayOption, MondayPlan } from '../game/career';
import { DAY_JOBS } from '../content/events';
import { GEARS } from '../content/gear';
import { HEADLINES } from '../content/people';
import { JOKES, joke } from '../content/jokes';
import { Interview } from '../game/interview';
import type { Bit, MinuteResult } from '../game/minute';
import type { OwnedJoke } from '../game/types';
import { add, button, camera, h, sheet, show, svg } from './dom';
import { ICON, SPOT, TOPIC } from './icons';
import { drawWave, pips, playSet, strength } from './show';
import { playInterview } from './talk';

const seedNow = () => (Date.now() ^ Math.floor(Math.random() * 2 ** 31)) | 0;
const DAY_NAMES = ['Tuesday', 'Thursday', 'Saturday'];

// --- Title ------------------------------------------------------------------------

export function titleScreen(): void {
  sound.band(true);
  const has = new HaField();
  const saved = loadCareer();
  const r = new Rng(seedNow());
  const state: ShowState = {
    venue: 'kt', t: 0, heat: 78, laugh: 0, talking: false, pause: 0, perfectFrom: 0.84, comic: saved?.look ?? randomLook(r), sincePunch: 9, sad: 0, still: settings.still, noSign: true,
  };
  let laugh = 0;
  const cam = camera('', 'A comic on the Kill Tony stage', (ctx, w, hh, t, dt) => {
    state.t = t;
    const cycle = t % 6;
    state.talking = cycle < 2.6;
    if (cycle >= 2.8 && cycle - dt < 2.8) { laugh = 1.15; state.sincePunch = 0; }
    laugh *= Math.exp(-dt / 1.5);
    state.sincePunch += dt;
    state.laugh = laugh;
    if (!settings.still) has.step(dt, laugh * 0.6);
    drawStage(ctx, w, hh, state, has);
  });
  const live = saved && saved.phase !== 'over';
  const begin = () => {
    if (!live) return createScreen();
    const close = sheet('Start over?', [h('p', null, `${saved.name} is on week ${saved.week} of ${C.MONDAYS}. A new career replaces that one.`)], [
      button('Start a new career', () => { close(); createScreen(); }, 'primary'),
      button(`Keep ${saved.name}`, () => close()),
    ], () => undefined);
  };
  show(h('div.title', null, cam, h('h1.logo', null, 'KILL TONY', h('small', null, 'THE GAME')), h('div.title-menu', null,
    live ? button(`Continue as ${saved.name}`, () => resume(saved), 'primary') : null,
    button('New career', begin, live ? '' : 'primary'),
    button('One quick minute', () => void quickMinute()),
    button('Settings', () => settingsSheet(), 'quiet'),
    h('p.legal', null, 'A fan-made parody. All jokes, guests and dialogue are fictional.'))));
}

export function settingsSheet(): void {
  const slider = (label: string, key: 'music' | 'sound') => {
    const input = h('input', { type: 'range', min: 0, max: 1, step: 0.05, 'aria-label': label, value: settings[key] }) as HTMLInputElement;
    input.oninput = () => { settings[key] = Number(input.value); sound.volume(); saveSettings(); };
    return h('label.setting', null, h('b', null, label), input);
  };
  const toggle = (label: string, text: string, key: 'relaxed' | 'still') => {
    const input = h('input', { type: 'checkbox', checked: settings[key] }) as HTMLInputElement;
    input.onchange = () => { settings[key] = input.checked; saveSettings(); document.body.classList.toggle('still', settings.still); };
    return h('label.setting', null, h('b', null, label), input, h('p.dim.small', null, text));
  };
  const close = sheet('Settings', [
    slider('Sound', 'sound'), slider('Music', 'music'),
    toggle('Relaxed timing', 'Longer pauses, a wider gold ring, and no timer in the interview.', 'relaxed'),
    toggle('Less motion', 'No flashes, spinning rays or flying HAs.', 'still'),
    button('Show the tips again', () => { settings.seen = []; saveSettings(); close(); }, ''),
  ], [button('Done', () => close(), 'primary')], () => undefined);
}

async function quickMinute(): Promise<void> {
  const r = new Rng(seedNow());
  const callbacks = JOKES.filter((j) => j.callback);
  const set: OwnedJoke[] = [...r.sample(JOKES.filter((j) => !j.callback && j.power >= 6), 5), r.pick(callbacks)].map((j) => ({ id: j.id, level: 2, heard: 0 }));
  const look = loadCareer()?.look ?? randomLook(r);
  const res = await playSet({
    venue: 'kt', look, guest: C.guestOf({ guest: r.pick(['marlene', 'dooley', 'priya', 'cass', 'skip', 'nadia']) } as Career),
    options: { set, seconds: 60, heat: 36, loves: null, hates: null, seed: r.int(2 ** 31), par: 46, relaxed: settings.relaxed },
  });
  const best = res.score > settings.bestMinute;
  if (best) { settings.bestMinute = res.score; saveSettings(); }
  sound.band(true);
  show(h('div.screen', null, ...setSummary(res, 60), h('p', null, best ? 'Your best quick minute yet.' : `Your best is ${settings.bestMinute}.`), h('div.grow'),
    h('div.foot', null, button('Title', titleScreen), button('Go again', () => void quickMinute(), 'primary', { 'data-focus': true }))));
}

// --- New comic ------------------------------------------------------------------------

function createScreen(): void {
  let look: Look = { ...PLAYER_DEFAULT };
  let type = C.ARCHETYPES[0].id;
  const cam = camera('', 'Your comic', (ctx, w, hh, t) => {
    ctx.fillStyle = '#d42c1e';
    ctx.fillRect(0, 0, w, hh);
    ctx.fillStyle = '#ff6a1a';
    for (let i = 0; i < 14; i++) {
      const a = (i / 14) * Math.PI * 2 + (settings.still ? 0 : t * 0.1);
      ctx.beginPath();
      ctx.moveTo(w / 2, hh * 0.55);
      ctx.arc(w / 2, hh * 0.55, w, a, a + 0.22);
      ctx.fill();
    }
    ctx.save();
    const u = hh / 440;
    ctx.translate(w / 2, hh * 0.66);
    ctx.scale(u, u);
    drawPerson(ctx, look, { ...REST, smile: 0.7, brow: 0.4, lookX: Math.sin(t * 0.8) * 0.6, tilt: Math.sin(t * 1.4) * 0.04, mic: 'right', right: [70, 6], left: [-170, 40 + Math.sin(t * 2) * 14], lids: Math.sin(t * 1.7) > 0.985 ? 1 : 0.05 }, t);
    ctx.restore();
  });
  const name = h('input', { type: 'text', maxlength: 18, placeholder: 'Your stage name', 'aria-label': 'Stage name', autocomplete: 'off', spellcheck: 'false' }) as HTMLInputElement;

  const swatches = (label: string, list: string[], key: 'skin' | 'hairColor' | 'top') => {
    const box = h('div.swatches', { role: 'group', 'aria-label': label });
    const paint = () => box.replaceChildren(...list.map((c, i) => {
      const b = h('button.swatch', { type: 'button', style: `background:${c}`, 'aria-label': `${label} ${i + 1}`, 'aria-pressed': String(look[key] === c) });
      b.onclick = () => { look = { ...look, [key]: c, ...(key === 'hairColor' ? { brow: c === '#d9d3cc' ? '#8d8780' : c } : {}) }; paint(); };
      return b;
    }));
    paint();
    return h('div', null, h('p.small.dim', null, label), box);
  };
  const stepper = <K extends keyof Look>(label: string, list: Look[K][], key: K) => {
    const v = h('span.v');
    const write = () => { v.textContent = key === 'nose' ? `Nose ${Number(look[key]) + 1}` : look[key] === 'none' ? `No ${label.toLowerCase()}` : key === 'extra' || key === 'topStyle' || key === 'beard' ? String(look[key]) : `${look[key]} ${label.toLowerCase()}`; };
    const move = (d: number) => { look = { ...look, [key]: list[(list.indexOf(look[key]) + d + list.length) % list.length] }; write(); };
    write();
    refreshers.push(write);
    const prev = h('button', { type: 'button', 'aria-label': `Previous ${label.toLowerCase()}` }, svg(ICON.back));
    const next = h('button', { type: 'button', 'aria-label': `Next ${label.toLowerCase()}`, style: 'transform:scaleX(-1)' }, svg(ICON.back));
    prev.onclick = () => move(-1);
    next.onclick = () => move(1);
    return h('div.step', null, prev, v, next);
  };
  const refreshers: (() => void)[] = [];
  const parts = h('div.creator');
  const paintParts = () => {
    refreshers.length = 0;
    parts.replaceChildren(
      h('div.steps', null, stepper('Hair', HAIRS, 'hair'), stepper('Face', FACES, 'face'), stepper('Nose', [0, 1, 2], 'nose'), stepper('Beard', BEARDS, 'beard'),
        stepper('Glasses', GLASSES, 'glasses'), stepper('Extras', EXTRAS, 'extra'), stepper('Top', TOP_STYLES, 'topStyle'),
        button('Surprise me', () => { look = randomLook(new Rng(seedNow())); paintParts(); })),
      swatches('Skin', SKINS, 'skin'), swatches('Hair color', HAIR_COLORS, 'hairColor'), swatches('Top color', TOPS, 'top'));
  };
  paintParts();
  const types = h('div.types', { role: 'group', 'aria-label': 'What kind of comic' });
  const paintTypes = () => types.replaceChildren(...C.ARCHETYPES.map((a) => {
    const b = h('button.pick', { type: 'button', 'aria-pressed': String(a.id === type) }, h('b', null, a.name), h('span.small', null, a.text), h('span.perk', null, a.perk));
    b.onclick = () => { type = a.id; sound.click(); paintTypes(); };
    return b;
  }));
  paintTypes();
  const go = () => {
    const c = C.newCareer(name.value || 'No Name', look, type, seedNow());
    saveCareer(c);
    mondayScreen(c);
  };
  show(h('div.screen', null, h('div.creator', null, cam, name), h('h2', null, 'What kind of comic are you?'), types, h('h2', null, 'Your look'), parts,
    h('div.foot', null, button('Back', titleScreen), button('Get in line', go, 'primary'))));
}

export function resume(c: Career): void {
  if (c.book) void openBook(c);
  else if (c.phase === 'over') endScreen(c);
  else if (c.phase === 'days') weekScreen(c);
  else mondayScreen(c);
}

async function openBook(c: Career): Promise<void> {
  const { offers, picks } = c.book!;
  await chooseJokes(c, offers, picks, picks > 1 ? 'Keep two' : 'Keep one', 'Somebody already wrote in this joke book.');
  c.book = null;
  saveCareer(c);
  resume(c);
}

// --- The week -----------------------------------------------------------------------------

function header(c: Career, title: string, sub = ''): HTMLElement[] {
  return [
    h('div.row.between', null, button(svg(ICON.back), titleScreen, 'icon quiet', { 'aria-label': 'Title screen' }), h('span.small.dim', null, C.RANKS[c.rank]), h('span.cash', null, `$${c.cash}`)),
    track(c), h('div', null, h('h1', null, title), sub ? h('p.dim', null, sub) : null),
  ];
}

function track(c: Career): HTMLElement {
  return h('div.track', { role: 'img', 'aria-label': `Week ${c.week} of ${C.MONDAYS}` }, ...Array.from({ length: C.MONDAYS }, (_, i) => {
    const log = c.log.find((l) => l.week === i + 1);
    const cls = log ? (log.place === 'mic' ? 'mic' : 'done') : i + 1 === c.week ? 'now' : '';
    return h('i', { class: cls, title: `Week ${i + 1}` }, log ? String(log.total) : String(i + 1));
  }));
}

function dayText(c: Career, o: DayOption): [string, string, string] {
  switch (o.kind) {
    case 'write': return ['Write all day', 'Coffee, a pen and a bad mood.', 'Pick 1 of 3 new jokes'];
    case 'mic': return ['Hit an open mic', 'Thirty-five seconds at the Rusty Spur.', 'Sharpens your two best bits'];
    case 'job': { const j = DAY_JOBS[Number(o.ref)] ?? DAY_JOBS[0]; return [j[0], 'Honest work, technically.', `+$${j[2]}`]; }
    case 'punchup': return ['Punch-up session', 'A friend with opinions and a whiteboard.', 'Sharpen a joke you choose'];
    case 'bar': return ['Drink at the Mothership', `${C.guestOf(c).name} is in the corner booth.`, 'A warmer room and interview'];
    case 'rest': return ['Do nothing', 'Horizontal. Phone in another room.', '+1 nerve on Monday'];
    case 'pawn': return ['Pawn shop on Sixth', 'Everything here belonged to a comic.', 'Buy gear'];
    case 'story': return [C.storyOf(o).title, 'You did not plan for this.', 'Could be anything'];
  }
}

function weekScreen(c: Career): void {
  saveCareer(c);
  sound.band(true);
  const days = h('div.days', null, ...c.options.map((o) => {
    const [t, text, gets] = dayText(c, o);
    const b = h('button.day', { type: 'button' }, svg(SPOT[o.kind], 'art'), h('span.txt', null, h('h3', null, t), h('span.small', null, text), h('span.gets', null, gets)));
    b.onclick = () => { sound.paper(); void doDay(c, o); };
    return b;
  }));
  const g = C.guestOf(c);
  show(h('div.screen', null, ...header(c, `${DAY_NAMES[c.day]}. What are you doing?`, `${C.DAYS - c.day === 1 ? 'Last day' : `${C.DAYS - c.day} days left`} before Monday.`), days,
    h('p.small.dim', null, `On Monday: ${g.name} is on the panel. The crowd likes ${TOPIC[c.crowd.loves].name.toLowerCase()} jokes and is sick of ${TOPIC[c.crowd.hates].name.toLowerCase()} jokes.`),
    h('div.grow'), h('div.foot', null, button([svg(ICON.book, ''), 'Your notebook'], () => notebook(c)))));
}

function moment(c: Career, feeling: Feeling, a = '#d42c1e', b = '#ff6a1a'): HTMLElement {
  return camera('moment', c.name, (ctx, w, hh, t) => drawMoment(ctx, w, hh, c.look, feeling, a, b, t, settings.still));
}

function doneDay(c: Career, title: string, text: string, notes: string[], feeling: Feeling = 'proud'): void {
  C.endDay(c);
  saveCareer(c);
  show(h('div.screen', null, moment(c, feeling), h('h1', null, title), h('p', null, text), h('div.gets-list', null, ...notes.map((n) => h('div.get', null, h('b', null, n)))), h('div.grow'),
    h('div.foot', null, button(c.phase === 'monday' ? "It's Monday" : 'Next day', () => resume(c), 'primary', { 'data-focus': true }))));
}

async function doDay(c: Career, o: DayOption): Promise<void> {
  const finish = (title: string, text: string, notes: string[], feeling?: Feeling) => doneDay(c, title, text, notes, feeling);
  switch (o.kind) {
    case 'write': {
      const got = await chooseJokes(c, C.offerJokes(c, 3), 1, 'Which one do you keep?', 'The other two go back wherever jokes come from.');
      return finish('New page', got.length ? 'You read it out loud to the fridge. The fridge hummed.' : 'You crossed everything out.', got.map((id) => `"${joke(id).title}" is in your notebook`));
    }
    case 'mic': {
      const set = await setList(c, C.MIC_SIZE, 'The Rusty Spur', 'Bring what needs work. The two bits that hit hardest get sharper.', 'Sign the sheet');
      const res = await playSet({ venue: 'mic', look: c.look, guest: null, options: C.minuteFor(c, 'mic', set, null, settings.relaxed) });
      const out = C.finishMic(c, res);
      return finish(`${res.score} at the Rusty Spur`, res.score > 65 ? 'The bartender put her phone down for you.' : res.score > 35 ? 'Some of that is a real set.' : 'Good place to do that. Bad thing to do.',
        [...out.sharper.map((id) => `"${joke(id).title}" got sharper`), `+$${out.cash} in the tip jar`]);
    }
    case 'job': {
      const j = DAY_JOBS[Number(o.ref)] ?? DAY_JOBS[0];
      return finish(j[0], j[1], C.applyOutcome(c, { text: '', cash: j[2] }).notes, 'tired');
    }
    case 'punchup': {
      const id = await chooseSharpen(c);
      if (id) C.sharpen(c, id);
      return finish('Punched up', 'You argued for an hour about the word "the." It mattered.', id ? [`"${joke(id).title}" got sharper`] : []);
    }
    case 'bar': {
      c.favor = 10;
      c.buzz = Math.min(30, c.buzz + 6);
      return finish('One drink', `${C.guestOf(c).name} tells you a story you can never repeat, then remembers your name.`, ["Monday's room starts warmer (+6)", 'The interview starts warmer (+10)']);
    }
    case 'rest':
      return finish('Nothing', 'You slept until the sun moved. Your shoulders came down from your ears.', C.applyOutcome(c, { text: '', nerve: 1 }).notes, 'tired');
    case 'pawn':
      return pawnShop(c);
    case 'story': {
      const s = C.storyOf(o);
      c.usedStories.push(s.id);
      const pick = await new Promise<number>((res) => {
        show(h('div.screen', null, moment(c, 'shock', '#3557c9', '#5a7cf0'), h('h1', null, s.title), h('p', null, s.text), h('div.grow'),
          h('div.actions', null, ...s.choices.map(([label], i) => button(label, () => res(i))))));
      });
      const out = s.choices[pick][1];
      const r = C.applyOutcome(c, out);
      if (r.offers.length) {
        const got = await chooseJokes(c, r.offers, 1, out.text, 'Something here is a joke.');
        r.notes.push(...got.map((id) => `"${joke(id).title}" is in your notebook`));
      }
      return finish(s.title, out.text, r.notes, 'shrug');
    }
  }
}

function pawnShop(c: Career): void {
  const stock = C.pawnStock(c);
  const bought: string[] = [];
  const paint = () => {
    show(h('div.screen', null, h('div.row.between', null, h('h1', null, 'Pawn shop'), h('span.cash', null, `$${c.cash}`)), h('p.dim', null, '"No refunds. No questions. No, that\'s not blood."'),
      h('div.gets-list', null, ...stock.map((g) => {
        const has = c.gear.includes(g.id);
        return h('div.get', null, h('div.row.between', null, h('h3', null, g.name), h('b', null, `$${g.cost}`)), h('p', { style: 'margin:4px 0 10px' }, g.text),
          button(has ? 'Yours now' : c.cash < g.cost ? `You need $${g.cost - c.cash} more` : 'Buy it', () => { if (C.buyGear(c, g.id)) { bought.push(g.name); saveCareer(c); paint(); } }, has ? '' : 'primary', { disabled: has || c.cash < g.cost }));
      })), h('div.grow'), h('div.foot', null, button('Leave the shop', () => doneDay(c, bought.length ? 'Better equipped' : 'Just looking', bought.length ? 'It smells like someone else\'s career.' : 'You touched a trumpet and left.', bought.map((b) => `You own: ${b}`)), 'primary'))));
  };
  paint();
}

// --- Jokes -----------------------------------------------------------------------------------

function jokeCard(c: Career, own: OwnedJoke, tag = 'div', forShow = true): HTMLElement {
  const d = joke(own.id);
  const t = TOPIC[d.topic];
  const loves = forShow && c.crowd.loves === d.topic;
  const hates = forShow && c.crowd.hates === d.topic;
  return h(`${tag}.joke`, { style: `--c:${t.color}`, ...(tag === 'button' ? { type: 'button' } : {}) },
    h('h3', null, d.title), pips(strength((d.power + (own.level - 1) * 1.1) / 9.4), 'Strength'),
    h('span.text', null, d.setup, h('b', null, d.punch.replace('{cb}', '(your best joke of the night)'))),
    h('span.meta', { style: 'grid-column:1/-1' }, h('span.topic', null, svg(t.icon), t.name),
      d.callback ? h('span', null, 'Callback: save it for last') : null,
      own.level > 1 ? h('span.good', null, own.level === 3 ? 'Razor sharp' : 'Sharpened') : null,
      h('span', null, `${d.tags.slice(0, own.level >= 3 ? 2 : 1).length} tag${own.level >= 3 && d.tags.length > 1 ? 's' : ''}`),
      loves ? h('span.good', null, 'They love these') : hates ? h('span.bad', null, "They're sick of these") : null,
      forShow && own.heard > 1 ? h('span.bad', null, 'Told last week') : forShow && own.heard === 1 ? h('span.bad', null, 'Told recently') : null));
}

function chooseJokes(c: Career, offers: string[], picks: number, title: string, text: string): Promise<string[]> {
  return new Promise((resolve) => {
    if (!offers.length) return resolve([]);
    const chosen: string[] = [];
    const n = Math.min(picks, offers.length);
    const go = button('Keep it', () => {
      chosen.forEach((id) => C.addJoke(c, id));
      saveCareer(c);
      resolve(chosen);
    }, 'primary');
    const cards = offers.map((id) => {
      const b = jokeCard(c, { id, level: 1, heard: 0 }, 'button', false);
      b.onclick = () => {
        sound.paper();
        const at = chosen.indexOf(id);
        if (at >= 0) chosen.splice(at, 1);
        else {
          if (chosen.length >= n) chosen.shift();
          chosen.push(id);
        }
        paint();
      };
      return b;
    });
    const paint = () => {
      cards.forEach((b, i) => { const at = chosen.indexOf(offers[i]); b.setAttribute('aria-pressed', String(at >= 0)); b.dataset.n = '✓'; });
      go.disabled = chosen.length < n;
      go.textContent = n > 1 ? (chosen.length < n ? `Pick ${n - chosen.length} more` : 'Keep both') : 'Keep it';
    };
    paint();
    show(h('div.screen', null, h('h1', null, title), h('p.dim', null, text), h('div.jokes', null, ...cards), h('div.grow'), h('div.foot', null, go)));
  });
}

function chooseSharpen(c: Career): Promise<string | null> {
  return new Promise((resolve) => {
    const can = C.jokeList(c).filter((j) => j.own.level < 3).sort((a, b) => b.def.power - a.def.power);
    if (!can.length) return resolve(null);
    show(h('div.screen', null, h('h1', null, 'Which joke needs work?'), h('p.dim', null, 'Sharper jokes hit harder. Sharpen one twice and it gets a second tag.'),
      h('div.jokes', null, ...can.map((j) => {
        const b = jokeCard(c, j.own, 'button');
        b.onclick = () => { sound.paper(); resolve(j.own.id); };
        return b;
      }))));
  });
}

function notebook(c: Career): void {
  const list = C.jokeList(c).sort((a, b) => b.def.power + b.own.level - a.def.power - a.own.level);
  const gear = C.gearList(c);
  show(h('div.screen', null, h('h1', null, 'Your notebook'), h('p.dim', null, `${list.length} jokes`),
    h('div.jokes', null, ...list.map((j) => jokeCard(c, j.own))),
    h('h2', null, 'Gear'), gear.length ? h('div.gets-list', null, ...gear.map((g) => h('div.quote', null, h('b', null, g.name), h('p.small.dim', null, g.text)))) : h('p.dim', null, 'Just your phone and a pen from a bank.'),
    c.facts.length ? h('h2', null, 'On the record') : null, c.facts.length ? h('div.facts', null, ...c.facts.map((f) => h('span.fact', null, f))) : null,
    h('div.foot', null, button('Close', () => resume(c), 'primary'))));
}

/** Choose what to bring. Order matters: the first three are your opening hand. */
function setList(c: Career, size: number, title: string, text: string, go: string): Promise<string[]> {
  return new Promise((resolve) => {
    let set = C.bestSet(c, size);
    const all = C.jokeList(c);
    const order = new Map(set.map((id, i) => [id, i]));
    all.sort((a, b) => (order.get(a.def.id) ?? 99) - (order.get(b.def.id) ?? 99) || b.def.power - a.def.power);
    const need = Math.min(size, all.length);
    const start = button(go, () => { c.set = set; saveCareer(c); resolve(set); }, 'primary');
    const cards = all.map((j) => {
      const b = jokeCard(c, j.own, 'button');
      b.onclick = () => {
        sound.click();
        if (set.includes(j.def.id)) set = set.filter((x) => x !== j.def.id);
        else if (set.length < size) set = [...set, j.def.id];
        else set = [...set.slice(0, -1), j.def.id];
        paint();
      };
      return b;
    });
    const paint = () => {
      cards.forEach((b, i) => { const at = set.indexOf(all[i].def.id); b.setAttribute('aria-pressed', String(at >= 0)); b.dataset.n = String(at + 1); });
      start.disabled = set.length < need;
      start.textContent = set.length < need ? `Pick ${need - set.length} more` : go;
    };
    paint();
    show(h('div.screen', null, h('h1', null, title), h('p.dim', null, text), h('div.jokes', null, ...cards), h('div.grow'), h('div.foot', null, start)));
  });
}

// --- Monday ------------------------------------------------------------------------------------

function mondayScreen(c: Career): void {
  void runMonday(c);
}

async function runMonday(c: Career): Promise<void> {
  saveCareer(c);
  sound.band(true);
  const g = C.guestOf(c);
  const arena = c.rank >= 3 && c.week >= C.MONDAYS;
  const intro = c.week === 1 ? 'Your first Monday. Six jokes, one minute, and a bucket full of other people\'s names.' : `${g.name} is on the panel. The crowd likes ${TOPIC[c.crowd.loves].name.toLowerCase()} and is sick of ${TOPIC[c.crowd.hates].name.toLowerCase()}.`;
  const set = await setList(c, C.SET_SIZE, arena ? 'The arena' : c.week === 1 ? 'Pick your minute' : `Monday, week ${c.week}`, `${intro} The first three are your opening hand.`, arena ? 'Walk to the stage' : c.rank >= 3 ? 'Head backstage' : 'Drop your name in');
  const plan = C.planMonday(c);
  await bucketScene(c, plan);
  if (!plan.pulled) {
    const res = await playSet({ venue: 'mic', look: c.look, guest: null, options: C.minuteFor(c, 'mic', set.slice(0, C.MIC_SIZE), null, settings.relaxed) });
    const out = C.finishMissedMonday(c, res);
    const week = c.week;
    C.startWeek(c);
    saveCareer(c);
    sound.band(true);
    show(h('div.screen', null, ...setSummary(res, 35), h('div.gets-list', null, ...out.sharper.map((id) => h('div.get', null, h('b', null, `"${joke(id).title}" got sharper`))), h('div.get', null, h('b', null, `+$${out.cash} in the tip jar`)),
      h('div.get.gold', null, h('b', null, 'Your name goes back in with a fold in it'), h('p', null, `You'll get pulled in week ${week + 1}.`))), h('div.grow'),
      h('div.foot', null, button('Go home', () => resume(c), 'primary'))));
    return;
  }
  const place = plan.arena ? 'arena' : 'kt';
  const res = await playSet({ venue: place, look: c.look, guest: g, options: C.minuteFor(c, place, set, plan.before[plan.before.length - 1], settings.relaxed) });
  await new Promise<void>((next) => {
    const lines = res.score >= 55 ? g.good : g.bad;
    show(h('div.screen', null, ...setSummary(res, 60), h('div.quote', null, h('b', null, g.name), h('p', null, lines[c.week % lines.length])), h('div.grow'),
      h('div.foot', null, button('Face the desk', () => next(), 'primary', { 'data-focus': true }))));
  });
  const iv = await playInterview(new Interview(res.score, res.nerve, g, c.facts, c.seed ^ (c.week * 7919), c.favor + (c.type === 'sharer' ? 8 : 0)), c.look, c.name);
  const rw = C.finishKillTony(c, plan, res, iv.score, iv.learned.map((t) => ({ fact: t.fact, joke: t.joke })));
  const rank = C.RANKS[c.rank];
  const line = headline(rw.total, c.week);
  // Moving on before the rewards screen means a reload can't replay a finished show.
  C.startWeek(c);
  saveCareer(c);
  sound.stamp();
  sound.band(true);
  await new Promise<void>((next) => {
    show(h('div.screen', null, h('div.score', null, h('div', { class: `stamp ${tier(rw.total)}` }, String(rw.total)),
      h('div', null, h('h1', null, rw.rankUp ? rank : line), h('p.dim', null, `Set ${res.score}, interview ${iv.score}`))),
      h('div.gets-list', null, ...rw.lines.map((l) => h('div', { class: `get ${['ticket', 'regular', 'arena', 'bigbook'].includes(l.icon) ? 'gold' : ''}` }, h('h3', null, l.title), h('p', null, l.text)))), h('div.grow'),
      h('div.foot', null, button(rw.picks ? 'Open the joke book' : 'Head out', () => next(), 'primary', { 'data-focus': true }))));
  });
  resume(c);
}

function tier(n: number): string {
  return n >= 65 ? 'great' : n < 38 ? 'bad' : '';
}

function headline(n: number, k: number): string {
  const list = HEADLINES[n >= 65 ? 'great' : n < 38 ? 'bad' : 'ok'];
  return list[k % list.length];
}

const GRADE: Record<Bit['grade'], string> = { perfect: 'Perfect pause', good: 'Good pause', rushed: 'Rushed', broke: 'Lost them', riff: 'Crowd work' };

function setSummary(res: MinuteResult, seconds: number): HTMLElement[] {
  sound.stamp();
  const marks = res.bits.map((b, i) => ({ t: b.start, n: i + 1 }));
  const wave = camera('wavebox', 'Your laughter over the set, with each joke marked', (ctx, w, hh) => drawWave(ctx, w, hh, res.wave, seconds, res.length, 60, marks));
  const notes = [res.bear ? 'The bear got you.' : '', res.closer ? 'You closed on a real laugh.' : '', res.bits.length === 0 ? 'You did not tell a joke. Bold.' : ''].filter(Boolean).join(' ');
  return [
    h('div.score', null, h('div', { class: `stamp ${tier(res.score)}` }, String(res.score)), h('div', null, h('h1', null, headline(res.score, res.bits.length)), h('p.dim', null, `${res.laughSeconds} seconds of laughter. ${notes}`))),
    wave,
    h('ol.bits', null, ...res.bits.map((b, i) => h('li', null, h('span.n', null, String(i + 1)), h('span', null, b.title, b.tags ? h('span.dim', null, b.tags > 1 ? ' + 2 tags' : ' + tag') : null), h('span.g', { style: `color:${b.grade === 'perfect' ? 'var(--yellow)' : b.grade === 'broke' || b.grade === 'rushed' ? '#8fa8f5' : 'inherit'}` }, GRADE[b.grade])))),
  ];
}

/** Tony pulls names. Yours might be one of them. */
function bucketScene(c: Career, plan: MondayPlan): Promise<void> {
  return new Promise((resolve) => {
    type Beat = { slip: string | null; text: string; sub?: string; mood: Mood; laugh: number; next: string };
    const beats: Beat[] = [];
    if (plan.regular) {
      beats.push({ slip: null, text: plan.arena ? 'Fifteen thousand people. Your name is on the outside of the building.' : `"You know them, you love them. One of our regulars."`, sub: plan.arena ? 'Tony looks at you from across the stage and laughs.' : undefined, mood: 'talk', laugh: 0.5, next: 'Walk out' });
    } else {
      beats.push({ slip: null, text: `${plan.slips} names in the bucket tonight.`, sub: c.rank === 2 ? 'Your golden ticket gets you up for sure.' : undefined, mood: 'talk', laugh: 0, next: 'Pull a name' });
      for (const b of plan.before) beats.push({ slip: b.name, text: `"${b.line.replace(/^"|"$/g, '')}"`, sub: b.after, mood: b.result === 0 ? 'bored' : 'laugh', laugh: [0.05, 0.6, 1.2][b.result], next: 'Next name' });
      const last = plan.before[plan.before.length - 1];
      if (plan.pulled) beats.push({ slip: c.name, text: "That's you.", sub: last.result === 2 ? 'You have to follow that. At least the room is hot.' : last.result === 0 ? 'The last one bombed. The room is cold.' : 'The room could go either way.', mood: 'lean', laugh: 0.3, next: 'Walk to the mic' });
      else beats.push({ slip: null, text: "And that's the show. You didn't get pulled.", sub: "There's a late mic at the Rusty Spur. You've got the set. Go do it for somebody.", mood: 'watch', laugh: 0, next: 'Go to the Rusty Spur' });
    }
    let i = 0;
    let at = 0;
    let level = 0;
    const text = h('p.line');
    const sub = h('p.dim');
    const next = button('', () => { i += 1; if (i >= beats.length) { sound.quiet(); resolve(); } else enter(); }, 'primary');
    const cam = camera('', 'Tony at the bucket', (ctx, w, hh, t, dt) => {
      at += dt;
      level *= Math.exp(-dt / 1.6);
      sound.crowd(level, dt);
      const b = beats[i];
      const g = C.guestOf(c);
      const mood: Mood = b.mood === 'laugh' && level < 0.2 ? 'watch' : b.mood;
      drawDesk(ctx, w, hh, [{ look: DESK[g.id], mood: mood === 'talk' ? 'watch' : mood }, { look: DESK.tony, mood }, { look: DESK.redban, mood: mood === 'talk' ? 'watch' : mood }], t, 55, level, 1);
      const u = Math.min(hh / 1250, w / 760);
      if (!plan.regular) drawBucket(ctx, w * 0.5, hh * 1.0, u, t, at < 0.35 ? 1 : 0);
      if (b.slip) {
        const k = Math.min(1, at / 0.4);
        const e = 1 - (1 - k) ** 3;
        ctx.save();
        ctx.translate(w * 0.5, hh * (0.72 - e * 0.55));
        ctx.rotate(-0.05 + (1 - e) * 0.5);
        const s = Math.min(w / 420, hh / 420) * (0.4 + e * 0.6);
        ctx.scale(s, s);
        const p = new Path2D();
        p.rect(-180, -58, 360, 116);
        inked(ctx, p, i === beats.length - 1 ? YELLOW : PAPER, { shade: 0, line: 7 });
        ctx.fillStyle = INK;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.font = '72px "Covered By Your Grace", cursive';
        const m = ctx.measureText(b.slip).width;
        ctx.scale(Math.min(1, 325 / m), Math.min(1, 325 / m));
        ctx.fillText(b.slip, 0, 6);
        ctx.restore();
      }
    });
    const enter = () => {
      const b = beats[i];
      at = 0;
      level = b.laugh;
      if (b.slip) sound.paper();
      if (b.slip === c.name && i === beats.length - 1) sound.horn();
      text.textContent = b.text;
      sub.textContent = b.sub ?? '';
      next.textContent = b.next;
    };
    show(h('div.pull', null, cam, h('div.panel', null, add(h('div', { 'aria-live': 'polite' }), [text, sub]), next)));
    enter();
    next.focus({ preventScroll: true });
  });
}

// --- The end -------------------------------------------------------------------------------------

function endScreen(c: Career): void {
  sound.band(true);
  const kt = c.log.filter((l) => l.place !== 'mic');
  const best = kt.reduce((a, b) => (b.total > a.total ? b : a), kt[0]);
  const endings: [string, string][] = [
    ['Ten Mondays', "You stood in the line, you did the minutes, and nobody can say you didn't. The bucket's still there. So are you."],
    ['You filled a joke book', 'It lives in your back pocket now. Strangers have quoted you to yourself, wrong.'],
    ['Golden ticket', "It's framed. You check that it's still there every time you leave the house."],
    ['Kill Tony regular', 'They know your walk-up music. The arena didn\'t break your way, but they\'re already asking about next year.'],
    ['Arena headliner', 'Ten weeks ago your name was on a scrap of paper. Tonight it was on the building.'],
  ];
  const [t, text] = endings[c.rank];
  const state: ShowState = { venue: c.rank === 4 ? 'arena' : 'kt', t: 0, heat: 40 + c.rank * 15, laugh: 0.6, talking: false, pause: 0, perfectFrom: 0.84, comic: c.look, sincePunch: 9, sad: 0, still: settings.still };
  const has = new HaField();
  const cam = camera('', `${c.name} on stage`, (ctx, w, hh, time, dt) => { state.t = time; if (!settings.still) has.step(dt, 0.3); drawStage(ctx, w, hh, state, has); });
  cam.style.cssText = 'height:300px;border-radius:16px';
  show(h('div.screen', null, cam, h('h1', null, t), h('p', null, text), track(c),
    best ? h('p', null, `Best night: ${best.total}, in week ${best.week}. You finished with ${c.jokes.length} jokes${c.gear.length ? ` and ${c.gear.map((g) => GEARS.get(g)?.name.toLowerCase()).slice(0, 2).join(' and ')}` : ''}.`) : null,
    c.facts.length ? h('div.facts', null, ...c.facts.map((f) => h('span.fact', null, f))) : null, h('div.grow'),
    h('div.foot', null, button('Title', titleScreen), button('New comic', createScreen, 'primary'))));
}
