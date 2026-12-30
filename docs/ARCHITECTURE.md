# Architecture — omoji

omoji is a keyboard-driven emoji picker for Wayland, written in Odin. A shortcut starts it, it shows floating Islands pieces over a transparent surface, and Enter copies the chosen emoji. There is no daemon: the process lives only while it is needed.

---

## 1. Goals & Hard Budgets

Budgets are measured on one 3 GHz core, warm file cache.

| Budget | Target |
| --- | --- |
| Launch to first full frame | ≤ 20 ms |
| CPU while open and idle | 0% |
| CPU per key press, search included | ≤ 2 ms |
| Warm memory (`VmRSS`) | < 10 MB |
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

Steps in order:

| Step | Work | Notes |
| --- | --- | --- |
| 1 | Connect to Wayland, bind globals | Pure-Odin wire client via `onaz:platform/linux/wayland`, no libwayland |
| 2 | Take the lock, read config, tone, aliases, usage | Legacy toned usage entries merge into their base index on load |
| 3 | Resolve font paths | Font path cache (`OMJF\t2`) for `Geist,Inter,sans-serif` and emoji; falls back to transient `libfontconfig.so.1` on miss |
| 4 | Create surface, set geometry & input region, commit | Layer shell uses full surface size; `xdg_toplevel` sets `xdg_surface.set_window_geometry` to the content area |
| 5 | Build coverage mask, filter initial group | Wait for initial `configure` |
| 6 | Layout Islands, mmap `tiles.bin` (v3), draw & commit first frame | Clears surface to transparent, draws shadows, vertical gradient, icons, emoji |

- **Font path cache:** `$XDG_CACHE_HOME/omoji/fonts` (versioned header `OMJF\t2`) stores the UI and emoji font paths with size and mtime. Changing the UI font query invalidates older caches.
- **Tile cache:** `$XDG_CACHE_HOME/omoji/tiles.bin` (`OMJT` v3, max 512 tiles) stores premultiplied emoji tiles keyed by `emoji_px`, `tile_px`, record count, and emoji font fingerprint. Category rail icons are vector strokes and are not cached as tiles.

## 4. Rendering, Shadows & Text

- **Transparent surface:** ARGB8888 double-buffered `wl_shm` buffers with no opaque region. Shadow margins (`left 24`, `right 24`, `top 16`, `bottom 40` logical px) surround the content area (default `530 × 448`, full surface `578 × 504`). Input stays clipped to the content area via `wl_surface.set_input_region`.
- **Single-sheet gradient:** one vertical surface gradient spans the full content height, computed one color per pixel row so every floating piece reads as cut from one sheet.
- **Zero `libm` dependency:** `just release` rejects any binary referencing `libm.so`. Antialiased rounded rectangles, inner edges, circles, shadows (`draw_piece_shadow` using rounded-box SDF with smoothstep falloff, skipping the opaque piece interior), and vector icons (cubic Bézier polylines with `k = 0.55228475`) use only plain arithmetic and `math.sqrt`/`math.floor`/`math.ceil`. `canvas.fill_shadow`, `canvas.fill_rounded_rect`, and `canvas.fill_circle` are intentionally unused because they pull in `expf`/`sincosf`.
- **Text and emoji:** `onaz:gfx/text` loads FreeType and HarfBuzz lazily with `core:dynlib`. It handles `FT_LOAD_COLOR` / `FT_PIXEL_MODE_BGRA` and multi-codepoint emoji sequences (ZWJ, flags, keycaps, skin tones). Emoji draw at `5/8` of the cell size and keep that size when selected.
- **Damage:** every redraw clears the clip to fully transparent, repaints only the damaged rectangles (including `prev_damage` for double-buffered `wl_shm`), and reports them with `wl_surface.damage_buffer`. Moving selection without scrolling repaints the old cell, the new cell, and the search bar's right side.
- **HiDPI:** `wp_fractional_scale_v1` with `wp_viewporter` scales layout metrics, shadow specs, icons, and emoji tiles cleanly at `1×`, `1.25×`, `1.5×`, and `2×`.
- **No animation:** scrolling snaps by row and the caret does not blink.

## 5. GUI Components

Reusable widgets live in `src/ui/`, one file per component. They know nothing about emoji or Wayland and import only `onaz:gfx/canvas`, `onaz:gfx/text`, and `core:`. Components never paint their own island background: `src/picker/draw.odin` clears the clip, paints shadows, and paints each piece's gradient and inner edge underneath the clipped component.

| File | Purpose |
| --- | --- |
| `theme.odin` | `Theme`, `Shadow_Spec`, `Selection_Style`, `theme_graphite`, `theme_porcelain`, `theme_by_name`, `theme_scaled` |
| `draw.odin` | Premultiplied blending, row gradient, antialiased rounded rects, `draw_piece_surface`, `fill_top_highlight`, `fill_circle` |
| `shadow.odin` | Clip-invariant rounded-box drop shadow (`draw_piece_shadow`, `piece_shadow_bounds`) skipping interior pixels |
| `icons.odin` | 12 stroked `20 × 20` vector icons (`Frequent`..`Flags`, `Search`, `Return`) flattened without trig |
| `rail.odin` | Vertical icon rail with `Tab`/`Shift+Tab` cycling, hover, active accent pill (`-1` when search active) |
| `search_field.odin` | Single-line UTF-8 input with placeholder `Search` and non-blinking accent caret |
| `label.odin` | Single-line text with right alignment, first-letter capitalization, and ellipsis truncation |
| `tone_dots.odin` | Single `22 px` skin-tone dot or expanded 6-dot selector row |
| `grid.odin` | Fixed-size cells, keyboard/wheel navigation, boundary actions, cell-only damage |
| `scroll_thumb.odin` | `3 px` rounded scroll thumb in the grid panel's right padding (hidden on single-screen lists) |
| `tray.odin` | Collected emoji strip (shows last items that fit) plus accent `Insert` button |
| `types.odin` | Shared `Rect`, `Size`, `Key`, `Event` union, and rect helpers |

