import type { Rng } from '../core/rng';

/** Everything that makes one cartoon person different from another. */
export interface Look {
  skin: string;
  hair: HairStyle;
  hairColor: string;
  top: string;
  topStyle: 'tee' | 'hoodie' | 'jacket' | 'flannel' | 'suit';
  face: 'round' | 'long' | 'square' | 'pear';
  nose: 0 | 1 | 2;
  brow: string;
  beard: 'none' | 'stubble' | 'full' | 'stache';
  glasses: 'none' | 'round' | 'shades';
  extra: 'none' | 'cap' | 'headphones' | 'beanie' | 'earrings';
}

export type HairStyle = 'short' | 'slick' | 'curly' | 'long' | 'bun' | 'bald' | 'mohawk' | 'bob' | 'mullet';

export const SKINS = ['#ffd3ae', '#f2b184', '#d58f5c', '#a8683c', '#7a4527', '#54301d'];
export const HAIRS: HairStyle[] = ['short', 'curly', 'long', 'bun', 'bob', 'mullet', 'mohawk', 'slick', 'bald'];
export const HAIR_COLORS = ['#1d1720', '#4a2a1c', '#8c4a1f', '#e0a03a', '#d9d3cc', '#d23c2a', '#2f7fd6', '#e8609a'];
export const TOPS = ['#2f6fe0', '#f2b81f', '#1f9e7a', '#e8609a', '#f4f1e8', '#6b45c9', '#ef6a2c', '#24222e'];
export const TOP_STYLES: Look['topStyle'][] = ['tee', 'hoodie', 'flannel', 'jacket', 'suit'];
export const FACES: Look['face'][] = ['round', 'long', 'square', 'pear'];
export const BEARDS: Look['beard'][] = ['none', 'stubble', 'stache', 'full'];
export const GLASSES: Look['glasses'][] = ['none', 'round', 'shades'];
export const EXTRAS: Look['extra'][] = ['none', 'cap', 'beanie', 'earrings'];

export function randomLook(r: Rng): Look {
  const hairColor = r.pick(HAIR_COLORS.slice(0, r.chance(0.2) ? 8 : 5));
  return {
    skin: r.pick(SKINS), hair: r.pick(HAIRS), hairColor, top: r.pick(TOPS), topStyle: r.pick(TOP_STYLES),
    face: r.pick(FACES), nose: r.int(3) as Look['nose'], brow: hairColor === '#d9d3cc' ? '#8d8780' : hairColor,
    beard: r.chance(0.35) ? r.pick(BEARDS) : 'none', glasses: r.chance(0.3) ? r.pick(GLASSES) : 'none',
    extra: r.chance(0.25) ? r.pick(EXTRAS) : 'none',
  };
}

const base: Look = {
  skin: SKINS[1], hair: 'short', hairColor: HAIR_COLORS[1], top: TOPS[0], topStyle: 'tee', face: 'round', nose: 1,
  brow: HAIR_COLORS[1], beard: 'none', glasses: 'none', extra: 'none',
};

export const PLAYER_DEFAULT: Look = { ...base, hair: 'curly', hairColor: '#d23c2a', brow: '#8c2a1c', top: '#2f6fe0', topStyle: 'flannel' };

/** Cartoon stand-ins for the desk. Not portraits. */
export const DESK: Record<string, Look> = {
  tony: { ...base, skin: SKINS[0], hair: 'slick', hairColor: '#1d1720', brow: '#1d1720', top: '#24222e', topStyle: 'suit', face: 'long', nose: 2 },
  redban: { ...base, skin: SKINS[0], hair: 'short', hairColor: '#4a2a1c', brow: '#4a2a1c', beard: 'full', glasses: 'round', extra: 'headphones', top: '#6b45c9', topStyle: 'hoodie', face: 'pear' },
  marlene: { ...base, skin: SKINS[1], hair: 'bob', hairColor: '#d23c2a', brow: '#8c2a1c', top: '#1f9e7a', topStyle: 'jacket', face: 'square', extra: 'earrings', glasses: 'round' },
  dooley: { ...base, skin: SKINS[4], hair: 'bald', hairColor: '#1d1720', brow: '#1d1720', beard: 'full', top: '#f2b81f', topStyle: 'tee', face: 'square', nose: 2 },
  priya: { ...base, skin: SKINS[3], hair: 'long', hairColor: '#1d1720', brow: '#1d1720', top: '#e8609a', topStyle: 'jacket', face: 'long', nose: 0 },
  cass: { ...base, skin: SKINS[2], hair: 'bun', hairColor: '#4a2a1c', brow: '#4a2a1c', top: '#ef6a2c', topStyle: 'flannel', face: 'round', glasses: 'round' },
  skip: { ...base, skin: '#e8955a', hair: 'slick', hairColor: '#e0a03a', brow: '#b87a22', top: '#2f6fe0', topStyle: 'suit', face: 'square', nose: 1 },
  nadia: { ...base, skin: SKINS[0], hair: 'mohawk', hairColor: '#e8609a', brow: '#1d1720', top: '#24222e', topStyle: 'jacket', face: 'pear', nose: 0, extra: 'earrings' },
};
