package ui

import "core:testing"
import "onaz:gfx/canvas"

@(test)
test_rect_helpers :: proc(t: ^testing.T) {
	testing.expect(t, rect_empty(Rect{}))
	testing.expect(t, rect_empty(Rect{10, 10, 0, 5}))
	testing.expect(t, !rect_empty(Rect{10, 10, 1, 1}))

	r := Rect{10, 20, 30, 40}
	testing.expect(t, rect_contains(r, 10, 20))
	testing.expect(t, rect_contains(r, 39, 59))
	testing.expect(t, !rect_contains(r, 40, 20))
	testing.expect(t, !rect_contains(r, 10, 60))
	testing.expect(t, !rect_contains(Rect{}, 0, 0))

	testing.expect_value(t, rect_union(Rect{}, r), r)
	testing.expect_value(t, rect_union(r, Rect{}), r)
	testing.expect_value(t, rect_union(Rect{0, 0, -1, 5}, Rect{0, 0, 0, 0}), Rect{})
	testing.expect_value(t, rect_union(Rect{10, 10, 10, 10}, Rect{30, 5, 5, 25}), Rect{10, 5, 25, 25})
}

@(test)
test_themes_and_scaling :: proc(t: ^testing.T) {
	g := theme_graphite()
	p := theme_porcelain()
	testing.expect(t, g.surface_top != p.surface_top)
	testing.expect_value(t, g.accent, canvas.rgba(0xff, 0xc8, 0x3d, 255))
	testing.expect_value(t, p.accent, canvas.rgba(0xf0, 0x4a, 0x2a, 255))
	testing.expect_value(t, g.sel_style, Selection_Style.Tile)
	testing.expect_value(t, p.sel_style, Selection_Style.Tint)

	testing.expect_value(t, theme_by_name("graphite"), g)
	testing.expect_value(t, theme_by_name("dark"), g)
	testing.expect_value(t, theme_by_name("unknown"), g)
	testing.expect_value(t, theme_by_name("porcelain"), p)
	testing.expect_value(t, theme_by_name("light"), p)

	testing.expect_value(t, theme_scaled(g, 1000), g)
	testing.expect_value(t, theme_scaled(g, 0), g)

	s2x := theme_scaled(g, 2000)
	testing.expect_value(t, s2x.query_px, g.query_px * 2)
	testing.expect_value(t, s2x.far_shadow.spread, g.far_shadow.spread * 2)
	testing.expect_value(t, s2x.far_shadow.blur, g.far_shadow.blur * 2)

	s125 := theme_scaled(g, 1250)
	testing.expect_value(t, s125.radius, i32(10))
	testing.expect_value(t, s125.far_shadow.spread, i32(-5))
}

@(test)
test_search_field_utf8_and_clear :: proc(t: ^testing.T) {
	sf: Search_Field
	box := Rect{10, 10, 200, 32}
	search_field_layout(&sf, box)

	// ASCII control bytes must be ignored.
	act, dmg := search_field_handle(&sf, Text_Event{text = "\x01\x15\x7f"})
	testing.expect_value(t, act, Search_Action.Ignored)
	testing.expect_value(t, dmg, Rect{})

	// Mixed ASCII + multi-byte UTF-8.
	act, dmg = search_field_handle(&sf, Text_Event{text = "hi\x07é😀"})
	testing.expect_value(t, act, Search_Action.Changed)
	testing.expect_value(t, dmg, box)
	testing.expect_value(t, search_field_text(&sf), "hié😀")

	// Backspace deletes full 4-byte rune.
	act, dmg = search_field_handle(&sf, Key_Event{key = .Backspace})
	testing.expect_value(t, act, Search_Action.Changed)
	testing.expect_value(t, dmg, box)
	testing.expect_value(t, search_field_text(&sf), "hié")

	// Backspace deletes full 2-byte rune.
	act, dmg = search_field_handle(&sf, Key_Event{key = .Backspace})
	testing.expect_value(t, act, Search_Action.Changed)
	testing.expect_value(t, dmg, box)
	testing.expect_value(t, search_field_text(&sf), "hi")

	// Left + Delete removes 'i'.
	_, _ = search_field_handle(&sf, Key_Event{key = .Left})
	act, dmg = search_field_handle(&sf, Key_Event{key = .Delete})
	testing.expect_value(t, act, Search_Action.Changed)
	testing.expect_value(t, dmg, box)
	testing.expect_value(t, search_field_text(&sf), "h")

	// Ctrl+Backspace clears and returns .Cleared.
	act, dmg = search_field_handle(&sf, Key_Event{key = .Backspace, ctrl = true})
	testing.expect_value(t, act, Search_Action.Cleared)
	testing.expect_value(t, dmg, box)
	testing.expect_value(t, search_field_text(&sf), "")

	// Clearing an already-empty field reports no damage.
	testing.expect_value(t, search_field_clear(&sf), Rect{})
}

