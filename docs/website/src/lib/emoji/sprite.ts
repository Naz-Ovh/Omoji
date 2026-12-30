import data from './data.json';

/** One sprite tile: a base emoji or a skin-tone variant, mirroring the app's flat records. */
export interface Emoji {
	id: number;
	char: string;
	name: string;
	keywords: string;
	group: number;
	/** Base followed by light to dark variants; empty when the emoji takes no skin tone. */
	tones: number[];
	base: number;
}

export const emoji: readonly Emoji[] = build();
/** Group order of the app: Recent first, then the Unicode groups. */
export const groupNames = ['Recent', ...data.groups];

function build(): Emoji[] {
	const records: Emoji[] = data.base.map((entry, id) => {
		const [char, name, keywords, group, firstTone] = entry as [string, string, string, number, number?];
		const tones = firstTone === undefined ? [] : [id, 0, 1, 2, 3, 4].map((n, i) => (i ? firstTone + n : n));
		return { id, char, name, keywords, group, tones, base: id };
	});
	for (const base of [...records]) {
		for (const id of base.tones.slice(1)) {
			const [char, name] = data.variants[id - data.base.length];
			records[id] = { id, char, name, keywords: '', group: base.group, tones: base.tones, base: base.id };
		}
	}
	return records;
}

const byChar = new Map(emoji.map((record) => [record.char.replace(/\uFE0F/g, ''), record.id]));

/** Looks up the sprite id of a character; throws when the demo does not carry it. */
export function idOf(char: string): number {
	const id = byChar.get(char.replace(/\uFE0F/g, ''));
	if (id === undefined) throw new Error(`Emoji not in sprite: ${char}`);
	return id;
}

const position = (x: number, y: number, tile: number) =>
	`--x:${x};--y:${y};--tile:${tile};--sheet-w:${data.width};--sheet-h:${data.height}`;

/** Custom properties that place the `.sprite` class on one grid-sized tile. */
export function tileStyle(id: number): string {
	const x = (id % data.columns) * data.tile;
	const y = Math.floor(id / data.columns) * data.tile;
	return position(x, y, data.tile);
}

/** Custom properties for one of the large floating tiles. */
export function heroStyle(char: string): string {
	return position(data.hero.chars.indexOf(char) * data.hero.tile, data.hero.top, data.hero.tile);
}

/** The variant of a base emoji in a skin tone from 0 to 5, or the emoji itself when it takes none. */
export const withTone = (id: number, tone: number): number => emoji[id].tones[tone] ?? id;
