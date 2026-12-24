import type { Topic } from '../game/types';

const S = 'fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"';
const wrap = (d: string) => `<svg viewBox="0 0 24 24" ${S}>${d}</svg>`;

export const TOPIC: Record<Topic, { name: string; color: string; ink: string; icon: string }> = {
  dating: { name: 'Dating', color: '#ff7fb2', ink: '#17131f', icon: wrap('<path d="M12 20C4 14 3 10 4.500 7 6.500 4 10.500 4.500 12 8c1.500-3.500 5.500-4 7.500-1C21 10 20 14 12 20Z"/>') },
  money: { name: 'Money', color: '#3fc796', ink: '#17131f', icon: wrap('<path d="M12 3v18M17 7.500C16 5.500 8 4.500 7.500 8.500 7 12.500 17 11 16.700 15.500 16.300 19.500 8 19 7 16"/>') },
  family: { name: 'Family', color: '#ffc91f', ink: '#17131f', icon: wrap('<path d="M3 12 12 4l9 8M6 10.500V20h12v-9.500M10 20v-5h4v5"/>') },
  work: { name: 'Work', color: '#6ba2ff', ink: '#17131f', icon: wrap('<path d="M3 8h18v11H3ZM9 8V5h6v3M3 13h18"/>') },
  austin: { name: 'Austin', color: '#ff8a4c', ink: '#17131f', icon: wrap('<path d="m12 3 2.700 5.900 6.300.700-4.700 4.300 1.300 6.300L12 17l-5.600 3.200 1.300-6.300L3 9.600l6.300-.700Z"/>') },
  weird: { name: 'Weird', color: '#b194ff', ink: '#17131f', icon: wrap('<path d="M2.500 12C6 6.500 18 6.500 21.500 12 18 17.500 6 17.500 2.500 12Z"/><circle cx="12" cy="12" r="2.800"/>') },
};

export const ICON = {
  gear: wrap('<circle cx="12" cy="12" r="3.200"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.600 5.600l2.200 2.200M16.200 16.200l2.200 2.200M18.400 5.600l-2.200 2.200M7.800 16.200l-2.200 2.200"/>'),
  book: wrap('<path d="M5 4h13v16H5ZM9 4v16M12 9h3"/>'),
  heart: wrap('<path fill="currentColor" d="M12 20C4 14 3 10 4.500 7 6.500 4 10.500 4.500 12 8c1.500-3.500 5.500-4 7.500-1C21 10 20 14 12 20Z"/>'),
  x: wrap('<path d="M6 6l12 12M18 6 6 18"/>'),
  back: wrap('<path d="M14 5l-7 7 7 7"/>'),
};

const I = '#17131f';
const g = (bg: string, d: string) => `<svg viewBox="0 0 120 100" preserveAspectRatio="xMidYMid slice"><rect width="120" height="100" fill="${bg}"/><g stroke="${I}" stroke-width="4" stroke-linejoin="round" stroke-linecap="round">${d}</g></svg>`;

/** Spot illustrations for the week. */
export const SPOT: Record<string, string> = {
  write: g('#ffc91f', '<path d="M22 24 60 32v54L22 78Z" fill="#fbf7ee"/><path d="M98 24 60 32v54l38-8Z" fill="#fbf7ee"/><path d="M31 40l20 4M31 51l20 4M31 62l13 3M69 44l20-4M69 55l12-2" fill="none"/><path d="m74 74 24-40 10 6-24 40-12 6Z" fill="#e4311f"/>'),
  mic: g('#3557c9', '<path d="M60 0 20 100h80Z" fill="#a9c6ff" stroke="none"/><path d="M60 46v44M40 92h40" fill="none"/><path d="m54 26 12 0 4 26H50Z" fill="#3a3648"/><circle cx="60" cy="22" r="14" fill="#fbf7ee"/><path d="M49 18h22M49 26h22M60 9v26" fill="none" stroke-width="2.500"/>'),
  job: g('#3fc796', '<path d="M14 66h92" fill="none"/><ellipse cx="60" cy="66" rx="46" ry="9" fill="#c9c6d2"/><path d="M60 24a34 34 0 0 1 34 36H26a34 34 0 0 1 34-36Z" fill="#fbf7ee"/><circle cx="60" cy="19" r="6" fill="#ffc91f"/><path d="M38 52c2-10 8-15 16-17" fill="none"/><path d="m56 75 4 25" fill="none"/>'),
  punchup: g('#ff7fb2', '<path d="M14 18h52v34H40L28 64V52H14Z" fill="#fbf7ee"/><path d="M106 40H60v32h26l10 14V72h10Z" fill="#e4311f"/><path d="M25 30h30M25 40h18M71 52h24M71 61h14" fill="none"/>'),
  bar: g('#e4311f', '<path d="M34 28h44v56H34Z" fill="#ffc91f"/><path d="M78 40h16v28H78" fill="none" stroke-width="7"/><path d="M30 30c-4-14 12-18 16-10 6-12 20-10 22 0 14-4 18 10 10 14H34Z" fill="#fbf7ee"/><path d="M46 46v28M56 46v28M66 46v28" fill="none"/>'),
  rest: g('#6b45c9', '<circle cx="92" cy="22" r="12" fill="#ffc91f"/><path d="M12 40v48M12 74h96v14" fill="none"/><path d="M12 58h96v18H12Z" fill="#6ba2ff"/><path d="M18 46h28v14H18Z" fill="#fbf7ee"/><path d="M44 60c4-20 44-20 62 0Z" fill="#ff8a4c"/><path d="M56 16h12L56 30h12M72 34h8l-8 9h8" fill="none"/>'),
  story: g('#ff8a4c', '<path d="M0 78h120v22H0Z" fill="#17131f"/><path d="M12 66 22 40h46l12 26Z" fill="#fbf7ee"/><path d="M8 64h100v18H8Z" fill="#3557c9"/><circle cx="30" cy="84" r="9" fill="#fbf7ee"/><circle cx="86" cy="84" r="9" fill="#fbf7ee"/><path d="M90 10c12-6 22 8 8 15-4 2-5 4-5 7M93 42v1" fill="none" stroke-width="7"/>'),
  pawn: g('#b194ff', '<path d="M22 34h76v52H22Z" fill="#fbf7ee"/><path d="M16 34h88l-8-18H24Z" fill="#e4311f"/><circle cx="60" cy="48" r="7" fill="#ffc91f"/><circle cx="48" cy="64" r="7" fill="#ffc91f"/><circle cx="72" cy="64" r="7" fill="#ffc91f"/><path d="M60 34v7" fill="none"/>'),
};
