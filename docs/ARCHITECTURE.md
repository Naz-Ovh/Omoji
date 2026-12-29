# Architecture — omoji

omoji is a keyboard-driven emoji picker for Wayland, written in Odin. A shortcut starts it, it shows a centered grid with a search field, and Enter copies the chosen emoji. There is no daemon: the process lives only while it is needed.

---

## 1. Goals & Hard Budgets

Budgets are measured on one 3 GHz core, warm file cache.

| Budget | Target |
| --- | --- |
| Launch to first full frame | ≤ 20 ms |
| CPU while open and idle | 0% |
| CPU per key press, search included | ≤ 2 ms |
| CPU while an arrow key is held | below opaste in the same test |
| Processes before the shortcut is pressed | none |

- **Linux Display Server:** Wayland only. No X11 code, fallbacks, or dependencies.
- **Cross-platform core:** emoji data, search, usage and `src/ui` are OS-agnostic. OS code sits in `_linux.odin` files.
- **Emoji only:** no GIFs, stickers, kaomoji or network access.

## 2. Process Model

One binary, one process per use:

1. **Start.** The shortcut runs `omoji`. If another omoji window is open, the new process tells it to close and exits, so the same shortcut toggles the picker.
2. **Pick.** The window opens, the user searches and moves, and Enter sets the clipboard selection.
3. **Serve.** The window, arena and font state are destroyed at once. The process keeps only its Wayland connection and the selected bytes, because Wayland clipboard data is served by the client that set it.
4. **Exit.** When another client takes the clipboard (`wl_data_source.cancelled`), the process exits. Esc or focus loss without a pick exits at once.

**Single window:** the open window holds an `flock` on `$XDG_RUNTIME_DIR/omoji.lock` and listens on `$XDG_RUNTIME_DIR/omoji.sock`. A second launch that cannot take the lock sends `close` to the socket. The lock and socket are released when the window is destroyed, so a serving process never blocks a new picker.

## 3. Startup Pipeline

The first frame is the budget that matters most. Steps, in order:

| Step | Work | Notes |
| --- | --- | --- |
| 1 | Connect to Wayland, bind globals | Pure-Odin wire client via `onaz:platform/linux/wayland`, no libwayland |
| 2 | Take the lock, read usage file | Usage gives the "Frequent" row |
| 3 | Resolve font paths | `onaz:gfx/text` lazy `core:dynlib` loader; add font path cache fast path if `FcFontSort` pushes startup over budget |
| 4 | Create the surface, send the first commit | Layer shell, or `xdg_toplevel` on GNOME |
| 5 | Decode visible emoji while waiting for `configure` | Waiting costs no CPU, so decode fills the gap |
| 6 | Draw and commit the first frame | All visible cells ready |

- **Font path cache:** `$XDG_CACHE_HOME/omoji/fonts` stores the emoji and UI font file paths with their size and mtime. A matching entry skips fontconfig (~6 ms). A missing or changed file falls back to fontconfig and rewrites the cache.
- **Lazy decode:** only visible cells are decoded for the first frame. During idle time the next row below the view is decoded, so scrolling lands on ready cells.
- **Measured costs on the dev machine** (i3-10100 at ~4.1 GHz): fontconfig emoji match ~6.5 ms; FreeType init and face open ~0.4 ms; one Noto Color Emoji glyph decode ~0.11 ms.

## 4. Rendering & Text

