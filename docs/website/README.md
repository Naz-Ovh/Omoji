# omoji website

The landing page for omoji: SvelteKit, fully prerendered, hosted as static files.

## Develop

From the repository root, `just site` starts the local server and `just site-build` checks and builds. The same steps by hand:

```sh
npm install
npm run dev      # local server
npm run check    # type and Svelte checks
npm run build    # static site in build/
npm run preview  # serve the build
```

## Cloudflare Pages

| Setting | Value |
| :--- | :--- |
| Root directory | `docs/website` |
| Build command | `npm run build` |
| Build output directory | `build` |
| Environment variable (optional) | `PUBLIC_SITE_URL`, the deployed origin |

`PUBLIC_SITE_URL` adds the canonical link and the absolute `og:image` URL. Without it those tags are left out.
`.node-version` pins the Node.js version for the Pages build.

Response headers are in `static/_headers`. The 404 page is prerendered from `src/routes/404`.

## Generated assets

Both scripts need `google-chrome` (override with `CHROME=`). Their output is committed, so the build does not.

```sh
npm run emoji  # src/lib/emoji/sprite.webp and data.json, from ../../data/unicode
npm run og     # static/og.png, from ../brand
```

`npm run emoji` also needs the Noto Color Emoji font installed.
Choose the demo's emoji in `scripts/emoji-selection.mjs`.

## The demo

`src/lib/demo/picker.svelte.ts` and `search.ts` mirror `src/picker/picker.odin` and `src/emoji/search.odin`.
Update them when the app's behaviour changes.
