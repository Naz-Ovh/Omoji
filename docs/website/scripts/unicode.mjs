import { readFileSync } from 'node:fs';

const DATA = new URL('../../../data/unicode/', import.meta.url);
const VS16 = /\uFE0F/gu;
const TONES = /[\u{1F3FB}-\u{1F3FF}]/gu;

// Category order matches the app's tabs after Frequent.
export const GROUPS = {
	'Smileys & Emotion': 'Smileys',
	'People & Body': 'People',
	'Animals & Nature': 'Animals',
	'Food & Drink': 'Food',
	'Travel & Places': 'Travel',
	Activities: 'Activities',
	Objects: 'Objects',
	Symbols: 'Symbols',
	Flags: 'Flags'
};

const unescapeXml = (text) =>
	text.replace(/&(amp|lt|gt|quot|apos);/g, (_, name) => ({ amp: '&', lt: '<', gt: '>', quot: '"', apos: "'" })[name]);

function parseKeywords() {
	const xml = readFileSync(new URL('cldr-annotations-en.xml', DATA), 'utf8');
	const keywords = new Map();
	for (const [, cp, body] of xml.matchAll(/<annotation cp="([^"]+)">([^<]*)<\/annotation>/g)) {
		const words = unescapeXml(body).split(/[|\s]+/).filter(Boolean).join(' ').toLowerCase();
		keywords.set(unescapeXml(cp), words);
	}
	return keywords;
}

/** Parses fully-qualified emoji in file order, attaching single-tone variants to their base. */
export function parseEmoji() {
	const keywords = parseKeywords();
	const lines = readFileSync(new URL('emoji-test-16.0.txt', DATA), 'utf8').split('\n');
	const bases = new Map();
	let group = null;
	for (const line of lines) {
		if (line.startsWith('# group:')) {
			group = GROUPS[line.slice('# group:'.length).trim()] ?? null;
			continue;
		}
		const match = group && line.match(/^([0-9A-F ]+?)\s*; fully-qualified\s*# \S+ E[\d.]+ (.+)$/);
		if (!match) continue;
		const char = String.fromCodePoint(...match[1].split(' ').map((hex) => parseInt(hex, 16)));
		const name = match[2].trim().toLowerCase();
		const tones = char.match(TONES);
		if (!tones) {
			const plain = char.replace(VS16, '');
			bases.set(plain, { char, name, keywords: keywords.get(char) ?? keywords.get(plain) ?? '', group, tones: [] });
		} else if (tones.every((tone) => tone === tones[0])) {
			bases.get(char.replace(TONES, '').replace(VS16, ''))?.tones.push({ char, name });
		}
	}
	return bases;
}
