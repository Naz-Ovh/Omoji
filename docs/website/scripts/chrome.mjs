import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const CHROME = process.env.CHROME ?? 'google-chrome';

/** Loads an HTML document in headless Chrome with a throwaway profile and returns Chrome's stdout. */
export function runChrome(html, flags) {
	const dir = mkdtempSync(join(tmpdir(), 'omoji-site-'));
	try {
		const page = join(dir, 'page.html');
		writeFileSync(page, html);
		return execFileSync(
			CHROME,
			['--headless=new', '--disable-gpu', `--user-data-dir=${join(dir, 'profile')}`, ...flags, `file://${page}`],
			{ encoding: 'utf8', maxBuffer: 64 * 1024 * 1024, stdio: ['ignore', 'pipe', 'ignore'] }
		);
	} finally {
		rmSync(dir, { recursive: true, force: true });
	}
}
