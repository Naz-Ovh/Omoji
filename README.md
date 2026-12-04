# omoji

A fast, keyboard-driven emoji picker for Wayland, written in Odin.

Press the shortcut, type to search, press Enter, and paste. There is no background daemon: omoji starts when you press the key and exits when you are done.

> **Status:** not yet usable. See the [architecture](docs/ARCHITECTURE.md) and its roadmap.

## Goals

- **First frame in under 20 ms** on one 3 GHz core.
- **0% CPU** while open and idle, and no process at all when closed.
- **Keyboard first:** search, arrows, Tab between categories, Enter to copy.
- **Wayland only on Linux.** No X11 code, fallbacks, or dependencies.

## Build

```sh
just build     # debug binary in build/omoji
just release   # optimized binary
just check     # strict vet gate
just test      # package tests
```
