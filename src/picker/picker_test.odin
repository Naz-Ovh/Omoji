package picker

import "core:os"
import "core:testing"
import "onaz:gfx/canvas"
import "onaz:platform/linux/xkb"

import "../emoji"
import "../gui"
import "../ui"
import "../usage"

@(private)
init_test_picker :: proc(p: ^Picker) {
	cfg := usage.default_config()
	picker_init_state(p, cfg, context.allocator)
	w, h := picker_surface_size(cfg)
	picker_layout(p, w, h, 1000)
}

@(test)
test_init_and_layout_scales :: proc(t: ^testing.T) {
	cfg := usage.default_config()
	cw, ch := picker_content_size(cfg)
	sw, sh := picker_surface_size(cfg)
	testing.expect_value(t, cw, i32(530))
	testing.expect_value(t, ch, i32(448))
	testing.expect_value(t, sw, i32(578))
	testing.expect_value(t, sh, i32(504))

	scales := [?]i32{1000, 1250, 1500, 2000}
	for sc in scales {
		p: Picker
		picker_init_state(&p, cfg, context.allocator)
		defer picker_destroy_state(&p)

		surf_w := ui.scale_dim(sw, sc)
		surf_h := ui.scale_dim(sh, sc)
		picker_layout(&p, surf_w, surf_h, sc)

		testing.expect_value(t, p.grid.cols, 9)
		testing.expect_value(t, p.grid.visible_rows, 6)
		testing.expect_value(t, p.active_group, emoji.Group.Smileys)
		testing.expect_value(t, p.rail.active, int(emoji.Group.Smileys))
		testing.expect(t, len(p.filtered) > 0)
		testing.expect(t, p.grid.bounds.x >= p.grid_panel_rect.x)
		testing.expect(t, p.grid.bounds.y >= p.grid_panel_rect.y)
		testing.expect_value(t, p.theme.emoji_px, max(i32(12), (p.cell_px * 5) / 8))
	}
}

@(test)
test_search_rail_mark_and_escape :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	initial_len := len(p.filtered)
	act := picker_handle_event(&p, ui.Text_Event{text = "wave"})
	testing.expect_value(t, act.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, len(p.filtered) > 0 && len(p.filtered) < initial_len)
	testing.expect_value(t, ui.search_field_text(&p.search), "wave")
	testing.expect_value(t, p.rail.active, -1)

	// Entering search damages rail (mark disappeared).
	saw_rail := false
	for i in 0 ..< act.damage_count {
		if act.damage[i] == p.rail_rect {
			saw_rail = true
		}
	}
	testing.expect(t, saw_rail, "entering search should damage rail")

	// Continuing search keeps rail active == -1 so rail is NOT damaged.
	act2 := picker_handle_event(&p, ui.Text_Event{text = "s"})
	for i in 0 ..< act2.damage_count {
		testing.expect(t, act2.damage[i] != p.rail_rect, "continuing search must not damage rail")
	}

	esc1 := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc1.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, ui.search_field_text(&p.search), "")
	testing.expect_value(t, p.rail.active, int(emoji.Group.Smileys))

	esc2 := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect_value(t, esc2.kind, Picker_Action_Kind.Close)
}

@(test)
test_arrow_move_minimal_damage :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	act_r := picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, act_r.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !act_r.full_redraw, "Right move must not trigger full redraw")
	testing.expect_value(t, p.grid.selected, 1)
	testing.expect(t, act_r.damage_count == 2 || act_r.damage_count == 3)
	for i in 0 ..< act_r.damage_count {
		r := act_r.damage[i]
		testing.expect(t, !(r.x == 0 && r.y == 0 && r.w == p.width && r.h == p.height))
		testing.expect(t, r != p.rail_rect, "Right move must not damage rail")
	}

	act_d := picker_handle_event(&p, ui.Key_Event{key = .Down})
	testing.expect_value(t, act_d.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !act_d.full_redraw)
	testing.expect_value(t, p.grid.selected, 1 + p.grid.cols)
	for i in 0 ..< act_d.damage_count {
		testing.expect(t, act_d.damage[i] != p.rail_rect)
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
	testing.expect(t, p.active_group != start_group)

	act_prev := picker_handle_event(&p, ui.Key_Event{key = .Back_Tab})
	testing.expect_value(t, act_prev.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, start_group)
}

