package usage

import "core:os"
import "core:testing"

@(private)
make_temp_dir :: proc(t: ^testing.T) -> string {
	tmp_root, r_err := os.temp_directory(context.allocator)
	testing.expect_value(t, r_err, nil)
	defer delete(tmp_root)

	dir, d_err := os.make_directory_temp(tmp_root, "omoji-usage-test-*", context.allocator)
	testing.expect_value(t, d_err, nil)
	return dir
}

@(test)
test_load_missing_returns_empty :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}
	path, _ := os.join_path({dir, "missing"}, context.allocator)
	defer delete(path)

	s: Store
	defer destroy(&s)
	err := load(&s, path)
	testing.expect_value(t, err, nil)
	testing.expect_value(t, len(s.entries), 0)
	testing.expect_value(t, count_of(&s, 7), u32(0))
}

@(test)
test_round_trip_and_atomic_save :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}
	path, _ := os.join_path({dir, "nested", "state", "usage"}, context.allocator)
	defer delete(path)
	tmp_path, _ := os.join_path({dir, "nested", "state", "usage.tmp"}, context.allocator)
	defer delete(tmp_path)

	s: Store
	defer destroy(&s)
	record(&s, 10, 100)
	record(&s, 20, 200)
	record(&s, 10, 300)
	record(&s, 30, 250)

	testing.expect_value(t, count_of(&s, 10), u32(2))
	testing.expect_value(t, count_of(&s, 20), u32(1))
	testing.expect_value(t, count_of(&s, 99), u32(0))

	save_err := save_atomic(&s, path)
	testing.expect_value(t, save_err, nil)
	testing.expect(t, !os.exists(tmp_path), "temp file should be renamed away")

	loaded: Store
	defer destroy(&loaded)
	load_err := load(&loaded, path)
	testing.expect_value(t, load_err, nil)
	testing.expect_value(t, len(loaded.entries), 3)
	testing.expect_value(t, count_of(&loaded, 10), u32(2))
	testing.expect_value(t, count_of(&loaded, 20), u32(1))
	testing.expect_value(t, count_of(&loaded, 30), u32(1))

	counts: [35]u32
	fill_counts(&loaded, counts[:])
	testing.expect_value(t, counts[10], u32(2))
	testing.expect_value(t, counts[20], u32(1))
	testing.expect_value(t, counts[30], u32(1))
	testing.expect_value(t, counts[0], u32(0))
}

@(test)
test_top_frequent_ordering :: proc(t: ^testing.T) {
	s: Store
	defer destroy(&s)

	record(&s, 1, 100) // count=1, last=100
	record(&s, 2, 150) // count=2, last=200
	record(&s, 2, 200)
	record(&s, 3, 500) // count=1, last=500
	record(&s, 4, 100) // count=2, last=300
	record(&s, 4, 300)
	record(&s, 5, 50) // count=3, last=50
	record(&s, 5, 50)
	record(&s, 5, 50)

	top: [4]u16
	n := top_frequent(&s, top[:])
	testing.expect_value(t, n, 4)
	testing.expect_value(t, top[0], u16(5)) // count 3
	testing.expect_value(t, top[1], u16(4)) // count 2, last 300
	testing.expect_value(t, top[2], u16(2)) // count 2, last 200
	testing.expect_value(t, top[3], u16(3)) // count 1, last 500

	big: [10]u16
	n_big := top_frequent(&s, big[:])
	testing.expect_value(t, n_big, 5)
	testing.expect_value(t, big[4], u16(1))
}

@(test)
test_load_corrupt_files :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}
	path, _ := os.join_path({dir, "usage"}, context.allocator)
	defer delete(path)

	s: Store
	defer destroy(&s)

	// Too short
	testing.expect_value(t, os.write_entire_file(path, []byte{'O', 'M', 'J'}), nil)
	testing.expect_value(t, load(&s, path), Error(Usage_Error.Invalid_Format))

	// Bad magic
	testing.expect_value(
		t,
		os.write_entire_file(path, []byte{'B', 'A', 'D', '!', 1, 0, 0, 0, 0, 0}),
		nil,
	)
	testing.expect_value(t, load(&s, path), Error(Usage_Error.Invalid_Format))

	// Unsupported version
	testing.expect_value(
		t,
		os.write_entire_file(path, []byte{'O', 'M', 'J', 'U', 2, 0, 0, 0, 0, 0}),
		nil,
	)
	testing.expect_value(t, load(&s, path), Error(Usage_Error.Unsupported_Version))

	// Truncated payload (count = 1, 0 entry bytes)
	testing.expect_value(
		t,
		os.write_entire_file(path, []byte{'O', 'M', 'J', 'U', 1, 0, 1, 0, 0, 0}),
		nil,
	)
	testing.expect_value(t, load(&s, path), Error(Usage_Error.Invalid_Format))
}

