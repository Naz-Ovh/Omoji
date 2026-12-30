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
	testing.expect_value(t, partial.rows, i32(6))
	testing.expect_value(t, partial.cell_px, i32(48))
	testing.expect_value(t, partial.theme, "porcelain")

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
	testing.expect_value(t, clamped.theme, "graphite")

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

@(test)
test_config_theme_aliases :: proc(t: ^testing.T) {
	cases := [?]struct {
		raw:  string,
		want: string,
	}{
		{"graphite", "graphite"},
		{"dark", "graphite"},
		{"porcelain", "porcelain"},
		{"light", "porcelain"},
		{"unknown", "graphite"},
		{"", "graphite"},
	}
	for c in cases {
		cfg := default_config()
		cfg.theme = c.raw
		out := clamp_config(cfg)
		testing.expect_value(t, out.theme, c.want)
	}
}

@(test)
test_tone_persistence_and_validation :: proc(t: ^testing.T) {
	dir := make_temp_dir(t)
	defer {
		_ = os.remove_all(dir)
		delete(dir)
	}
	path, _ := os.join_path({dir, "nested", "tone"}, context.allocator)
	defer delete(path)
	tmp_path, _ := os.join_path({dir, "nested", "tone.tmp"}, context.allocator)
	defer delete(tmp_path)

	// Missing file -> (0, false)
	tone, ok := load_tone(path)
	testing.expect_value(t, tone, u8(0))
	testing.expect(t, !ok, "missing tone file should return ok=false")

	// Round-trip 0..5 verifying exact 2-byte "<d>\n" content on disk.
	for d in u8(0) ..= u8(5) {
		testing.expect_value(t, save_tone_atomic(path, d), nil)
		testing.expect(t, !os.exists(tmp_path), "temp tone file should be renamed away")

		raw, r_err := os.read_entire_file(path, context.allocator)
		testing.expect_value(t, r_err, nil)
		testing.expect_value(t, len(raw), 2)
		testing.expect_value(t, raw[0], '0' + d)
		testing.expect_value(t, raw[1], '\n')
		delete(raw)

		loaded, l_ok := load_tone(path)
		testing.expect(t, l_ok, "expected valid tone file")
		testing.expect_value(t, loaded, d)
	}

	// Accept bare single digit and CRLF.
	testing.expect_value(t, os.write_entire_file(path, "4"), nil)
	loaded_bare, ok_bare := load_tone(path)
	testing.expect(t, ok_bare)
	testing.expect_value(t, loaded_bare, u8(4))

	testing.expect_value(t, os.write_entire_file(path, "3\r\n"), nil)
	loaded_crlf, ok_crlf := load_tone(path)
	testing.expect(t, ok_crlf)
	testing.expect_value(t, loaded_crlf, u8(3))

	// Invalid contents must return (0, false).
	invalids := [?]string{"", "6\n", "-1\n", "10\n", "abc\n", " 2\n", "2 \n", "2\n\n"}
	for bad in invalids {
		testing.expect_value(t, os.write_entire_file(path, bad), nil)
		v, v_ok := load_tone(path)
		testing.expect_value(t, v, u8(0))
		testing.expect(t, !v_ok, "invalid tone content should return ok=false")
	}
}

@(test)
test_default_tone_path :: proc(t: ^testing.T) {
	orig_state, had_state := os.lookup_env("XDG_STATE_HOME", context.allocator)
	orig_home, had_home := os.lookup_env("HOME", context.allocator)
	defer {
		if had_state {
			_ = os.set_env("XDG_STATE_HOME", orig_state)
			delete(orig_state)
		} else {
			_ = os.unset_env("XDG_STATE_HOME")
		}
		if had_home {
			_ = os.set_env("HOME", orig_home)
			delete(orig_home)
		} else {
			_ = os.unset_env("HOME")
		}
	}

	_ = os.set_env("XDG_STATE_HOME", "/tmp/xdg-state")
	p, ok := default_tone_path()
	defer delete(p)
	testing.expect(t, ok, "expected tone path from XDG_STATE_HOME")
	testing.expect_value(t, p, "/tmp/xdg-state/omoji/tone")

	_ = os.unset_env("XDG_STATE_HOME")
	_ = os.set_env("HOME", "/tmp/fake-home")
	p_home, ok_home := default_tone_path()
	defer delete(p_home)
	testing.expect(t, ok_home, "expected fallback tone path from HOME")
	testing.expect_value(t, p_home, "/tmp/fake-home/.local/state/omoji/tone")
}

@(test)
test_merge_with_mapper :: proc(t: ^testing.T) {
	s: Store
	defer destroy(&s)

	// Map indices 11 and 12 into base 10; 20 stays unique; 31 and 32 collapse into 30 and saturate.
	s.entries = make([dynamic]Usage_Entry, 0, 6)
	append(&s.entries, Usage_Entry{index = 10, count = 2, last_used = 100})
	append(&s.entries, Usage_Entry{index = 20, count = 5, last_used = 50})
	append(&s.entries, Usage_Entry{index = 11, count = 3, last_used = 400})
	append(&s.entries, Usage_Entry{index = 12, count = 4, last_used = 200})
	append(&s.entries, Usage_Entry{index = 31, count = max(u32) - 2, last_used = 300})
	append(&s.entries, Usage_Entry{index = 32, count = 10, last_used = 350})

	// nil mapper is a no-op.
	merge_with_mapper(&s, nil)
	testing.expect_value(t, len(s.entries), 6)

	mapper := proc(idx: u16) -> u16 {
		switch idx {
		case 11, 12:
			return 10
		case 31, 32:
			return 30
		}
		return idx
	}

	merge_with_mapper(&s, mapper)
	testing.expect_value(t, len(s.entries), 3)
	testing.expect_value(t, s.entries[0], Usage_Entry{index = 10, count = 9, last_used = 400})
	testing.expect_value(t, s.entries[1], Usage_Entry{index = 20, count = 5, last_used = 50})
	testing.expect_value(t, s.entries[2], Usage_Entry{index = 30, count = max(u32), last_used = 350})
}