@(test)
test_rail_navigation_and_pointer :: proc(t: ^testing.T) {
	icons := []Icon_Kind{.Frequent, .Smileys, .People}
	r: Rail
	rail_layout(&r, Rect{0, 0, 56, 300}, icons, 36)
	testing.expect_value(t, r.btn_px, i32(36))

	// Tab wraps forward across all buttons.
	act, dmg := rail_handle(&r, Key_Event{key = .Tab})
	testing.expect_value(t, act, Rail_Action.Changed)
	testing.expect_value(t, r.active, 1)
	testing.expect(t, !rect_empty(dmg))

	_, _ = rail_handle(&r, Key_Event{key = .Tab})
	testing.expect_value(t, r.active, 2)
	_, _ = rail_handle(&r, Key_Event{key = .Tab})
	testing.expect_value(t, r.active, 0)

	// Back_Tab wraps backward.
	act, _ = rail_handle(&r, Key_Event{key = .Back_Tab})
	testing.expect_value(t, act, Rail_Action.Changed)
	testing.expect_value(t, r.active, 2)

	// Active == -1 (search active) still lets click activate button 0.
	r.active = -1
	b0 := rail_button_rect(&r, 0)
	act, dmg = rail_handle(&r, Pointer_Move{x = b0.x + 4, y = b0.y + 4})
	testing.expect_value(t, act, Rail_Action.Ignored)
	testing.expect_value(t, r.hovered_plus_one, 1)
	testing.expect_value(t, dmg, b0)

	act, dmg = rail_handle(&r, Pointer_Click{x = b0.x + 4, y = b0.y + 4, button = 1})
	testing.expect_value(t, act, Rail_Action.Changed)
	testing.expect_value(t, r.active, 0)
	testing.expect_value(t, dmg, b0)

	// Clicking already active button is ignored.
	act, dmg = rail_handle(&r, Pointer_Click{x = b0.x + 4, y = b0.y + 4, button = 1})
	testing.expect_value(t, act, Rail_Action.Ignored)
	testing.expect_value(t, dmg, Rect{})
}