@(test)
test_config_parse_clamp_and_defaults :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}
	path, _ := os.join_path({dir, "config"}, context.allocator)
	defer delete(path)

	// Missing file -> defaults
	def := load_config(path)
	exp := default_config()
	testing.expect_value(t, def.skin_tone, exp.skin_tone)
	testing.expect_value(t, def.columns, exp.columns)
	testing.expect_value(t, def.rows, exp.rows)
	testing.expect_value(t, def.cell_px, exp.cell_px)
	testing.expect_value(t, def.theme, exp.theme)
	testing.expect_value(t, len(def.favorites), 0)

	// Partial override
	testing.expect_value(t, os.write_entire_file(path, "columns = 12\ntheme = \"light\"\n"), nil)
	partial := load_config(path)
	testing.expect_value(t, partial.skin_tone, u8(0))
	testing.expect_value(t, partial.columns, i32(12))
	testing.expect_value(t, partial.rows, i32(5))
	testing.expect_value(t, partial.cell_px, i32(42))
	testing.expect_value(t, partial.theme, "light")

	// Out-of-range values clamped
	clamped_src := `
skin_tone = 9
columns = 2
rows = 99
cell_px = 10
theme = "solarized"
`
	testing.expect_value(t, os.write_entire_file(path, clamped_src), nil)
	clamped := load_config(path)
	testing.expect_value(t, clamped.skin_tone, u8(5))
	testing.expect_value(t, clamped.columns, i32(4))
	testing.expect_value(t, clamped.rows, i32(12))
	testing.expect_value(t, clamped.cell_px, i32(28))
	testing.expect_value(t, clamped.theme, "dark")

	// Invalid TOML -> defaults
	testing.expect_value(t, os.write_entire_file(path, "columns = [\n"), nil)
	invalid := load_config(path)
	testing.expect_value(t, invalid.skin_tone, exp.skin_tone)
	testing.expect_value(t, invalid.columns, exp.columns)
	testing.expect_value(t, invalid.rows, exp.rows)
	testing.expect_value(t, invalid.cell_px, exp.cell_px)
	testing.expect_value(t, invalid.theme, exp.theme)
	testing.expect_value(t, len(invalid.favorites), 0)
}

@(test)
test_default_paths :: proc(t: ^testing.T) {
	orig_state, had_state := os.lookup_env("XDG_STATE_HOME", context.allocator)
	orig_cfg, had_cfg := os.lookup_env("XDG_CONFIG_HOME", context.allocator)
	orig_home, had_home := os.lookup_env("HOME", context.allocator)
	defer {
		if had_state {
			_ = os.set_env("XDG_STATE_HOME", orig_state)
			delete(orig_state)
		} else {
			_ = os.unset_env("XDG_STATE_HOME")
		}
		if had_cfg {
			_ = os.set_env("XDG_CONFIG_HOME", orig_cfg)
			delete(orig_cfg)
		} else {
			_ = os.unset_env("XDG_CONFIG_HOME")
		}
		if had_home {
			_ = os.set_env("HOME", orig_home)
			delete(orig_home)
		} else {
			_ = os.unset_env("HOME")
		}
	}

	_ = os.set_env("XDG_STATE_HOME", "/tmp/xdg-state")
	_ = os.set_env("XDG_CONFIG_HOME", "/tmp/xdg-config")
	u_path, u_ok := default_usage_path()
	defer delete(u_path)
	c_path, c_ok := default_config_path()
	defer delete(c_path)
	testing.expect(t, u_ok, "expected usage path")
	testing.expect(t, c_ok, "expected config path")
	testing.expect_value(t, u_path, "/tmp/xdg-state/omoji/usage")
	testing.expect_value(t, c_path, "/tmp/xdg-config/omoji/config")

	_ = os.unset_env("XDG_STATE_HOME")
	_ = os.unset_env("XDG_CONFIG_HOME")
	_ = os.set_env("HOME", "/tmp/fake-home")
	u_home, uh_ok := default_usage_path()
	defer delete(u_home)
	c_home, ch_ok := default_config_path()
	defer delete(c_home)
	testing.expect(t, uh_ok, "expected fallback usage path")
	testing.expect(t, ch_ok, "expected fallback config path")
	testing.expect_value(t, u_home, "/tmp/fake-home/.local/state/omoji/usage")
	testing.expect_value(t, c_home, "/tmp/fake-home/.config/omoji/config")
}

@(test)
test_aliases_and_config_favorites :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}

	// Missing aliases file returns nil.
	missing_path, _ := os.join_path({dir, "aliases"}, context.allocator)
	defer delete(missing_path)
	testing.expect_value(t, len(load_aliases(missing_path)), 0)

	// Parse comments, blanks, uppercase tags, and optional colons.
	raw := `
# Custom aliases
LGTM = 👍
:shipit: = 🚀

badline
`
	testing.expect_value(t, os.write_entire_file(missing_path, raw), nil)
	aliases := load_aliases(missing_path)
	defer destroy_aliases(aliases)
	testing.expect_value(t, len(aliases), 2)
	testing.expect_value(t, aliases[0].tag, "lgtm")
	testing.expect_value(t, aliases[0].value, "👍")
	testing.expect_value(t, aliases[1].tag, "shipit")
	testing.expect_value(t, aliases[1].value, "🚀")

	// Config favorites array round-trips and cleans up without leaks.
	cfg_path, _ := os.join_path({dir, "config"}, context.allocator)
	defer delete(cfg_path)
	testing.expect_value(t, os.write_entire_file(cfg_path, "favorites = [\"❤️\", \"🔥\"]\n"), nil)
	cfg := load_config(cfg_path)
	defer destroy_config(&cfg)
	testing.expect_value(t, len(cfg.favorites), 2)
	testing.expect_value(t, cfg.favorites[0], "❤️")
	testing.expect_value(t, cfg.favorites[1], "🔥")
}
