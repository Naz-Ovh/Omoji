// Renders the share image (static/share.png, 1200x630) and the home screen icon (static/apple-touch-icon.png).
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { runChrome } from './chrome.mjs';

const file = (path) => new URL(path, import.meta.url);
const icon = readFileSync(file('../../brand/omoji-icon.svg')).toString('base64');
const letters = readFileSync(file('../src/lib/brand/Wordmark.svelte'), 'utf8').match(/d="([^"]+)"/)[1];
const font = readFileSync(
	file('../node_modules/@fontsource-variable/dm-sans/files/dm-sans-latin-wght-normal.woff2')
).toString('base64');

const emoji = '😂 😍 🎉 🔥 👍 🥳 😎 🙌 🚀 💜 🤔 😭 🍕 🌈 🎂 👀 🤣 ✨ 🦊 ☕ 💯 🥰 🎁 🙏 😅'.split(' ');

const sharePage = `<!doctype html><meta charset="utf-8"><style>
	@font-face { font-family: 'DM Sans'; src: url(data:font/woff2;base64,${font}); font-weight: 100 1000; }
	* { box-sizing: border-box; }
	body { margin: 0; width: 1200px; height: 630px; overflow: hidden; position: relative;
		font-family: 'DM Sans', 'Noto Color Emoji'; color: #18181b;
		background: radial-gradient(620px 460px at 78% 56%, rgb(253 211 77 / .6), transparent),
			radial-gradient(520px 340px at 0 100%, rgb(251 191 36 / .32), transparent), #fafafa; }
	.copy { position: absolute; left: 68px; top: 0; height: 100%; display: flex; flex-direction: column; justify-content: center; }
	.brand { display: flex; align-items: center; gap: 18px; margin-bottom: 40px; }
	.brand img { width: 76px; }
	.brand svg { width: 150px; fill: #18181b; }
	h1 { margin: 0; font-size: 92px; font-weight: 650; line-height: 1.04; letter-spacing: -.045em; }
	h1 span { display: inline-block; padding: 0 26px 6px; border-radius: 99px; background: #fbbf24; }
	p { margin: 34px 0 0; color: #52525b; font-size: 34px; font-weight: 500; letter-spacing: -.02em; }
	.picker { position: absolute; left: 706px; top: 74px; width: 560px; padding: 24px; border-radius: 32px; rotate: 4deg;
		background: #18181b; box-shadow: 0 50px 90px -30px rgb(24 24 27 / .6); }
	.search { height: 66px; padding: 0 22px; border: 2px solid #60a5fa; border-radius: 16px; background: #27272a;
		color: #a1a1aa; font-size: 28px; line-height: 62px; }
	.grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 4px; margin-top: 16px; }
	.grid span { display: grid; place-items: center; height: 88px; border-radius: 18px; font-size: 56px; line-height: 1; }
	.grid span:nth-child(3) { background: #3f3f48; box-shadow: inset 0 0 0 2px #60a5fa; }
</style>
<div class="copy">
	<div class="brand"><img src="data:image/svg+xml;base64,${icon}" alt=""><svg viewBox="37 31 1865 674"><path fill-rule="evenodd" d="${letters}"/></svg></div>
	<h1>The best<br>emoji picker<br>for <span>Linux</span></h1>
	<p>Find it. Press Enter. Done.</p>
</div>
<div class="picker">
	<div class="search">Search emoji...</div>
	<div class="grid">${emoji.map((char) => `<span>${char}</span>`).join('')}</div>
</div>`;

const iconPage = `<!doctype html><style>body { margin: 0; background: #18181b; } img { display: block; width: 180px; }</style>
<img src="data:image/svg+xml;base64,${icon}" alt="">`;

/** Screenshots a page into static/. */
function render(html, name, width, height) {
	const out = fileURLToPath(file(`../static/${name}`));
	runChrome(html, ['--hide-scrollbars', '--force-device-scale-factor=1', `--window-size=${width},${height}`, `--screenshot=${out}`]);
	console.log(`wrote ${out}`);
}

render(sharePage, 'share.png', 1200, 630);
render(iconPage, 'apple-touch-icon.png', 180, 180);
