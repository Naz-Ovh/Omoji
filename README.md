<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/brand/banner-dark.png">
    <img src="docs/brand/banner-light.png" alt="omoji — Easy emoji picker." width="100%">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/github/v/release/Naz-Ovh/Omoji?style=flat-square&color=16a34a&labelColor=18181b&label=release&logo=github&logoColor=white" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/Linux-Wayland-f59e0b?style=flat-square&labelColor=18181b&logo=linux&logoColor=white" alt="Linux Wayland">
  <a href="https://odin-lang.org"><img src="https://img.shields.io/badge/written%20in-Odin-3882d2?style=flat-square&labelColor=18181b" alt="Written in Odin"></a>
</p>

<p align="center">
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/badge/Debian-.deb-f59e0b?style=flat-square&labelColor=18181b&logo=debian&logoColor=white" alt="Download .deb"></a>
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/badge/Fedora-.rpm-f59e0b?style=flat-square&labelColor=18181b&logo=fedora&logoColor=white" alt="Download .rpm"></a>
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/badge/Arch-.pkg.tar.zst-f59e0b?style=flat-square&labelColor=18181b&logo=archlinux&logoColor=white" alt="Download .pkg.tar.zst"></a>
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/badge/Tarball-.tar.zst-f59e0b?style=flat-square&labelColor=18181b&logo=linux&logoColor=white" alt="Download .tar.zst"></a>
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest"><img src="https://img.shields.io/badge/Installer-.run-f59e0b?style=flat-square&labelColor=18181b&logo=gnubash&logoColor=white" alt="Download .run"></a>
  <a href="https://github.com/Naz-Ovh/Omoji/releases/latest/download/omoji-linux-amd64"><img src="https://img.shields.io/badge/Binary-amd64-f59e0b?style=flat-square&labelColor=18181b&logo=linux&logoColor=white" alt="Download linux-amd64 binary"></a>
</p>

<p align="center"><b>A blazingly fast, keyboard-driven emoji picker for Wayland, written in Odin.</b></p>

Press **Super+E**, search, hit **Enter**, and move on. There is no background daemon: `omoji` launches on demand, shows floating Islands pieces over a transparent surface in under `20 ms`, and exits when you are done.

<p align="center">
  <img src="docs/screenshots/graphite.webp" alt="The omoji popup in the dark Graphite theme, showing recent emoji" width="49%">
  <img src="docs/screenshots/porcelain.webp" alt="The omoji popup in the light Porcelain theme, showing recent emoji" width="49%">
</p>
<p align="center">Two themes: Graphite, the default, and Porcelain.</p>

<p align="center">
  <img src="docs/screenshots/collect.webp" alt="A search for heart, with three collected emoji and the Insert button below the grid" width="49%">
  <img src="docs/screenshots/skin-tone.webp" alt="The skin tone row in the search bar, with every person in the grid shown in the chosen tone" width="49%">
</p>
<p align="center">Collect several emoji and insert them together, or change the skin tone of all of them at once.</p>

## Get started

Install the latest release with one command:

```sh
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh
```

The installer downloads the latest `linux-amd64` release, installs it to `~/.local/bin/omoji`, and runs `omoji setup` automatically:

- **GNOME (Wayland):** binds **Super+E** and installs the embedded `omoji@omoji` Shell extension for direct emoji insertion and snappy popup transitions. Log out and back in once so GNOME Shell loads it.
- **KDE, Hyprland, Sway, Niri:** run `omoji setup` to configure or print the ready-to-paste keybinding snippet for your desktop.

Pass flags to the installer after `sh -s --`:

```sh
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh -s -- --system
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh -s -- --version 1.0.0
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh -s -- --uninstall
```

## Usage

| Input | Action |
| :--- | :--- |
| `Super+E` | Toggle the picker |
| Type | Search 3,781 Unicode 16.0 emoji (supports `:shortcode:`, plurals, 1-edit typos, and custom aliases) |
| Arrow keys / scroll | Move selection; crosses automatically into the next/previous group at list edges |
| `Tab` / `Shift+Tab` | Switch category groups on the left icon rail |
| `Alt+1`–`Alt+9` | Quick-pick visible emoji (add `Ctrl` to collect into the tray) |
| `Shift+Enter` / click tone dot | Open the global skin-tone row (`Left`/`Right` wraps, `Enter` inserts, `Esc` reverts) |
| `Ctrl+Enter` / right-click | Collect emoji into the bottom tray (up to 16) |
| `Backspace` (empty search) | Remove the last collected emoji from the tray |
| `Enter` / left-click / `Insert` | Insert the collected tray or selected emoji (and copy to clipboard) |
| `Esc` | Close tone row (revert), then clear search, then clear tray, then close |
| Click empty tray area | Close the popup |

