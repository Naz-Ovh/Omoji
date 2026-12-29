# Agent Rules


For the Onaz Library docs use this - https://onaz.naz.ovh/llms.txt. you can keep local cached copy, and after a certain time, make sure you upgrade in a cycle. go for docs first, if from docs, something is not working, then go for then codebase exploring.


## Important Rules — Must Follow

- **Coding Style:** Avoid unnecessary complexity. Never take the short, easy path over a proper implementation. Avoid tricks; implement things properly using structural abstractions rather than random helper functions.
- **Code File Size:** Sweet spot is 300–500 lines; hard cap is 800 lines. When a file exceeds the sweet spot, find logical seams to split it.
- **Feature Implementation:** Focus on what you were asked to build. If a simpler, better, or more modern approach exists, tell the user and ask for permission before switching.
- **Code Documentation:** Prefer one-line comments for functions, methods, classes, and types. Multi-line comments are acceptable for complex items, capped at 5 lines in code files. Put detailed documentation in `docs/code/*.md` and `docs/feature/*.md`.
- **English Clarity:** Write unambiguous English in docs and chat responses. Keep paragraphs short with proper punctuation, sentence breaks, and formatting for an enjoyable reading experience.
- **Refactoring:** Only change what you were asked to change. Never silently modify vulnerabilities, security loopholes, outdated code, or unused code—flag them and ask first.
- **Dependencies:** Never add or install a dependency silently; ask first. Prefer modern toolchains and the latest dependencies over older or slower ones (bleeding-edge or less-stable dependencies are acceptable).
- **Trakit Board:** Always set `--actor` to the coding agent name (`Antigravity`, `codex`, `opencode`, `claude-code`, `commandcode`, etc.), pass `--model <model>` when using CLI, and use `-p OMOJI` (not `--project`). Claim tasks via `trakit task next -p OMOJI --actor <Agent> --model <Model>` or MCP `trakit_query`.

# Performance budget - Must follow

omoji is judged by speed and CPU cost. Every change must keep these, measured on one 3 GHz core:

- **No daemon.** Nothing runs before the shortcut is pressed. The process starts, shows the picker, and exits.
- **Launch to first full frame: ≤ 20 ms.** Decode only the visible emoji for the first frame; decode the rest on demand.
- **0% CPU while open and idle.** Block on the Wayland fd; no timers, polling, or animations.
- **≤ 2 ms CPU per key press,** search included. Holding an arrow key must cost less than opaste.
- **Redraw only what changed.** Components report damage rectangles; moving the selection repaints two cells, not the window.
- **Decode each emoji once per session.** Keep it scaled to the cell size; later draws are plain copies.
- **Measure, don't guess.** Debug builds print per-phase timings (`OMOJI_TRACE=1`). A change that slows a phase must say so with numbers.

# Reusable GUI components - Must follow

- **One component, one file** in `src/ui/` (`search_field.odin`, `grid.odin`, `tab_bar.odin`, …). Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#5-gui-components).
- **Components know nothing about emoji or Wayland.** `src/ui` imports only `onaz:gfx/canvas`, `onaz:gfx/text` and `core:`. The emoji meaning lives in `src/picker`, which composes components.
- **Same shape for every component:** a state struct whose zero value is valid, plus `<name>_layout`, `<name>_handle` (returns an action and a damage rectangle) and `<name>_draw` (draws only inside its rectangle and the canvas clip).
- **No callbacks or vtables between components.** The parent reads returned actions and decides; per-cell drawing uses a plain `proc` parameter.
- **A component is reusable when it can be copied into another project** (opaste, for example) with only its imports.

