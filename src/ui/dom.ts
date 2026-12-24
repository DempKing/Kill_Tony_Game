import { sound } from '../core/audio';

type Child = Node | string | null | undefined | false;
type Props = Record<string, unknown> & { class?: string; onclick?: (e: MouseEvent) => void };

/** Tiny element builder: h('button.primary', { onclick }, 'Go'). */
export function h(tag: string, props: Props | null = null, ...children: Child[]): HTMLElement {
  const [name, ...classes] = tag.split('.');
  const el = document.createElement(name || 'div');
  if (classes.length) el.className = classes.join(' ');
  for (const [k, v] of Object.entries(props ?? {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === 'class') el.className = `${el.className} ${v}`.trim();
    else if (k === 'style') el.setAttribute('style', String(v));
    else if (k.startsWith('on')) (el as unknown as Record<string, unknown>)[k] = v;
    else if (v === true) el.setAttribute(k, '');
    else el.setAttribute(k, String(v));
  }
  add(el, children);
  if (name === 'button') el.addEventListener('pointerdown', () => sound.unlock());
  return el;
}

export function add(el: HTMLElement, children: Child[]): HTMLElement {
  for (const c of children) if (c || c === '') el.append(c as Node | string);
  return el;
}

export function button(label: Child | Child[], onclick: () => void, cls = '', props: Props = {}): HTMLButtonElement {
  return h('button.btn', { ...props, type: 'button', class: cls, onclick: () => { sound.click(); onclick(); } }, ...(Array.isArray(label) ? label : [label])) as HTMLButtonElement;
}

/** Raw SVG that ships with the game. Never pass player text through here. */
export function svg(markup: string, cls = ''): HTMLElement {
  const s = h('span', { class: cls, 'aria-hidden': 'true' });
  s.innerHTML = markup;
  return s;
}

type Draw = (ctx: CanvasRenderingContext2D, w: number, h: number, t: number, dt: number) => void;

/** A canvas that fits its box and redraws every frame while it's on the page. */
export function camera(cls: string, label: string, draw: Draw): HTMLElement {
  const canvas = h('canvas', { role: 'img', 'aria-label': label }) as HTMLCanvasElement;
  const box = h('div', { class: `cam ${cls}` }, canvas);
  const ctx = canvas.getContext('2d')!;
  let last = performance.now();
  const start = last;
  const frame = (now: number) => {
    if (!box.isConnected) {
      if (now - start < 2000) requestAnimationFrame(frame);
      return;
    }
    requestAnimationFrame(frame);
    const w = box.clientWidth;
    const hh = box.clientHeight;
    if (w < 2 || hh < 2) return;
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(hh * dpr)) {
      canvas.width = Math.round(w * dpr);
      canvas.height = Math.round(hh * dpr);
    }
    const dt = Math.min(0.1, (now - last) / 1000);
    last = now;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.globalAlpha = 1;
    draw(ctx, w, hh, (now - start) / 1000, dt);
  };
  requestAnimationFrame(frame);
  return box;
}

let root: HTMLElement;
let leave: (() => void) | null = null;

export function mount(el: HTMLElement): void {
  root = el;
}

/** Swaps the whole screen. onLeave runs when the next one arrives. */
export function show(screen: HTMLElement, onLeave: (() => void) | null = null): void {
  leave?.();
  leave = onLeave;
  root.replaceChildren(screen);
  screen.scrollTop = 0;
  const focus = screen.querySelector<HTMLElement>('[data-focus]');
  focus?.focus({ preventScroll: true });
}

export function sheet(title: string, body: Child[], actions: HTMLElement[], onClose?: () => void): () => void {
  const before = document.activeElement as HTMLElement | null;
  const close = () => {
    d.remove();
    before?.focus?.({ preventScroll: true });
  };
  const box = h('div.sheet', { role: 'dialog', 'aria-modal': 'true', 'aria-label': title, tabindex: '-1' }, h('h2', null, title), h('div.sheet-body', null, ...body), h('div.actions', null, ...actions));
  const d = h('div.scrim', {
    onclick: (e: MouseEvent) => { if (e.target === d && onClose) { close(); onClose(); } },
    onkeydown: (e: KeyboardEvent) => {
      if (e.key === 'Escape' && onClose) { close(); onClose(); }
      if (e.key !== 'Tab') return;
      const all = [...box.querySelectorAll<HTMLElement>('button, input')].filter((x) => !x.hasAttribute('disabled'));
      if (!all.length) return;
      const first = all[0];
      const last = all[all.length - 1];
      if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus(); }
      else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus(); }
    },
  }, box);
  root.append(d);
  box.focus();
  return close;
}