@(test)
test_grid_damage_and_navigation :: proc(t: ^testing.T) {
	g: Grid
	bounds := Rect{0, 40, 200, 100} // 4 cols x 2 rows of 50x50 cells
	grid_layout(&g, bounds, Size{50, 50}, 15)
	testing.expect_value(t, g.cols, 4)
	testing.expect_value(t, g.visible_rows, 2)

	start, end := grid_visible_range(&g)
	testing.expect_value(t, start, 0)
	testing.expect_value(t, end, 8)

	// Selection move without scroll MUST return only two cell rects.
	r0, ok0 := grid_cell_rect(&g, 0)
	r1, ok1 := grid_cell_rect(&g, 1)
	testing.expect(t, ok0 && ok1)

	act, d1, d2 := grid_handle(&g, Key_Event{key = .Right})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 1)
	testing.expect_value(t, d1, r0)
	testing.expect_value(t, d2, r1)
	testing.expect(t, d1 != bounds && d2 != bounds)

	// Down within visible rows still returns two cell rects.
	r5, _ := grid_cell_rect(&g, 5)
	act, d1, d2 = grid_handle(&g, Key_Event{key = .Down})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 5)
	testing.expect_value(t, d1, r1)
	testing.expect_value(t, d2, r5)

	// Down past visible rows scrolls and damages full grid bounds.
	act, d1, d2 = grid_handle(&g, Key_Event{key = .Down})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 9)
	testing.expect_value(t, g.scroll_row, 1)
	testing.expect_value(t, d1, bounds)
	testing.expect_value(t, d2, Rect{})

	// End / Home / Page_Down / Page_Up.
	act, _, _ = grid_handle(&g, Key_Event{key = .End})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 14)
	testing.expect_value(t, g.scroll_row, 2)

	act, _, _ = grid_handle(&g, Key_Event{key = .Home})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 0)
	testing.expect_value(t, g.scroll_row, 0)

	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Down})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 8)

	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Up})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 0)

	// Enter, Ctrl+Enter, and Shift+Enter.
	act, _, _ = grid_handle(&g, Key_Event{key = .Enter})
	testing.expect_value(t, act, Grid_Action.Activated)
	act, _, _ = grid_handle(&g, Key_Event{key = .Enter, ctrl = true})
	testing.expect_value(t, act, Grid_Action.Secondary_Activated)
	act, _, _ = grid_handle(&g, Key_Event{key = .Shift_Enter})
	testing.expect_value(t, act, Grid_Action.Variant_Requested)
	act, _, _ = grid_handle(&g, Key_Event{key = .Enter, shift = true})
	testing.expect_value(t, act, Grid_Action.Variant_Requested)

	// Right-click triggers secondary activation.
	act, _, _ = grid_handle(&g, Pointer_Click{x = 25, y = 65, button = BTN_RIGHT})
	testing.expect_value(t, act, Grid_Action.Secondary_Activated)

	// Pointer hover reports cell-only damage.
	act, d1, d2 = grid_handle(&g, Pointer_Move{x = 75, y = 65})
	testing.expect_value(t, act, Grid_Action.Ignored)
	testing.expect_value(t, g.hovered_plus_one, 2)
	testing.expect_value(t, d1, r1)
	testing.expect_value(t, d2, Rect{})

	// Pointer scroll damages full grid.
	act, d1, d2 = grid_handle(&g, Pointer_Scroll{x = 50, y = 60, steps = 2})
	testing.expect_value(t, act, Grid_Action.Scrolled)
	testing.expect_value(t, g.scroll_row, 2)
	testing.expect_value(t, d1, bounds)
	testing.expect_value(t, d2, Rect{})
}

@(test)
test_grid_draw_clip_culling :: proc(t: ^testing.T) {
	pixels: [200 * 100]u32
	c := canvas.canvas_make(pixels[:], 200, 100, 200)
	th := theme_graphite()

	g: Grid
	grid_layout(&g, Rect{0, 0, 200, 100}, Size{50, 50}, 8)

	Counter :: struct {
		calls: int,
		last:  int,
	}
	draw_cb :: proc(c: ^canvas.Canvas, cell: Rect, index: int, selected, hovered: bool, user: rawptr) {
		cnt := (^Counter)(user)
		cnt.calls += 1
		cnt.last = index
	}

	cnt: Counter
	canvas.set_clip(&c, Rect{50, 0, 50, 50})
	grid_draw(&g, &c, &th, draw_cb, &cnt)
	canvas.reset_clip(&c)
	testing.expect_value(t, cnt.calls, 1)
	testing.expect_value(t, cnt.last, 1)
}

@(test)
test_tone_dots_and_scroll_thumb :: proc(t: ^testing.T) {
	td: Tone_Dots
	tone_dots_layout(&td, 300, 28, 22, 9, 1000)
	testing.expect_value(t, td.single_rect, Rect{278, 17, 22, 22})
	testing.expect(t, tone_dots_hit_single(&td, 285, 28))
	testing.expect(t, !tone_dots_hit_single(&td, 200, 28))

	tone_dots_open(&td)
	testing.expect(t, td.open)
	tone_dots_step(&td, -1)
	testing.expect_value(t, td.tone, u8(5))
	tone_dots_step(&td, 1)
	testing.expect_value(t, td.tone, u8(0))
	tone_dots_step(&td, 3)
	testing.expect_value(t, td.tone, u8(3))

	d3 := tone_dots_dot_rect(&td, 3)
	picked, hit := tone_dots_hit_row(&td, d3.x + 10, d3.y + 10)
	testing.expect(t, hit)
	testing.expect_value(t, picked, u8(3))

	tone_dots_close(&td, keep = false)
	testing.expect(t, !td.open)
	testing.expect_value(t, td.tone, u8(0))

	// Scroll thumb hidden when total_rows <= visible_rows, visible otherwise.
	gb := Rect{16, 16, 432, 288}
	pb := Rect{0, 0, 464, 320}
	_, ok_one := scroll_thumb_rect(gb, pb, 0, 6, 6, 3, 24)
	testing.expect(t, !ok_one)
	tr, ok_many := scroll_thumb_rect(gb, pb, 0, 6, 18, 3, 24)
	testing.expect(t, ok_many)
	testing.expect_value(t, tr.w, i32(3))
	testing.expect(t, tr.x >= gb.x + gb.w && tr.x + tr.w <= pb.x + pb.w)
}