@(test)
test_tab_during_search_steps_from_previous_group :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	// Switch to Food (index 4).
	food_btn := ui.rail_button_rect(&p.rail, int(emoji.Group.Food))
	_ = picker_handle_event(&p, ui.Pointer_Click{x = food_btn.x + 4, y = food_btn.y + 4, button = 1})
	testing.expect_value(t, p.active_group, emoji.Group.Food)

	// Type search so rail.active becomes -1, then Tab must go Food -> Travel.
	_ = picker_handle_event(&p, ui.Text_Event{text = "pizza"})
	testing.expect_value(t, p.rail.active, -1)
	tab_act := picker_handle_event(&p, ui.Key_Event{key = .Tab})
	testing.expect_value(t, tab_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.Travel)
	testing.expect_value(t, p.rail.active, int(emoji.Group.Travel))
	testing.expect_value(t, ui.search_field_text(&p.search), "")

	// Return to Food, type search so rail.active becomes -1, then Shift+Tab must go Food -> Animals.
	_ = picker_handle_event(&p, ui.Pointer_Click{x = food_btn.x + 4, y = food_btn.y + 4, button = 1})
	testing.expect_value(t, p.active_group, emoji.Group.Food)
	_ = picker_handle_event(&p, ui.Text_Event{text = "burger"})
	testing.expect_value(t, p.rail.active, -1)
	btab_act := picker_handle_event(&p, ui.Key_Event{key = .Back_Tab, shift = true})
	testing.expect_value(t, btab_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.Animals)
	testing.expect_value(t, p.rail.active, int(emoji.Group.Animals))
	testing.expect_value(t, ui.search_field_text(&p.search), "")
}

@(test)
test_tone_row_all_key_and_click_rules :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	// Shift+Enter works even on a non-tonable emoji (default smileys[0] is 😀).
	testing.expect(t, !emoji.has_skin_tones(p.filtered[0]))
	open_non_tonable := picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	testing.expect_value(t, open_non_tonable.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, p.tone_dots.open)
	// Shift+Enter closes row and keeps tone (no save since unchanged).
	close_non_tonable := picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, !close_non_tonable.save_tone)

	// Switch to People and move selection + scroll to verify tone change keeps them.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Tab})
	testing.expect_value(t, p.active_group, emoji.Group.People)
	ui.grid_select(&p.grid, 60)
	saved_sel := p.grid.selected
	saved_scroll := p.grid.scroll_row

	// Open with Shift+Enter, wrap Left 0 -> 5, Esc restores 0 and saves nothing.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	left_act := picker_handle_event(&p, ui.Key_Event{key = .Left})
	testing.expect_value(t, left_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.skin_tone, u8(5))
	testing.expect_value(t, p.grid.selected, saved_sel)
	testing.expect_value(t, p.grid.scroll_row, saved_scroll)
	esc_act := picker_handle_event(&p, ui.Key_Event{key = .Escape})
	testing.expect(t, !p.tone_dots.open)
	testing.expect_value(t, p.skin_tone, u8(0))
	testing.expect(t, !esc_act.save_tone)

	// Open, step Right twice (tone 2), press Shift+Enter -> keeps tone 2 and signals save.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, p.skin_tone, u8(2))
	keep_act := picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, keep_act.save_tone)
	testing.expect_value(t, p.persisted_tone, u8(2))

	// Open, step Right -> 3, Ctrl+Enter collects toned emoji into tray, closes row, saves.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	expected_staged := p.filtered[p.grid.selected]
	ctrl_ent := picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, ctrl_ent.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, ctrl_ent.save_tone)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, p.pack[0], expected_staged)

	// Collected emoji keeps its collected tone even when global tone changes.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	testing.expect_value(t, p.skin_tone, u8(4))
	testing.expect_value(t, p.pack[0], expected_staged)

	// Enter with pack non-empty appends current selected (tone 4) to pack and copies both.
	expected_second := p.filtered[p.grid.selected]
	ent_act := picker_handle_event(&p, ui.Key_Event{key = .Enter})
	testing.expect_value(t, ent_act.kind, Picker_Action_Kind.Copy)
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, ent_act.save_tone)
	testing.expect_value(t, ent_act.copy_count, 2)
	testing.expect_value(t, ent_act.copy_indices[0], expected_staged)
	testing.expect_value(t, ent_act.copy_indices[1], expected_second)

	// Any other key while open keeps tone, closes row, and executes normally.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Shift_Enter, shift = true})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right}) // tone 5
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right}) // tone 0
	prev_sel := p.grid.selected
	up_act := picker_handle_event(&p, ui.Key_Event{key = .Up})
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, up_act.save_tone)
	testing.expect_value(t, p.skin_tone, u8(0))
	testing.expect_value(t, p.grid.selected, prev_sel - p.grid.cols)

	// Mouse: clicking single dot opens row, clicking dot 1 picks it and closes, clicking outside closes and handles click.
	single := p.tone_dots.single_rect
	click_open := picker_handle_event(&p, ui.Pointer_Click{x = single.x + 5, y = single.y + 5, button = 1})
	testing.expect_value(t, click_open.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, p.tone_dots.open)

	d1 := ui.tone_dots_dot_rect(&p.tone_dots, 1)
	click_pick := picker_handle_event(&p, ui.Pointer_Click{x = d1.x + 5, y = d1.y + 5, button = 1})
	testing.expect_value(t, click_pick.kind, Picker_Action_Kind.Redraw)
	testing.expect(t, !p.tone_dots.open)
	testing.expect_value(t, p.skin_tone, u8(1))
	testing.expect(t, click_pick.save_tone)

	// Open again and click rail button 1 (Smileys): keeps tone, closes row, switches group.
	_ = picker_handle_event(&p, ui.Pointer_Click{x = single.x + 5, y = single.y + 5, button = 1})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Right}) // tone 2
	b1 := ui.rail_button_rect(&p.rail, 1)
	outside_act := picker_handle_event(&p, ui.Pointer_Click{x = b1.x + 4, y = b1.y + 4, button = 1})
	testing.expect(t, !p.tone_dots.open)
	testing.expect(t, outside_act.save_tone)
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)
}

