# omoji website

The landing page for omoji: SvelteKit, fully prerendered, published at [omoji.naz.ovh](https://omoji.naz.ovh).

## Develop

From the repository root, `just site` starts the local server and `just site-build` checks and builds. The same steps by hand:

```sh
pnpm install
pnpm run dev     # local server
pnpm run check   # type and Svelte checks
pnpm run build   # static site in build/
pnpm run preview # serve the build
```

## Publish

From the repository root:

```sh
just site-deploy --dry-run  # build and check without publishing
just site-deploy            # build and publish to https://omoji.naz.ovh
```

This runs Cloudflare's `cf` CLI through `pnpm dlx`. Sign in once with `pnpm dlx cf auth login`.

`cloudflare.config.ts` sets the account, name, domain and 404 handling. The site is an assets-only Worker, so no server code runs.
The search and social tags are in `src/lib/components/Seo.svelte`. The domain is set in `src/lib/links.ts`, `cloudflare.config.ts`, `static/robots.txt` and `static/sitemap.xml`.
Response headers are in `static/_headers`.
`static/_redirects` sends `/install` to `install.sh` of the latest GitHub release, so a new release needs no website change. The 404 page is prerendered from `src/routes/404`.

## Generated assets

Both scripts need `google-chrome` (override with `CHROME=`). Their output is committed, so the build does not.

```sh
pnpm run emoji # src/lib/emoji/sprite.webp and data.json, from ../../data/unicode
pnpm run og    # static/share.png, static/apple-touch-icon.png and ../brand/social-preview.png, from ../brand and ../screenshots
```

`social-preview.png` is the card GitHub shows for the repository. Upload it by hand under Settings, General, Social preview.
`pnpm run emoji` also needs the Noto Color Emoji font installed.
Choose the demo's emoji in `scripts/emoji-selection.mjs`, and run `pnpm run emoji` afterwards.

## The page

The first screen has the headline and install command on the left and a self-playing demo on the right.
`src/lib/features/` follows with four tiles: launch time, keyboard, emoji and desktop setup.

- `src/lib/downloads.ts` asks the GitHub API for the newest release when the page loads and keeps the answer for 15 minutes. New releases need no website change, as long as the file name endings stay the same.
- `LaunchTile.svelte` repeats the Performance table of the repository README; update both together.
- `SetupTile.svelte` quotes the output of `omoji setup` from `src/setup/setup_linux.odin`.
- `shortcuts.ts` holds the keyboard layout and the shortcuts it lights up.

`src/lib/stage/scenes.ts` holds the demo's script as data, and `director.svelte.ts` plays it.
Under reduced motion the demo stays on its first frame, which is also what the prerendered HTML shows.
Each scene names the popup theme it shows.
A scene may only use emoji listed in `scripts/emoji-selection.mjs`; skin tones exist only for those in `TONED`.

`src/lib/demo/` draws the popup with the app's own sizes. Its colours come from `src/ui/theme.odin` and its icons from `src/ui/icons.odin`.
`picker.svelte.ts` and `search.ts` follow `src/picker/` and `src/emoji/search.odin`, as far as the scenes need them.
Update them when the app's behaviour changes.