@(test)
test_tray_overflow_and_button :: proc(t: ^testing.T) {
	tr: Tray
	area := Rect{80, 396, 300, 52}
	tray_layout(&tr, area, 16, 70, 34, 34, 10, 0, 8, 13, 16, 7)
	// Fixed = 20 + 8 + 70 = 98, available = 202 -> fits 5 slots of 34px.
	testing.expect_value(t, tr.first_visible, 11)
	testing.expect_value(t, tr.bounds.x, area.x)
	testing.expect(t, tr.bounds.w <= area.w)

	act, dmg := tray_handle(&tr, Pointer_Move{x = tr.btn_rect.x + 5, y = tr.btn_rect.y + 5})
	testing.expect_value(t, act, Tray_Action.Ignored)
	testing.expect_value(t, dmg, tr.btn_rect)
	testing.expect(t, tr.btn_hovered)

	act, _ = tray_handle(&tr, Pointer_Click{x = tr.btn_rect.x + 5, y = tr.btn_rect.y + 5, button = 1})
	testing.expect_value(t, act, Tray_Action.Activate)
}

@(test)
test_partial_damage_matches_full_corner_and_shadow :: proc(t: ^testing.T) {
	W :: 160
	H :: 140
	full_px: [W * H]u32
	part_px: [W * H]u32
	full_c := canvas.canvas_make(full_px[:], W, H, W)
	part_c := canvas.canvas_make(part_px[:], W, H, W)
	th := theme_graphite()
	piece := Rect{32, 24, 96, 80}

	// Render full frame on full_c.
	canvas.clear(&full_c, canvas.Color(0))
	draw_piece_shadow(&full_c, piece, th.radius, th.far_shadow)
	draw_piece_shadow(&full_c, piece, th.radius, th.near_shadow)
	draw_piece_surface(&full_c, piece, th.radius, piece.y, piece.h, &th)

	// Fill part_c with garbage, then repaint only a clip crossing a rounded corner + shadow.
	for &px in part_px {
		px = 0xdeadbeef
	}
	clip := Rect{18, 14, 34, 32}
	canvas.set_clip(&part_c, clip)
	canvas.clear(&part_c, canvas.Color(0))
	draw_piece_shadow(&part_c, piece, th.radius, th.far_shadow)
	draw_piece_shadow(&part_c, piece, th.radius, th.near_shadow)
	draw_piece_surface(&part_c, piece, th.radius, piece.y, piece.h, &th)
	canvas.reset_clip(&part_c)

	for y in clip.y ..< clip.y + clip.h {
		for x in clip.x ..< clip.x + clip.w {
			idx := int(y) * W + int(x)
			testing.expect_value(t, part_px[idx], full_px[idx])
		}
	}
	// Verify pixels outside clip were untouched.
	testing.expect_value(t, part_px[0], u32(0xdeadbeef))
}

@(test)
test_grid_boundary_actions :: proc(t: ^testing.T) {
	g: Grid
	grid_layout(&g, Rect{0, 0, 200, 100}, Size{50, 50}, 10) // 4 cols x 2 vis rows, 3 total rows

	act, _, _ := grid_handle(&g, Key_Event{key = .Left})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Key_Event{key = .Up})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Up})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Pointer_Scroll{x = 10, y = 10, steps = -1})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)

	grid_select(&g, 8)
	testing.expect_value(t, g.selected, 8)
	testing.expect_value(t, g.scroll_row, 1)
	act, _, _ = grid_handle(&g, Key_Event{key = .Down})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
	act, _, _ = grid_handle(&g, Pointer_Scroll{x = 10, y = 10, steps = 1})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)

	grid_select(&g, 9)
	act, _, _ = grid_handle(&g, Key_Event{key = .Right})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Down})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
}
