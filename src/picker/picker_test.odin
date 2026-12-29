package picker

import "core:os"
import "core:testing"
import "onaz:platform/linux/xkb"

import "../emoji"
import "../gui"
import "../ui"
import "../usage"

@(private)
init_test_picker :: proc(p: ^Picker) {
	cfg := usage.default_config()
	picker_init_state(p, cfg, context.allocator)
	w, h := picker_logical_size(cfg)
	picker_layout(p, w, h, 1000)
}

@(test)
test_init_and_layout_populates_emojis :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	testing.expect(t, len(p.filtered) > 0, "expected initial emoji list to be populated")
	testing.expect_value(t, p.grid.selected, 0)
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)
	testing.expect(t, p.width > 0 && p.height > 0, "expected positive layout dimensions")
}

@(test)
test_search_and_escape_behavior :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	initial_len := len(p.filtered)
	act := picker_handle_event(&p, ui.Text_Event{text = "wave"})
	testing.expect_value(t, act.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, len(p.filtered) > 0 && len(p.filtered) < initial_len, "expected filtered subset for 'wave'")
	testing.expect_value(t, ui.search_field_text(&p.search), "wave")

	esc1 := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc1.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, ui.search_field_text(&p.search), "")

	esc2 := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc2.kind, Picker_Action_Kind.Close)
}

@(test)
test_arrow_move_minimal_damage :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	testing.expect(t, len(p.filtered) > p.grid.cols, "need at least two rows for Down move")

	act_r := picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, act_r.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !act_r.full_redraw, "Right move must not trigger full redraw")
	testing.expect_value(t, p.grid.selected, 1)
	testing.expect(t, act_r.damage_count >= 2 && act_r.damage_count <= 3, "expected 2 cell rects plus optional status rect")
	for i in 0 ..< act_r.damage_count {
		r := act_r.damage[i]
		is_full := r.x == 0 && r.y == 0 && r.w == p.width && r.h == p.height
		testing.expect(t, !is_full, "Right move damage must not cover the whole window")
	}

	act_d := picker_handle_event(&p, ui.Key_Event{key = .Down})
	testing.expect_value(t, act_d.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !act_d.full_redraw, "Down move must not trigger full redraw")
	testing.expect_value(t, p.grid.selected, 1 + p.grid.cols)
	for i in 0 ..< act_d.damage_count {
		r := act_d.damage[i]
		is_full := r.x == 0 && r.y == 0 && r.w == p.width && r.h == p.height
		testing.expect(t, !is_full, "Down move damage must not cover the whole window")
	}
}

@(test)
test_tab_cycles_groups :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	start_group := p.active_group
	act_next := picker_handle_event(&p, ui.Key_Event{key = .Tab})
	testing.expect_value(t, act_next.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, p.active_group != start_group, "Tab should advance active group")

	act_prev := picker_handle_event(&p, ui.Key_Event{key = .Back_Tab})
	testing.expect_value(t, act_prev.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, start_group)
}

@(test)
test_tone_picker_and_copy :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	_ = picker_handle_event(&p, ui.Text_Event{text = "thumbs up"})
	found_idx := -1
	for idx, i in p.filtered {
		if emoji.has_skin_tones(idx) {
			found_idx = i
			break
		}
	}
	testing.expect(t, found_idx >= 0, "expected a skin-tonable emoji for 'thumbs up'")
	p.grid.selected = found_idx

	open_act := picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	testing.expect_value(t, open_act.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, p.tone_picker.open, "Shift_Enter should open tone picker")
	testing.expect(t, p.tone_count > 1, "tone picker should contain multiple variants")

	move_act := picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, move_act.kind, Picker_Action_Kind.Redraw)
	expected_idx := p.tone_indices[p.tone_picker.selected]

	pick_act := picker_handle_event(&p, ui.Key_Event{key = .Enter})
	testing.expect_value(t, pick_act.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, pick_act.copy_index, expected_idx)
	testing.expect(t, !p.tone_picker.open, "tone picker should close after picking")
}

