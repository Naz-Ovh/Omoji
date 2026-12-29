// The files of the newest release, looked up when the page loads. No version is written into the site.
import archive from './assets/systems/archive.svg';
import arch from './assets/systems/archlinux.svg';
import debian from './assets/systems/debian.svg';
import fedora from './assets/systems/fedora.svg';
import bash from './assets/systems/gnubash.svg';
import linux from './assets/systems/linux.svg';
import ubuntu from './assets/systems/ubuntu.svg';
import { latestRelease, repository } from './links';

export interface Download {
	system: string;
	logo: string;
	label: string;
	/** How the file name ends, which tells the release assets apart. */
	suffix: string;
	url: string;
	/** Unknown until the release has been looked up. */
	bytes?: number;
}

interface Asset {
	url: string;
	bytes: number;
}

/** The part of a release that is kept in the browser between visits. */
interface Snapshot {
	at: number;
	assets: Asset[];
}

const CACHE_KEY = 'omoji-release';
const CACHE_MS = 15 * 60 * 1000;
const assetBase = `${repository}/releases/download/`;

/** Before the lookup, and if it fails, a button opens the newest release instead of an old file. */
export const unresolved: Download[] = [
	{ system: 'Debian', logo: debian, label: '.deb', suffix: '_amd64.deb', url: latestRelease },
	{ system: 'Ubuntu', logo: ubuntu, label: '.deb', suffix: '_amd64.deb', url: latestRelease },
	{ system: 'Fedora', logo: fedora, label: '.rpm', suffix: '.x86_64.rpm', url: latestRelease },
	{ system: 'Arch', logo: arch, label: '.pkg.tar.zst', suffix: '.pkg.tar.zst', url: latestRelease },
	{ system: 'Installer', logo: bash, label: '.run', suffix: '.run', url: latestRelease },
	{ system: 'Tarball', logo: archive, label: '.tar.zst', suffix: '-x86_64.tar.zst', url: latestRelease },
	{
		system: 'Binary',
		logo: linux,
		label: 'amd64',
		suffix: '/omoji-linux-amd64',
		// The one file whose name never changes, so GitHub can always resolve it.
		url: `${latestRelease}/download/omoji-linux-amd64`
	}
];

/** Returns the files of the newest release: from the cache while it is fresh, else from GitHub, else the last one seen. */
export async function latest(): Promise<Download[]> {
	const cached = readCache();
	if (cached && Date.now() - cached.at < CACHE_MS) return resolve(cached);
	try {
		const snapshot = await fetchSnapshot();
		writeCache(snapshot);
		return resolve(snapshot);
	} catch {
		return cached ? resolve(cached) : unresolved;
	}
}

function resolve({ assets }: Snapshot): Download[] {
	return unresolved.map((file) => {
		const asset = assets.find(({ url }) => url.startsWith(assetBase) && url.endsWith(file.suffix));
		return asset ? { ...file, ...asset } : file;
	});
}

async function fetchSnapshot(): Promise<Snapshot> {
	const response = await fetch(`${repository.replace('github.com', 'api.github.com/repos')}/releases/latest`);
	if (!response.ok) throw new Error(`GitHub answered ${response.status}`);
	const release: { assets: { browser_download_url: string; size: number }[] } = await response.json();
	const assets = release.assets.map((asset) => ({ url: asset.browser_download_url, bytes: asset.size }));
	return { at: Date.now(), assets };
}

// Storage can be blocked or hold something else; the page then works without a cache.
function readCache(): Snapshot | null {
	try {
		const stored = JSON.parse(localStorage.getItem(CACHE_KEY) ?? 'null');
		return Array.isArray(stored?.assets) ? stored : null;
	} catch {
		return null;
	}
}

function writeCache(snapshot: Snapshot) {
	try {
		localStorage.setItem(CACHE_KEY, JSON.stringify(snapshot));
	} catch {
		// Nothing to do: the next visit asks GitHub again.
	}
}
