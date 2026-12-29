package usage

import "core:mem/virtual"
import "core:os"
import toml "onaz:encoding/toml"

// Config holds user preferences loaded from the TOML config file.
Config :: struct {
	skin_tone: u8     `toml:"skin_tone"`,
	columns:   i32    `toml:"columns"`,
	rows:      i32    `toml:"rows"`,
	cell_px:   i32    `toml:"cell_px"`,
	theme:     string `toml:"theme"`,
}

// default_config returns the built-in configuration values.
default_config :: proc() -> Config {
	return Config{
		skin_tone = 0,
		columns   = 8,
		rows      = 5,
		cell_px   = 42,
		theme     = "dark",
	}
}

// load_config parses TOML from path, clamps ranges, and falls back to defaults on error.
load_config :: proc(path: string, allocator := context.allocator) -> Config {
	cfg := default_config()

	data, read_err := os.read_entire_file(path, allocator)
	if read_err != nil {
		return cfg
	}
	defer delete(data, allocator)

	arena: virtual.Arena
	if virtual.arena_init_growing(&arena) != nil {
		return cfg
	}
	defer virtual.arena_destroy(&arena)

	if u_err := toml.unmarshal_string(
		string(data),
		&cfg,
		toml.UNMARSHAL_DEFAULT,
		virtual.arena_allocator(&arena),
	); u_err.kind != .None {
		return default_config()
	}

	return clamp_config(cfg)
}

// default_config_path returns $XDG_CONFIG_HOME/omoji/config or $HOME/.config/omoji/config.
@(require_results)
default_config_path :: proc(allocator := context.allocator) -> (string, bool) {
	return xdg_path("XDG_CONFIG_HOME", ".config", "config", allocator)
}

@(private)
clamp_config :: proc(cfg: Config) -> Config {
	out := cfg
	out.skin_tone = min(out.skin_tone, 5)
	out.columns = clamp(out.columns, 4, 16)
	out.rows = clamp(out.rows, 3, 12)
	out.cell_px = clamp(out.cell_px, 28, 72)
	out.theme = "light" if out.theme == "light" else "dark"
	return out
}
