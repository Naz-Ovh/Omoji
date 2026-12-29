import { idOf } from '../emoji/sprite';

/** A message is text interleaved with sprite ids. */
export type Segment = string | number;

export interface Message {
	author: string;
	body: Segment[];
	own?: boolean;
}

export const openingMessages: Message[] = [
	{ author: 'Maya', body: ['Lunch on Friday is on. Who picks the place?'] },
	{ author: 'Theo', body: ['I vote for the pizza place ', idOf('🍕')] },
	{ author: 'You', body: ["Works for me. I can book for one o'clock."], own: true },
	{ author: 'Maya', body: ['Perfect. Theo chose, so Theo orders ', idOf('😄')] }
];

export const otherChats = [
	{ name: 'Design review', preview: 'Priya: moved to 3 pm' },
	{ name: 'Weekend hike', preview: 'Jonas: bring water' },
	{ name: 'Book club', preview: 'Lena: chapter six next' }
];
