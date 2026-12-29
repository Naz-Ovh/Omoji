// Renders the demo's emoji into one WebP sprite with the installed Noto Color Emoji font.
import { writeFileSync } from 'node:fs';
import { runChrome } from './chrome.mjs';
import { HERO, SELECTION, TONED } from './emoji-selection.mjs';
import { GROUPS, parseEmoji } from './unicode.mjs';

const TILE = 52;
const HERO_TILE = 96;
const COLUMNS = 24;
const QUALITY = 0.62;

const all = parseEmoji();
const wanted = new Set(SELECTION.map((char) => char.replace(/\uFE0F/gu, '')));
const missing = [...wanted].filter((key) => !all.has(key));
if (missing.length) throw new Error(`Not in emoji-test data: ${missing.join(' ')}`);

const bases = [...all].filter(([key]) => wanted.has(key)).map(([, emoji]) => emoji);
const groups = Object.values(GROUPS);
const records = bases.map((emoji) => ({ ...emoji, group: groups.indexOf(emoji.group) }));
const variants = [];
const data = records.map(({ char, name, keywords, group, tones }) => {
	const entry = [char, name, keywords, group];
	if (tones.length === 5 && TONED.includes(char)) {
		entry.push(bases.length + variants.length);
		variants.push(...tones.map((tone) => [tone.char, tone.name]));
	}
	return entry;
});

const chars = [...data.map(([char]) => char), ...variants.map(([char]) => char)];
const rows = Math.ceil(chars.length / COLUMNS);
const width = COLUMNS * TILE;
const heroTop = rows * TILE;
const height = heroTop + HERO_TILE;
const jobs = [
	...chars.map((char, i) => [char, (i % COLUMNS) * TILE, Math.floor(i / COLUMNS) * TILE, TILE]),
	...HERO.map((char, i) => [char, i * HERO_TILE, heroTop, HERO_TILE])
];

const page = `<!doctype html><meta charset="utf-8"><body><script>
const sheet = Object.assign(document.createElement('canvas'), { width: ${width}, height: ${height} });
const out = sheet.getContext('2d');
out.imageSmoothingQuality = 'high';
const glyph = Object.assign(document.createElement('canvas'), { width: 144, height: 136 });
const pen = glyph.getContext('2d');
for (const [char, x, y, size] of ${JSON.stringify(jobs)}) {
	pen.clearRect(0, 0, 144, 136);
	pen.font = '109px "Noto Color Emoji"';
	pen.textAlign = 'center';
	pen.fillText(char, 72, 105);
	const drawn = size - 2;
	const scale = drawn / 136;
	out.drawImage(glyph, x + 1 - 4 * scale, y + 1 + 4 * scale, 144 * scale, 136 * scale);
}
const pre = document.createElement('pre');
pre.textContent = sheet.toDataURL('image/webp', ${QUALITY});
document.body.append(pre);
</script>`;

const dom = runChrome(page, ['--dump-dom']);
const base64 = dom.match(/data:image\/webp;base64,([A-Za-z0-9+/=]+)/)?.[1];
if (!base64) throw new Error('Chrome did not return the sprite');

const sprite = Buffer.from(base64, 'base64');
writeFileSync(new URL('../src/lib/emoji/sprite.webp', import.meta.url), sprite);
const json = {
	tile: TILE,
	columns: COLUMNS,
	width,
	height,
	hero: { tile: HERO_TILE, top: heroTop, chars: HERO },
	groups,
	base: data,
	variants
};
const lines = JSON.stringify(json).replace(/(\],)(\[")/g, '$1\n$2');
writeFileSync(new URL('../src/lib/emoji/data.json', import.meta.url), lines + '\n');

console.log(`${data.length} emoji + ${variants.length} tone variants, ${width}x${height}, ${(sprite.length / 1024).toFixed(0)} KB`);