@(test)
test_enter_returns_copy :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	expected := p.filtered[0]
	act := picker_handle_event(&p, ui.Key_Event{key = .Enter})
	testing.expect_value(t, act.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, act.copy_index, expected)
}

@(test)
test_translate_gui_event :: proc(t: ^testing.T) {
	buf: [16]u8

	ev, is_close, ok := translate_gui_event(gui.Key_Event{sym = xkb.KEY_RIGHT}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Right)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_TAB}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Tab)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_ISO_LEFT_TAB}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Back_Tab)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_RETURN}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Enter)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_RETURN, mods = {.Shift}}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Shift_Enter)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_BACKSPACE}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Backspace)

	ev, is_close, ok = translate_gui_event(gui.Key_Event{sym = xkb.KEY_ESCAPE}, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Key_Event).key, ui.Key.Escape)

	txt := gui.Key_Event{sym = 'a', utf8_len = 1}
	txt.utf8_buf[0] = 'a'
	ev, is_close, ok = translate_gui_event(txt, &buf)
	testing.expect(t, ok && !is_close)
	testing.expect_value(t, ev.(ui.Text_Event).text, "a")

	ctrl_txt := txt
	ctrl_txt.mods = {.Ctrl}
	_, is_close, ok = translate_gui_event(ctrl_txt, &buf)
	testing.expect(t, !ok && !is_close, "Ctrl+key text must be ignored")
}

@(test)
test_font_cache_roundtrip :: proc(t: ^testing.T) {
	src := Font_Cache{
		ui = Cached_Font{
			path     = "/usr/share/fonts/NotoSans-Regular.ttf",
			index    = 0,
			size     = 512345,
			mtime_ns = 1700000000123456789,
		},
		emoji = Cached_Font{
			path     = "/usr/share/fonts/NotoColorEmoji.ttf",
			index    = 1,
			size     = 10485760,
			mtime_ns = 1700000001987654321,
		},
	}
	text, fok := format_font_cache(src, context.allocator)
	testing.expect(t, fok, "expected format_font_cache to succeed")
	defer delete(text)

	parsed, pok := parse_font_cache(text)
	testing.expect(t, pok, "expected parse_font_cache to succeed")
	testing.expect_value(t, parsed.ui.path, src.ui.path)
	testing.expect_value(t, parsed.ui.index, src.ui.index)
	testing.expect_value(t, parsed.ui.size, src.ui.size)
	testing.expect_value(t, parsed.ui.mtime_ns, src.ui.mtime_ns)
	testing.expect_value(t, parsed.emoji.path, src.emoji.path)
	testing.expect_value(t, parsed.emoji.index, src.emoji.index)
	testing.expect_value(t, parsed.emoji.size, src.emoji.size)
	testing.expect_value(t, parsed.emoji.mtime_ns, src.emoji.mtime_ns)

	_, bad_ok := parse_font_cache("invalid")
	testing.expect(t, !bad_ok, "malformed font cache must fail to parse")
}

