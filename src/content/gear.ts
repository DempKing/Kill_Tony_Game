import type { GearDef } from '../game/types';

export const GEAR: GearDef[] = [
  { id: 'boots', name: 'Thrift store boots', text: 'You feel taller. +1 nerve every show.', cost: 60 },
  { id: 'watch', name: "Grandpa's stopwatch", text: 'The perfect part of every pause is 40% wider.', cost: 90 },
  { id: 'gum', name: 'Nicotine gum', text: 'Every pause can run 0.25 seconds longer.', cost: 70 },
  { id: 'hoodie', name: 'Lucky hoodie', text: 'Rooms start warmer (+10 heat).', cost: 70 },
  { id: 'stool', name: 'Your own stool', text: 'Tags hit 12% harder.', cost: 90 },
  { id: 'notebook', name: 'Waterproof notebook', text: 'Callbacks hit much harder.', cost: 60 },
  { id: 'cowbell', name: 'Pocket cowbell', text: 'Crowd work gets 50% bigger laughs.', cost: 50 },
  { id: 'bearspray', name: 'Bear spray', text: 'Four extra seconds before the bear.', cost: 40 },
  { id: 'energy', name: 'Gas station energy shot', text: 'You get through setups 15% faster.', cost: 60 },
  { id: 'wedding_ring', name: 'Pawned wedding ring', text: 'Dating and family jokes hit 15% harder.', cost: 80 },
  { id: 'hardhat', name: 'Dented hard hat', text: 'Work and money jokes hit 15% harder.', cost: 80 },
  { id: 'tinfoil', name: 'Tinfoil hat', text: 'Weird and Austin jokes hit 15% harder.', cost: 80 },
  { id: 'jacket', name: 'Leather jacket', text: 'Your first joke hits 25% harder.', cost: 70 },
  { id: 'candle', name: 'Church candle', text: 'The room cools half as fast when nobody is laughing.', cost: 50 },
];

export const GEARS = new Map(GEAR.map((g) => [g.id, g]));