The **Recent** group shows at most one screen (`columns × rows` emoji, favorites first) and never scrolls. One global skin tone applies to the whole popup and is remembered between launches. See [docs/feature/picker.md](docs/feature/picker.md) and [docs/feature/skin-tones.md](docs/feature/skin-tones.md) for details.

## Configuration

Optional config files:

- `~/.config/omoji/config` — TOML (respects `XDG_CONFIG_HOME`):
  ```toml
  theme = "graphite"   # "graphite" (alias "dark") or "porcelain" (alias "light")
  columns = 9          # 4..16
  rows = 6             # 3..12
  cell_px = 48         # 28..72
  skin_tone = 0        # 0..5, used until a tone is saved
  favorites = ["🔥", "👍"]
  ```
- `~/.config/omoji/aliases` — custom search tags (`lgtm = 👍`, `shipit = 🚀`)

State files (respects `XDG_STATE_HOME`, fallback `~/.local/state/omoji/`):

- `usage` — binary selection counts and timestamps (stored under base emoji index)
- `tone` — remembered global skin tone (`0`–`5` followed by newline)

Desktop integration commands:

```sh
omoji setup             # bind Super+E and install GNOME extension (if on GNOME)
omoji setup --remove    # undo shortcut and remove GNOME extension
omoji uninstall         # remove shortcut, extension, and installed binary
omoji uninstall --purge # also remove config, usage history, and caches
omoji --version         # print installed version
```

## Performance

Measured on `wayland-0` (`-o:speed -lto:thin`):

| Metric | Measured | Budget |
| :--- | ---: | ---: |
| Warm launch to first frame (1×, 12 runs, cached tiles) | `8.38 ms` median (`7.71–11.63 ms`) | `≤ 20 ms` |
| Search key CPU at 1× (slowest key median, `"hand"` + redraw) | `0.68 ms` (`0.70 ms` after move) | `≤ 1 ms` |
| Search key CPU at 2× (slowest key median, `"hand"` + redraw) | `1.90 ms` (`1.92 ms` after move) | `≤ 2 ms` |
| Warm memory (`VmRSS` / `RssAnon`) | `9.48 MB` / `0.99 MB` | `< 10 MB` |
| Idle CPU while open | `0.00%` | `0%` |
| Release binary (`ldd`: `libc.so.6` only) | `1.38 MB` | — |

## Build from source

Requirements: Odin (`dev-2026-12+`), `just`, Node.js (`20.19+` or `22.12+` for `platforms/gnome`), `lld` / `clang` (for `-lto:thin`), and `patchelf`.

```sh
just check     # strict vet check on every package
just test      # run all package tests with memory tracking
just build     # debug binary in build/omoji
just release   # optimized binary in build/omoji (libm stripped)
just install   # release build, install to ~/.local/bin, run omoji setup
just package   # build .deb, .rpm, .pkg.tar.zst, .tar.zst, .run, and install.sh in build/pkg/
just clean     # remove build/ and dist/
```

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for system design and component details.

## Uninstall

```sh
omoji uninstall           # removes shortcut, GNOME extension, and installed binary
omoji uninstall --purge   # also removes config, usage history, and caches
```

For distro-managed packages (`.deb`, `.rpm`, `.pkg.tar.zst`), `omoji uninstall` removes desktop integration and prints the exact `sudo apt` / `sudo dnf` / `sudo pacman` command (or runs it automatically if invoked with `sudo`):

- **Debian / Ubuntu (`.deb`):** `sudo apt remove omoji` (runs `omoji setup --remove` automatically via `prerm`)
- **Arch Linux (`.pkg.tar.zst`):** `sudo pacman -R omoji` (runs `omoji setup --remove` automatically via `pre_remove`)
- **Fedora / RHEL (`.rpm`):** `omoji setup --remove && sudo dnf remove omoji`

You can also uninstall via `install.sh`:

```sh
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh -s -- --uninstall
curl -fsSL https://github.com/Naz-Ovh/Omoji/releases/latest/download/install.sh | sh -s -- --system --uninstall
```