@(test)
test_recent_cap_explicit_favorite_and_empty_tray_click :: proc(t: ^testing.T) {
	p: Picker
	favs := [?]string{"👍🏽", "🔥"}
	cfg := usage.default_config()
	cfg.favorites = favs[:]
	picker_init_state(&p, cfg, context.allocator)
	defer picker_destroy_state(&p)

	// Populate 70 usage entries (exceeds 9 * 6 = 54 one-screen limit).
	base_added := 0
	for i in 0 ..< emoji.count() {
		if base_added >= 70 {
			break
		}
		if emoji.is_base(u16(i)) {
			usage.record(&p.store, u16(i), i64(1000 + base_added))
			base_added += 1
		}
	}
	// Record toned wave variant and merge into base before refresh.
	wave_base, _ := emoji.find_by_seq("👋")
	wave_t3 := emoji.apply_tone(wave_base, 3)
	usage.record(&p.store, wave_t3, 5000)
	usage.record(&p.store, wave_base, 4000)
	usage.merge_with_mapper(&p.store, emoji.base_index)

	picker_refresh_usage(&p)
	w, h := picker_surface_size(cfg)
	picker_layout(&p, w, h, 1000)
	picker_refilter(&p)

	testing.expect_value(t, p.active_group, emoji.Group.Frequent)
	testing.expect_value(t, len(p.filtered), 54)
	testing.expect_value(t, emoji.seq(p.filtered[0]), "👍🏽")
	testing.expect_value(t, emoji.seq(p.filtered[1]), "🔥")
	// Merged wave count should be 2 (available to search even past Recent cap).
	testing.expect_value(t, p.usage_counts[wave_base], u32(2))

	// Explicit-tone favorite keeps its tone when global tone changes.
	picker_set_initial_tone(&p, 5)
	picker_apply_skin_tone(&p)
	testing.expect_value(t, emoji.seq(p.filtered[0]), "👍🏽")

	// Empty tray area click closes popup; gap click does nothing.
	close_act := picker_handle_event(&p, ui.Pointer_Click{
		x      = p.tray_area_rect.x + 10,
		y      = p.tray_area_rect.y + 10,
		button = 1,
	})
	testing.expect_value(t, close_act.kind, Picker_Action_Kind.Close)

	gap_x := p.rail_rect.x + p.rail_rect.w + 2
	gap_act := picker_handle_event(&p, ui.Pointer_Click{x = gap_x, y = p.search_rect.y + 10, button = 1})
	testing.expect_value(t, gap_act.kind, Picker_Action_Kind.None)
}