@(test)
test_tile_cache_disk_roundtrip_and_invalidation :: proc(t: ^testing.T) {
	tmp_dir, d_err := os.make_directory_temp("", "omoji-tile-test-*", context.allocator)
	testing.expect_value(t, d_err, nil)
	defer {
		_ = os.remove_all(tmp_dir)
		delete(tmp_dir)
	}
	cache_path, p_err := os.join_path({tmp_dir, "tiles.bin"}, context.allocator)
	testing.expect_value(t, p_err, nil)
	defer delete(cache_path)

	fp := Font_Fingerprint{size = 11020136, mtime_ns = 1766061656000000000}
	ecount := emoji.count()

	w_cache: Tile_Cache
	tiles_init(&w_cache, ecount, 42, 26, 12, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(w_cache.slots)
		tiles_destroy(&w_cache)
	}
	// Populate 2 synthetic session tiles (slot 0 and first tab slot).
	for slot_idx, k in ([2]int{0, ecount}) {
		off := u32(len(w_cache.session_pixels))
		for p in 0 ..< 4 {
			append(&w_cache.session_pixels, u32(0xFF000000 | ((k + 1) << 16) | p))
		}
		w_cache.slots[slot_idx] = Tile_Slot{off = off, w = 2, h = 2, source = .Session}
		w_cache.cached_count += 1
		w_cache.dirty = true
	}
	tiles_save_atomic(&w_cache, cache_path)
	testing.expect(t, !w_cache.dirty, "dirty flag must clear after save")

	// Matching fingerprint + sizes loads directly from mmap'd disk cache.
	r_cache: Tile_Cache
	tiles_init(&r_cache, ecount, 42, 26, 12, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(r_cache.slots)
		tiles_destroy(&r_cache)
	}
	testing.expect_value(t, r_cache.slots[0].source, Tile_Source.Disk)
	testing.expect_value(t, r_cache.slots[ecount].source, Tile_Source.Disk)
	p0, w0, h0, ok0 := tiles_get_or_decode(&r_cache, nil, 0, "", 26, 2)
	testing.expect(t, ok0 && w0 == 2 && h0 == 2 && len(p0) == 4)
	testing.expect_value(t, p0[0], u32(0xFF010000))
	testing.expect_value(t, p0[3], u32(0xFF010003))
	p1, w1, h1, ok1 := tiles_get_or_decode(&r_cache, nil, ecount, "", 12, 2)
	testing.expect(t, ok1 && w1 == 2 && h1 == 2 && len(p1) == 4)
	testing.expect_value(t, p1[2], u32(0xFF020002))

	// Changed font mtime invalidates cache cleanly.
	stale_fp := Font_Fingerprint{size = fp.size, mtime_ns = fp.mtime_ns + 1}
	s_cache: Tile_Cache
	tiles_init(&s_cache, ecount, 42, 26, 12, stale_fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(s_cache.slots)
		tiles_destroy(&s_cache)
	}
	testing.expect_value(t, s_cache.slots[0].source, Tile_Source.None)
	testing.expect_value(t, len(s_cache.disk_map), 0)

	// Changed emoji_px invalidates cache cleanly.
	z_cache: Tile_Cache
	tiles_init(&z_cache, ecount, 42, 28, 12, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(z_cache.slots)
		tiles_destroy(&z_cache)
	}
	testing.expect_value(t, z_cache.slots[0].source, Tile_Source.None)
	testing.expect_value(t, len(z_cache.disk_map), 0)
}

@(test)
test_pack_staging_pop_clear_and_commit :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	first := p.filtered[0]
	second := p.filtered[1]

	// Ctrl+Enter stages the selected emoji without closing.
	act1 := picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, act1.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, p.pack[0], first)
	testing.expect(t, act1.damage_count >= 1)

	// Move right and right-click stages the second emoji.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	cell_r, ok := ui.grid_cell_rect(&p.grid, 1)
	testing.expect(t, ok)
	act2 := picker_handle_event(&p, ui.Pointer_Click{x = cell_r.x + 4, y = cell_r.y + 4, button = ui.BTN_RIGHT})
	testing.expect_value(t, act2.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 2)
	testing.expect_value(t, p.pack[1], second)

	// Backspace while search has text edits search, not pack.
	_ = picker_handle_event(&p, ui.Text_Event{text = "a"})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Backspace})
	testing.expect_value(t, ui.search_field_text(&p.search), "")
	testing.expect_value(t, p.pack_count, 2)

	// Backspace on empty search pops last staged emoji.
	pop_act := picker_handle_event(&p, ui.Key_Event{key = .Backspace})
	testing.expect_value(t, pop_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, p.pack[0], first)

	// Stage second again and commit with Enter.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, p.pack_count, 2)

	copy_act := picker_handle_event(&p, ui.Key_Event{key = .Enter})
	testing.expect_value(t, copy_act.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, copy_act.copy_count, 2)
	testing.expect_value(t, copy_act.copy_indices[0], first)
	testing.expect_value(t, copy_act.copy_indices[1], p.filtered[1])

	// Escape clears pack before closing.
	esc_pack := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc_pack.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 0)

	esc_close := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc_close.kind, Picker_Action_Kind.Close)
}

