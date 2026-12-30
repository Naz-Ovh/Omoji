// Renders the share image (static/share.png), the home screen icon (static/apple-touch-icon.png)
// and GitHub's social preview (docs/brand/social-preview.png), which is uploaded by hand in the repository settings.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { runChrome } from './chrome.mjs';

const file = (path) => new URL(path, import.meta.url);
const icon = readFileSync(file('../../brand/omoji-icon.svg')).toString('base64');
const letters = readFileSync(file('../src/lib/brand/Wordmark.svelte'), 'utf8').match(/d="([^"]+)"/)[1];
const font = readFileSync(
	file('../node_modules/@fontsource-variable/dm-sans/files/dm-sans-latin-wght-normal.woff2')
).toString('base64');

const screenshot = (name) => readFileSync(file(`../../screenshots/${name}.webp`)).toString('base64');

const sharePage = `<!doctype html><meta charset="utf-8"><style>
	@font-face { font-family: 'DM Sans'; src: url(data:font/woff2;base64,${font}); font-weight: 100 1000; }
	* { box-sizing: border-box; }
	body { margin: 0; width: 1200px; height: 630px; overflow: hidden; position: relative;
		font-family: 'DM Sans'; color: #18181b;
		background: radial-gradient(620px 460px at 78% 56%, rgb(253 211 77 / .6), transparent),
			radial-gradient(520px 340px at 0 100%, rgb(251 191 36 / .32), transparent), #fafafa; }
	.copy { position: absolute; left: 68px; top: 0; height: 100%; display: flex; flex-direction: column; justify-content: center; }
	.brand { display: flex; align-items: center; gap: 18px; margin-bottom: 40px; }
	.brand img { width: 76px; }
	.brand svg { width: 150px; fill: #18181b; }
	h1 { margin: 0; font-size: 92px; font-weight: 650; line-height: 1.04; letter-spacing: -.045em; }
	h1 span { display: inline-block; padding: 0 26px 6px; border-radius: 99px; background: #fbbf24; }
	p { margin: 34px 0 0; color: #52525b; font-size: 34px; font-weight: 500; letter-spacing: -.02em; }
	.popup { position: absolute; left: 632px; top: 38px; width: 800px; rotate: 4deg; }
</style>
<div class="copy">
	<div class="brand"><img src="data:image/svg+xml;base64,${icon}" alt=""><svg viewBox="37 31 1865 674"><path fill-rule="evenodd" d="${letters}"/></svg></div>
	<h1>The best<br>emoji picker<br>for <span>Linux</span></h1>
	<p>Find it. Press Enter. Done.</p>
</div>
<img class="popup" src="data:image/webp;base64,${screenshot('graphite')}" alt="">`;

const githubPage = `<!doctype html><meta charset="utf-8"><style>
	@font-face { font-family: 'DM Sans'; src: url(data:font/woff2;base64,${font}); font-weight: 100 1000; }
	* { box-sizing: border-box; }
	body { margin: 0; width: 1280px; height: 640px; overflow: hidden; position: relative;
		font-family: 'DM Sans'; color: #18181b;
		background: radial-gradient(760px 620px at 74% 44%, #fde68a, transparent), #fbbf24; }
	.copy { position: absolute; left: 64px; top: 0; height: 100%; display: flex; flex-direction: column; justify-content: center; }
	.brand { display: flex; align-items: center; gap: 18px; margin-bottom: 44px; }
	.brand img { width: 80px; }
	.brand svg { width: 158px; fill: #18181b; }
	h1 { margin: 0; font-size: 84px; font-weight: 680; line-height: 1.02; letter-spacing: -.045em; }
	p { margin: 32px 0 0; font-size: 29px; font-weight: 550; letter-spacing: -.02em; line-height: 1.35; }
	.popup { position: absolute; left: 572px; top: calc(50% + 17px); width: 700px; translate: 0 -50%; }
</style>
<div class="copy">
	<div class="brand"><img src="data:image/svg+xml;base64,${icon}" alt=""><svg viewBox="37 31 1865 674"><path fill-rule="evenodd" d="${letters}"/></svg></div>
	<h1>Easy emoji<br>picker for<br>Linux</h1>
	<p>Made for Wayland.<br>Written in Odin.</p>
</div>
<img class="popup" src="data:image/webp;base64,${screenshot('graphite')}" alt="">`;

const iconPage = `<!doctype html><style>body { margin: 0; background: #18181b; } img { display: block; width: 180px; }</style>
<img src="data:image/svg+xml;base64,${icon}" alt="">`;

/** Screenshots a page to a path relative to this script. */
function render(html, path, width, height) {
	const out = fileURLToPath(file(path));
	runChrome(html, ['--hide-scrollbars', '--force-device-scale-factor=1', `--window-size=${width},${height}`, `--screenshot=${out}`]);
	console.log(`wrote ${out}`);
}

render(sharePage, '../static/share.png', 1200, 630);
render(iconPage, '../static/apple-touch-icon.png', 180, 180);
render(githubPage, '../../brand/social-preview.png', 1280, 640);