@(test)
test_picker_partial_damage_pixel_identical :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	// Stage one emoji so the tray piece is visible too.
	_ = picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})

	w := int(p.width)
	h := int(p.height)
	full_px := make([]u32, w * h, context.allocator)
	part_px := make([]u32, w * h, context.allocator)
	defer delete(full_px)
	defer delete(part_px)

	full_c := canvas.canvas_make(full_px, p.width, p.height, p.width)
	part_c := canvas.canvas_make(part_px, p.width, p.height, p.width)

	picker_draw(&p, &full_c, nil, nil, true)

	for &px in part_px {
		px = 0xfeedface
	}
	// Clip crossing grid panel top-left rounded corner and shadow.
	clip := canvas.Rect{
		x = p.grid_panel_rect.x - 10,
		y = p.grid_panel_rect.y - 6,
		w = 40,
		h = 36,
	}
	dmg := [1]canvas.Rect{clip}
	picker_draw(&p, &part_c, nil, dmg[:], false)

	for y in clip.y ..< clip.y + clip.h {
		for x in clip.x ..< clip.x + clip.w {
			idx := int(y) * w + int(x)
			testing.expect_value(t, part_px[idx], full_px[idx])
		}
	}
	testing.expect_value(t, part_px[0], u32(0xfeedface))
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
	testing.expect(t, !ok && !is_close)
}