## 6. Emoji Data

- **Sources:** Unicode `emoji-test.txt` (sequences, groups, names, qualification) and CLDR annotations (keywords) in `data/unicode/`.
- **Generator:** `tools/gen_emoji/` (`just gen`) writes `src/emoji/table_gen.odin`.
- **Layout:** flat contiguous arrays (`SEQ_BLOB`, `TEXT_BLOB`, `RECORDS`) with `base_index`, `has_skin_tones`, `apply_tone`, and `find_by_seq` (VS16-normalized).
- **Search:** splits on whitespace, `:`, `_`, and `-`; handles English plural stemming, 1-edit Damerau-Levenshtein fuzzy fallback, and custom aliases. Ranks whole word, prefix, substring, alias, then usage count and table order.
- **Font coverage:** hides emoji unsupported by the loaded emoji font.

## 7. Config & State Files

| File | Content |
| --- | --- |
| `$XDG_CONFIG_HOME/omoji/config` | TOML: `theme` (`graphite`/`porcelain`, aliases `dark`/`light`), `columns` (`9`), `rows` (`6`), `cell_px` (`48`), `skin_tone` (`0`–`5`), `favorites` |
| `$XDG_CONFIG_HOME/omoji/aliases` | Custom search tags (`tag = emoji`) |
| `$XDG_STATE_HOME/omoji/usage` | Binary usage history (`OMJU`): index, count, last-used timestamp, recorded under base emoji index |
| `$XDG_STATE_HOME/omoji/tone` | Global skin tone: one digit `0`–`5` and `\n`, written atomically on change |
| `$XDG_CACHE_HOME/omoji/fonts` | Versioned font path cache (`OMJF\t2`) for `Geist,Inter,sans-serif` and emoji |
| `$XDG_CACHE_HOME/omoji/tiles.bin` | Premultiplied emoji tile cache (`OMJT` v3, max 512 tiles) |

## 8. Keyboard Model

| Key | Action |
| --- | --- |
| Typing | Edits the search; rail active mark clears |
| Arrows, `Page Up`/`Down`, `Home`/`End` | Move in the grid; crosses into adjacent non-empty group at edges (blocked during search) |
| `Tab` / `Shift+Tab` | Next / previous category group |
| `Alt+1`–`Alt+9` | Quick-pick visible emoji (`Ctrl` collects into tray) |
| `Ctrl+Enter` / right-click | Collect selected emoji into tray (up to 16) |
| `Backspace` (empty search) | Remove last collected emoji from tray |
| `Shift+Enter` | Toggle global 6-dot skin-tone row (`Left`/`Right` wraps, `Enter` inserts, `Ctrl+Enter` collects & closes, `Esc` restores without saving, other key keeps & runs normally) |
| `Enter` / tray `Insert` | Copy collected tray (or selected emoji) and close |
| `Esc` | Close tone row (revert), else clear search, else clear tray, else close |

## 9. Flat Package Layout

```
src/
├── main.odin          # CLI entry: setup, uninstall, --version, --help via onaz:clio
├── gui/               # Thin Wayland host (margins, window geometry, input region, shm, clipboard)
├── ui/                # Reusable Islands components over onaz:gfx/canvas and onaz:gfx/text
├── emoji/             # Generated table, search, font coverage, base_index
├── usage/             # Config, aliases, usage store (merge_with_mapper), tone file
├── trace/             # Per-phase timing, enabled with OMOJI_TRACE=1
├── setup/             # Desktop shortcut setup/uninstall and embedded GNOME Shell bridge
└── picker/            # App composition (picker.odin, events.odin, draw.odin, run.odin, tiles.odin, font_cache_linux.odin, dbus_bridge_linux.odin)
platforms/
└── gnome/             # TypeScript GNOME Shell extension (org.omoji.Bridge)
tools/
├── gen_emoji/         # Builds src/emoji/table_gen.odin from data/unicode/
└── pack_omoji/        # Builds Linux packages into build/pkg/ via onaz:pack
vendors/
└── onaz/              # Onaz v0.1.0 submodule (-collection:onaz=vendors/onaz/lib)
```

## 10. Dependencies

- **Build:** Odin `dev-2026-12+`, `just`, `lefthook`, Node.js (`20.19+` / `22.12+` for `platforms/gnome`), `patchelf`.
- **Library:** `vendors/onaz` (`v0.1.0` git submodule, collection `onaz:`). Used minimally: `platform/linux/wayland`, `platform/linux/xkb`, `gfx/canvas`, `gfx/text`, `clio`, `encoding/toml`, `pack`.
- **Runtime, loaded lazily:** `libxkbcommon.so.0`, `libfontconfig.so.1` (cache miss only), `libfreetype.so.6`, `libharfbuzz.so.0`.
- **Fonts:** `Geist,Inter,sans-serif` for UI text, plus any color emoji font (`Noto Color Emoji` default).