@(test)
test_cross_group_boundary_switching :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	// Starts in Smileys (frequent is empty).
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)

	// Jump to last row col 2 and press Down -> advances to People, row 0 col 2.
	cols := p.grid.cols
	last_row_start := ((len(p.filtered) - 1) / cols) * cols
	target_col := min(2, len(p.filtered) - 1 - last_row_start)
	ui.grid_select(&p.grid, last_row_start + target_col)

	down_act := picker_handle_event(&p, ui.Key_Event{key = .Down})
	testing.expect_value(t, down_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.People)
	testing.expect_value(t, p.grid.selected, min(target_col, len(p.filtered) - 1))

	// Pressing Up from row 0 switches back to Smileys on the last row preserving column.
	up_act := picker_handle_event(&p, ui.Key_Event{key = .Up})
	testing.expect_value(t, up_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)
	expected_back := min(last_row_start + target_col, len(p.filtered) - 1)
	testing.expect_value(t, p.grid.selected, expected_back)

	// Pressing Right on the very last item advances to People at index 0.
	ui.grid_select(&p.grid, len(p.filtered) - 1)
	right_act := picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, right_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.People)
	testing.expect_value(t, p.grid.selected, 0)

	// Pressing Left at index 0 goes back to Smileys at the last item.
	left_act := picker_handle_event(&p, ui.Key_Event{key = .Left})
	testing.expect_value(t, left_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)
	testing.expect_value(t, p.grid.selected, len(p.filtered) - 1)

	// Active search query blocks cross-group boundary switching.
	_ = picker_handle_event(&p, ui.Text_Event{text = "grinning"})
	blocked := picker_handle_event(&p, ui.Key_Event{key = .Up})
	testing.expect_value(t, blocked.kind, Picker_Action_Kind.None)
	testing.expect_value(t, ui.search_field_text(&p.search), "grinning")
}

@(test)
test_quick_pick_and_favorites :: proc(t: ^testing.T) {
	p: Picker
	favs := [?]string{"🔥", "👍"}
	cfg := usage.default_config()
	cfg.favorites = favs[:]
	picker_init_state(&p, cfg, context.allocator)
	defer picker_destroy_state(&p)
	picker_refresh_usage(&p)
	picker_refilter(&p)
	w, h := picker_logical_size(cfg)
	picker_layout(&p, w, h, 1000)

	testing.expect_value(t, p.active_group, emoji.Group.Frequent)
	testing.expect_value(t, len(p.filtered), 2)
	testing.expect_value(t, emoji.seq(p.filtered[0]), "🔥")
	testing.expect_value(t, emoji.seq(p.filtered[1]), "👍")

	// Alt+2 quick-picks the 2nd visible emoji (👍).
	qp := picker_handle_event(&p, ui.Key_Event{key = .Quick_Pick, digit = 2})
	testing.expect_value(t, qp.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, emoji.seq(qp.copy_index), "👍")

	// Ctrl+Alt+1 stages the 1st visible emoji into pack.
	qs := picker_handle_event(&p, ui.Key_Event{key = .Quick_Pick, ctrl = true, digit = 1})
	testing.expect_value(t, qs.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, emoji.seq(p.pack[0]), "🔥")

	// Alt+1 translator mapping check.
	buf: [16]u8
	ev, is_close, ok := translate_gui_event(gui.Key_Event{sym = '1', mods = {.Alt}}, &buf)
	testing.expect(t, ok && !is_close)
	ke := ev.(ui.Key_Event)
	testing.expect_value(t, ke.key, ui.Key.Quick_Pick)
	testing.expect_value(t, ke.digit, u8(1))
}