@(test)
test_font_cache_v2_roundtrip_and_rejects_v1 :: proc(t: ^testing.T) {
	src := Font_Cache{
		ui = Cached_Font{
			path     = "/usr/share/fonts/Geist-Regular.ttf",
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
	testing.expect(t, fok)
	defer delete(text)

	parsed, pok := parse_font_cache(text)
	testing.expect(t, pok)
	testing.expect_value(t, parsed.ui.path, src.ui.path)
	testing.expect_value(t, parsed.emoji.path, src.emoji.path)

	// Old 2-line format without OMJF\t2 header must be rejected.
	legacy := "/usr/share/fonts/NotoSans-Regular.ttf\t0\t512345\t1700\n/usr/share/fonts/NotoColorEmoji.ttf\t0\t10485\t1700\n"
	_, legacy_ok := parse_font_cache(legacy)
	testing.expect(t, !legacy_ok)
}

@(test)
test_tile_cache_v3_disk_roundtrip_and_invalidation :: proc(t: ^testing.T) {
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
	tiles_init(&w_cache, ecount, 48, 30, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(w_cache.slots)
		tiles_destroy(&w_cache)
	}
	testing.expect_value(t, len(w_cache.slots), ecount)
	off := u32(len(w_cache.session_pixels))
	for px in 0 ..< 4 {
		append(&w_cache.session_pixels, u32(0xFF010000 | px))
	}
	w_cache.slots[0] = Tile_Slot{off = off, w = 2, h = 2, source = .Session}
	w_cache.cached_count = 1
	w_cache.dirty = true

	tiles_save_atomic(&w_cache, cache_path)
	testing.expect(t, !w_cache.dirty)

	r_cache: Tile_Cache
	tiles_init(&r_cache, ecount, 48, 30, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(r_cache.slots)
		tiles_destroy(&r_cache)
	}
	testing.expect_value(t, r_cache.slots[0].source, Tile_Source.Disk)
	p0, w0, h0, ok0 := tiles_get_or_decode(&r_cache, nil, 0, "", 30, 2)
	testing.expect(t, ok0 && w0 == 2 && h0 == 2 && len(p0) == 4)
	testing.expect_value(t, p0[3], u32(0xFF010003))

	// Changed emoji_px invalidates cache cleanly.
	z_cache: Tile_Cache
	tiles_init(&z_cache, ecount, 48, 32, fp, cache_path, context.allocator, context.allocator)
	defer {
		delete(z_cache.slots)
		tiles_destroy(&z_cache)
	}
	testing.expect_value(t, z_cache.slots[0].source, Tile_Source.None)
}

@(test)
test_pack_staging_pop_clear_and_commit :: proc(t: ^testing.T) {
	p: Picker
	init_test_picker(&p)
	defer picker_destroy_state(&p)

	first := p.filtered[0]
	second := p.filtered[1]

	act1 := picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, act1.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, p.pack[0], first)

	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	cell_r, ok := ui.grid_cell_rect(&p.grid, 1)
	testing.expect(t, ok)
	act2 := picker_handle_event(&p, ui.Pointer_Click{x = cell_r.x + 4, y = cell_r.y + 4, button = ui.BTN_RIGHT})
	testing.expect_value(t, act2.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 2)
	testing.expect_value(t, p.pack[1], second)

	_ = picker_handle_event(&p, ui.Text_Event{text = "a"})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Backspace})
	testing.expect_value(t, ui.search_field_text(&p.search), "")
	testing.expect_value(t, p.pack_count, 2)

	pop_act := picker_handle_event(&p, ui.Key_Event{key = .Backspace})
	testing.expect_value(t, pop_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, p.pack[0], first)

	_ = picker_handle_event(&p, ui.Key_Event{key = .Right})
	_ = picker_handle_event(&p, ui.Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, p.pack_count, 2)

	// Clicking Insert button does the same as Enter.
	btn := p.tray.btn_rect
	btn_act := picker_handle_event(&p, ui.Pointer_Click{x = btn.x + 5, y = btn.y + 5, button = 1})
	testing.expect_value(t, btn_act.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, btn_act.copy_count, 2)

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

	cols := p.grid.cols
	last_row_start := ((len(p.filtered) - 1) / cols) * cols
	target_col := min(2, len(p.filtered) - 1 - last_row_start)
	ui.grid_select(&p.grid, last_row_start + target_col)

	down_act := picker_handle_event(&p, ui.Key_Event{key = .Down})
	testing.expect_value(t, down_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.People)
	testing.expect_value(t, p.grid.selected, min(target_col, len(p.filtered) - 1))

	up_act := picker_handle_event(&p, ui.Key_Event{key = .Up})
	testing.expect_value(t, up_act.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.active_group, emoji.Group.Smileys)
	testing.expect_value(t, p.grid.selected, min(last_row_start + target_col, len(p.filtered) - 1))

	_ = picker_handle_event(&p, ui.Text_Event{text = "grinning"})
	blocked := picker_handle_event(&p, ui.Key_Event{key = .Up})
	testing.expect_value(t, blocked.kind, Picker_Action_Kind.None)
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
	w, h := picker_surface_size(cfg)
	picker_layout(&p, w, h, 1000)

	testing.expect_value(t, p.active_group, emoji.Group.Frequent)
	testing.expect_value(t, len(p.filtered), 2)

	qp := picker_handle_event(&p, ui.Key_Event{key = .Quick_Pick, digit = 2})
	testing.expect_value(t, qp.kind, Picker_Action_Kind.Copy)
	testing.expect_value(t, emoji.seq(qp.copy_index), "👍")

	qs := picker_handle_event(&p, ui.Key_Event{key = .Quick_Pick, ctrl = true, digit = 1})
	testing.expect_value(t, qs.kind, Picker_Action_Kind.Redraw)
	testing.expect_value(t, p.pack_count, 1)
	testing.expect_value(t, emoji.seq(p.pack[0]), "🔥")

	buf: [16]u8
	ev, is_close, ok := translate_gui_event(gui.Key_Event{sym = '1', mods = {.Alt}}, &buf)
	testing.expect(t, ok && !is_close)
	ke := ev.(ui.Key_Event)
	testing.expect_value(t, ke.key, ui.Key.Quick_Pick)
	testing.expect_value(t, ke.digit, u8(1))
}