- **Pixels & Damage:** pure CPU drawing via `onaz:gfx/canvas` into double-buffered `wl_shm` ARGB8888 buffers. We call only the drawing, blit, clip, and bounded `Damage` procs we need so Odin strips unused canvas features (paths, gradients, shadows, transforms).
- **Text and emoji:** `onaz:gfx/text` loads fontconfig, HarfBuzz, and FreeType lazily with `core:dynlib`. It handles `FT_LOAD_COLOR` / `FT_PIXEL_MODE_BGRA` and multi-codepoint emoji sequences (ZWJ, flags, keycaps, skin tones).
- **Emoji tile cache:** each emoji is decoded once per session, scaled to the cell size with an area filter, and stored premultiplied in the arena. Later draws are plain copies.
- **Damage:** every redraw reports only the changed rectangles with `wl_surface.damage_buffer`. Moving the selection repaints the old and new cell.
- **HiDPI:** `wp_fractional_scale_v1` with `wp_viewporter`; tiles are cached at the device-pixel size.
- **No animation:** scrolling snaps by row and the caret does not blink.
- **Minimal Onaz footprint:** import only the specific `onaz:` packages and procedures `omoji` needs so Odin's dead-code elimination keeps the binary and RSS small. Do not use `onaz:ui`'s retained tree, `onaz:ui/app`'s runner, or any timers/animations.

## 5. GUI Components

Reusable widgets live in `src/ui/`, one file per component. They know nothing about emoji or Wayland and import only `onaz:gfx/canvas`, `onaz:gfx/text`, and `core:`. Keeping `src/ui/` as thin standalone components avoids `onaz:ui`'s retained tree, display list, motion, and timer machinery, guaranteeing strict damage-rect-only redraws and 0% idle CPU.

Every component has the same shape:

```odin
Grid :: struct { /* zero value is a valid, empty grid */ }

grid_layout :: proc(g: ^Grid, bounds: Rect, cell: Size, count: int)
grid_handle :: proc(g: ^Grid, ev: Event) -> (action: Grid_Action, damage: Rect)
grid_draw   :: proc(g: ^Grid, c: ^canvas.Canvas, theme: ^Theme, draw_cell: Grid_Cell_Proc, user: rawptr)
```

- **Layout** stores the rectangle and derives sizes. It does no drawing.
- **Handle** takes one input event and returns what happened (`Moved`, `Activated`, `Changed`, `Ignored`) and the rectangle that needs repainting.
- **Draw** paints only inside the component rectangle and the canvas clip.
- **Parents decide.** Components never call each other. `src/picker` reads actions and updates the other components.

| Component | File | Purpose |
| --- | --- | --- |
| Search field | `search_field.odin` | Single-line input with caret, selection and placeholder |
| Grid | `grid.odin` | Fixed-size cells, keyboard and wheel navigation, row scrolling, selection |
| Tab bar | `tab_bar.odin` | Category icons; jumps the grid to a section |
| Label | `label.odin` | One line of text, clipped with an ellipsis |
| Status bar | `status_bar.odin` | Name and shortcode of the selected item |
| Tone picker | `tone_picker.odin` | Small row of variants for one item (skin tones) |
| Theme | `theme.odin` | Colors, radii, spacing and font sizes for all components |

## 6. Emoji Data

- **Sources:** Unicode `emoji-test.txt` (sequences, groups, names, qualification) and CLDR annotations (keywords). Both are stored in `data/unicode/` with their version in the file name.
- **Generator:** `tools/gen_emoji/` is a small Odin program run by `just gen`. It writes `src/emoji/table_gen.odin`, which is committed.
- **Layout:** flat arrays only. One byte blob holds all UTF-8 sequences, one holds names and keywords, and fixed-size records hold offsets, group, and a skin-tone base index. Fully qualified sequences only.
- **Search:** the query is lowercased and matched against name and keyword words. Ranking: whole word, then word prefix, then substring; ties break by usage count, then table order. One linear scan per key press over ~3,800 records.
- **Font coverage:** emoji the loaded font cannot draw are hidden, so the grid never shows empty boxes.

## 7. Usage & Settings

| File | Content |
| --- | --- |
| `$XDG_STATE_HOME/omoji/usage` | Recent and frequent emoji: index, count, last-used time. Small binary, written atomically after a pick. |
| `$XDG_CACHE_HOME/omoji/fonts` | Font path cache (section 3). |
| `$XDG_CONFIG_HOME/omoji/config` | Default skin tone, grid size, theme. Optional TOML parsed with `onaz:encoding/toml` (`unmarshal` only); defaults apply when missing. |

