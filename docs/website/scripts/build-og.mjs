// Renders static/og.png (1200x630) from the brand icon, lettering and tagline.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { runChrome } from './chrome.mjs';

const file = (path) => new URL(path, import.meta.url);
const icon = readFileSync(file('../../brand/omoji-icon.svg')).toString('base64');
const letters = readFileSync(file('../src/lib/brand/Wordmark.svelte'), 'utf8').match(/d="([^"]+)"/)[1];
const font = readFileSync(
	file('../node_modules/@fontsource-variable/dm-sans/files/dm-sans-latin-wght-normal.woff2')
).toString('base64');

const page = `<!doctype html><meta charset="utf-8"><style>
	@font-face { font-family: 'DM Sans'; src: url(data:font/woff2;base64,${font}); font-weight: 100 1000; }
	body { margin: 0; width: 1200px; height: 630px; overflow: hidden; display: flex; align-items: center;
		justify-content: center; gap: 56px; font-family: 'DM Sans'; color: #18181b;
		background: radial-gradient(520px 340px at 0 100%, rgb(251 191 36 / .45), transparent),
			radial-gradient(520px 340px at 100% 100%, rgb(253 224 71 / .5), transparent), #fafafa; }
	img { width: 300px; height: 300px; filter: drop-shadow(0 30px 30px rgb(24 24 27 / .22)); }
	svg { display: block; width: 520px; fill: #18181b; }
	p { margin: 34px 0 0; font-size: 46px; font-weight: 550; letter-spacing: -.02em; }
	p span { background: #fef3c7; border-radius: 99px; padding: 0 16px 3px; }
</style>
<img src="data:image/svg+xml;base64,${icon}" alt="">
<div>
	<svg viewBox="37 31 1865 674"><path fill-rule="evenodd" d="${letters}"/></svg>
	<p>Emoji picker for <span>Wayland</span></p>
</div>`;

const out = fileURLToPath(file('../static/og.png'));
runChrome(page, ['--hide-scrollbars', '--force-device-scale-factor=1', '--window-size=1200,630', `--screenshot=${out}`]);
console.log(`wrote ${out}`);
