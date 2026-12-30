# Picker

`omoji` opens a floating, keyboard-driven emoji picker made of separate rounded pieces ("Islands") over a transparent Wayland surface. There is no background daemon: the process launches on demand, shows the first frame, copies the selected emoji, serves the clipboard until ownership moves elsewhere, and exits.

## Layout

All pieces share one vertical surface gradient so they read as cut from the same sheet, separated by `10 px` gaps with `8 px` rounded corners and soft drop shadows:

- **Rail** (left, `56 px` wide): ten stroked `20 px` line icons for every category group (`Frequent`, `Smileys`, `People`, `Animals`, `Food`, `Travel`, `Activities`, `Objects`, `Symbols`, `Flags`), spread evenly. The active group uses the accent fill. While a search query is active, no group is marked.
- **Search bar** (top right, `56 px` high): search icon, live query in `17 px` (or muted placeholder `Search` with a non-blinking accent caret), the selected emoji's capitalized name in `14 px` (muted, right-aligned, max `220 px` wide, ellipsized), and the current skin-tone dot (`22 px` with a thin ring).
- **Grid panel** (center right): `16 px` inner padding around the emoji grid (default `9 × 6` cells of `48 px`, minimum panel width `320 px`). Emoji render at `5/8` of the cell size and stay the same size when selected so each glyph is decoded once per session. When a list spans more than one screen, a `3 px` scroll thumb appears in the right padding. Empty search results display `No emoji for “<query>”`.
- **Tray** (bottom right, `52 px` high): shown only when emoji are collected. Lists the collected emoji (last ones that fit when all 16 cannot fit) followed by an accent `Insert` button with a return icon. Its vertical space is always reserved so the popup never shifts or resizes.

Shadow margins extend `24 px` left/right, `16 px` top, and `40 px` bottom beyond the content area (default content `530 × 448`, full surface `578 × 504`). Input stays restricted to the content area via `wl_surface.set_input_region`, so clicks on shadows reach the window underneath. Clicking the empty reserved tray area closes the popup; clicking a gap between pieces does nothing.

## Controls

| Input | Action |
| :--- | :--- |
| `Super+E` | Toggle the picker (a second launch closes the open window) |
| Typing | Search Unicode 16.0 emoji (supports `:shortcode:`, `_`/`-` delimiters, English plurals, 1-edit typos, and custom aliases) |
| Arrow keys / `Page Up` / `Page Down` / scroll | Move selection; crosses automatically into the next or previous non-empty group at edges (blocked during search) |
| `Home` / `End` | Jump to first or last emoji in the active list |
| `Tab` / `Shift+Tab` | Next or previous category group (clears active search) |
| `Alt+1`–`Alt+9` | Quick-pick the visible emoji (add `Ctrl` to collect into the tray) |
| `Ctrl+Enter` / right-click | Collect the selected emoji into the tray (up to 16) |
| `Backspace` (empty search) | Remove the last collected emoji from the tray |
| `Shift+Enter` / click tone dot | Open or close the global skin-tone row (see [skin-tones.md](skin-tones.md)) |
| `Enter` / left-click / tray `Insert` | Insert the collected tray (or selected emoji) and copy to clipboard |
| `Esc` | Close tone row (restoring previous tone), else clear search, else clear tray, else close |

## Recent Group

The first group (`Frequent`) shows at most one screen (`columns × rows` emoji). Favorites from `~/.config/omoji/config` appear first and count toward that limit. The Recent view never scrolls and never shows a scroll thumb. Full usage counts remain stored in `$XDG_STATE_HOME/omoji/usage` (fallback `~/.local/state/omoji/usage`) and continue to rank search results.

## Themes & Configuration

Configure defaults in `$XDG_CONFIG_HOME/omoji/config` (fallback `~/.config/omoji/config`, TOML):

- `theme`: `"graphite"` (default dark, alias `"dark"`) or `"porcelain"` (light, alias `"light"`). Unknown values fall back to `"graphite"`. The theme never follows the desktop color scheme.
- `columns`: `4`–`16` (default `9`).
- `rows`: `3`–`12` (default `6`).
- `cell_px`: `28`–`72` (default `48`).
- `skin_tone`: `0`–`5` (default `0`), used only until a tone is saved in the tone state file.
- `favorites`: list of up to `16` emoji sequences prepended to the Recent group. An explicit skin-tone modifier on a favorite is preserved across global tone changes.

Custom search tags live in `$XDG_CONFIG_HOME/omoji/aliases` (`tag = emoji`).

## Compositor Notes

- On `xdg_toplevel` compositors (such as GNOME), `omoji` calls `xdg_surface.set_window_geometry` with the content area excluding shadow margins so min/max/configure sizes match the content area.
- On `wlr-layer-shell` compositors (KDE, Hyprland, Sway, Niri), the layer surface uses the full surface size including shadow margins.
- HiDPI fractional scaling (`wp_fractional_scale_v1` + `wp_viewporter`) scales all metrics, shadows, icons, and emoji tiles cleanly at `1×`, `1.25×`, `1.5×`, and `2×`.

See [../ARCHITECTURE.md](../ARCHITECTURE.md) for rendering and component architecture.