## 8. Keyboard Model

| Key | Action |
| --- | --- |
| Typing | Edits the search; the grid shows matches |
| Arrows, Page Up/Down, Home/End | Move in the grid |
| Tab / Shift+Tab | Next / previous category |
| Enter | Copy the selected emoji and close |
| Shift+Enter | Open the skin-tone variants of the selected emoji |
| Esc | Clear the search; close when it is empty |

## 9. Flat Package Layout

```
src/
├── main.odin          # CLI entry: --version, --help via onaz:clio zero-alloc parsing
├── gui/               # Thin Wayland host over onaz:platform/linux/wayland and onaz:platform/linux/xkb
├── ui/                # Reusable components over onaz:gfx/canvas and onaz:gfx/text (section 5)
├── emoji/             # Generated table, search, font coverage
├── usage/             # Recent/frequent store
├── trace/             # Per-phase timing, enabled with OMOJI_TRACE=1
└── picker/            # The app: composes ui, owns the event loop and lifetimes
tools/
└── gen_emoji/         # Builds src/emoji/table_gen.odin from data/unicode/
data/
└── unicode/           # emoji-test.txt and CLDR annotations, versioned
vendors/
└── onaz/              # Onaz v0.1.0 submodule (-collection:onaz=vendors/onaz/lib)
```

`src/gui/` wraps `onaz:platform/linux/wayland` and `onaz:platform/linux/xkb` directly instead of `onaz:platform`: it owns the surface, `wl_shm` double-buffers, `wlr-layer-shell` / `xdg_toplevel`, `wp_fractional_scale_v1` + `wp_viewporter`, `wl_surface.damage_buffer`, single-window `flock`/Unix-socket, and clipboard serving until `WL_DATA_SOURCE_EVENT_CANCELLED`. In `v0.1.0`, `onaz:platform` lacks `wlr-layer-shell` and swallows `WL_DATA_SOURCE_EVENT_CANCELLED` instead of surfacing it to exit the serving process.

## 10. Dependencies

- **Build:** Odin `dev-2026-12`+, `just`, `lefthook`.
- **Library:** `vendors/onaz` (`v0.1.0` git submodule, collection `onaz:`). Used minimally: `platform/linux/wayland`, `platform/linux/xkb`, `gfx/canvas`, `gfx/text`, `clio`, `encoding/toml`, and optionally `text/unicode_norm` / `pack/linux`.
- **Runtime, loaded on start:** `libxkbcommon.so.0`, `libfontconfig.so.1`, `libfreetype.so.6`, `libharfbuzz.so.0`. All ship with GNOME and KDE.
- **Fonts:** any color emoji font; Noto Color Emoji is the common default.

## 11. Phased Roadmap

1. **Phase 1 — Onaz wiring & first frame:** build thin `src/gui/` on `onaz:platform/linux/wayland` + `onaz:platform/linux/xkb`, draw with `onaz:gfx/canvas` + `onaz:gfx/text`, parse CLI flags with `onaz:clio`, add `src/trace/` (`OMOJI_TRACE=1`), open a window and draw one screen of emoji, and measure per-step timings and binary size.
2. **Phase 2 — Emoji data & search:** generator, table, search ranking, font coverage filter (optional `onaz:text/unicode_norm` for accented keywords).
3. **Phase 3 — Components:** `src/ui` components and theme over `onaz:gfx/canvas` + `onaz:gfx/text`; damage-rectangle redraws.
4. **Phase 4 — Picker:** compose the picker; keyboard model; copy and serve; single-window toggle.
5. **Phase 5 — Usage & settings:** frequent row, skin-tone default, TOML config file via `onaz:encoding/toml`, font path cache if needed to hold ≤ 20 ms.
6. **Phase 6 — Release:** GNOME shortcut setup, install script (optional `onaz:pack/linux` distro packages), CI release build, budget checks against opaste.