# ODIN coding rules - Must follow
- **Short-Lived Process & Lean RSS:** omoji has no idle daemon. Allocate the picker's memory in one arena, block on OS events (`epoll`/`poll`), and never poll or sleep-loop. After a copy, destroy the window and arena and keep only the Wayland connection to serve the clipboard; exit when ownership is lost.
- **Wayland-Only Linux & Cross-Platform Split:** Linux backend is strictly Wayland—never add X11 code or bindings. Keep core logic OS-agnostic; isolate OS code behind thin procedural interfaces via `_linux.odin`/`_windows.odin`/`_darwin.odin` suffixes or `#+build` tags.
- **Explicit Allocators & Arenas:** Group lifetimes with `core:mem/virtual` arenas and `context.temp_allocator` (`free_all(context.temp_allocator)` per event/frame). Allocating procs accept `allocator := context.allocator` and pair resources with immediate `defer`. Enable `mem.Tracking_Allocator` under `when ODIN_DEBUG`.
- **Modern 2026 Odin Only:** Target `odin dev-2026-12+`. Use new `core:os` (explicit allocator, returns `os.Error`; never `core:os/old` or `(data, bool)`). Use `#+build`/`#+private`/`#+vet` tags, never `//+`. Ban `do` and `using` statements/params (`using` on struct fields only).
- **Data-Oriented Flat Layouts:** Use flat contiguous storage (`[]T`, `[dynamic]T`, `#soa`, ring buffers, `core:container/small_array`) and generational index handles—never raw pointers into resized arrays or linked lists. Use tagged `union`/`enum` + `switch`, not OOP/vtables.
- **Explicit Errors & Valid Zero-Init:** Make `T{}` a valid initial state. Return named `(value, Error)` or `(value, bool)` and propagate with `or_return`, `or_else`, `or_break`, `or_continue`. Mark fallible/allocating procs `@(require_results)`. Zero hidden control flow or allocations.
- **Idiomatic Style & Exhaustive Switches:** Use `Ada_Case` types, `snake_case` procs/vars/fields/packages, `SCREAMING_SNAKE_CASE` constants, hard tabs, trailing commas on multiline literals, no unnecessary semicolons. Keep `switch` exhaustive on enums/unions (`#partial switch` only when intentional).
- **Mandatory Vet & Test Gate:** Every change must pass `just check` (`odin check` on `src` and on every package below it with `-no-entry-point`, flags `-vet -vet-style -vet-semicolon -vet-tabs -vet-using-param -vet-nil-deref -vet-uninitialized -vet-atomic-access -disallow-do -warnings-as-errors`) and `just test` (`odin test` on every package that has a `*_test.odin` file, same flags plus `-define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true`). The lefthook pre-commit hook enforces both. Release builds use `-o:speed -lto:thin -min-link-libs`.
- **Minimal Dependencies & Strict C FFI:** Prefer `core:` (`core:sys/linux`), `base:`, and lean `vendor:`; never add GTK/Qt/Electron/X11. Isolate `foreign` bindings in dedicated files, convert `cstring`/`[^]T` to Odin `string`/`[]T` at the boundary, prefer `proc "contextless"` callbacks.
- **Verify Local Stdlib & Stay Flat:** Never guess `core:`/`vendor:` signatures—check `/usr/local/Odin/core/` and `/usr/local/Odin/vendor/`. Keep packages flat and single-purpose; implement strictly what the plan specifies without speculative abstractions.
- **Onaz Library (Minimal Footprint):** Use `vendors/onaz` (`-collection:onaz=vendors/onaz/lib`) for `platform/linux/wayland`, `platform/linux/xkb`, `gfx/canvas`, `gfx/text`, `clio`, and `encoding/toml`. Call only the specific procedures needed so Odin dead-strips unused library code. Keep `src/gui/` thin over `onaz:platform/linux/wayland` + `xkb` (for `wlr-layer-shell` and clipboard-cancel exit).

> **Detailed Reference:** Read [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for system design, [`.agents/docs/ODIN_RULES.md`](.agents/docs/ODIN_RULES.md) on any confusion or major decisions, and [`.agents/docs/ODIN_PATTERNS.md`](.agents/docs/ODIN_PATTERNS.md) for 20 hard-scenario standards. Run `just check` and `just test` as the verification gate.
