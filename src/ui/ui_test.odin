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
test_theme_scaled :: proc(t: ^testing.T) {
	base := theme_dark()
	testing.expect_value(t, theme_scaled(base, 1000), base)
	testing.expect_value(t, theme_scaled(base, 0), base)

	s2x := theme_scaled(base, 2000)
	testing.expect_value(t, s2x.font_px, base.font_px * 2)
	testing.expect_value(t, s2x.emoji_px, base.emoji_px * 2)
	testing.expect_value(t, s2x.padding, base.padding * 2)

	s125 := theme_scaled(base, 1250)
	testing.expect_value(t, s125.font_px, i32(19))
	testing.expect_value(t, s125.radius, i32(10))

	light := theme_light()
	testing.expect(t, light.bg != base.bg)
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
	testing.expect_value(t, search_field_text(&sf), "hi")

	// Left + Delete removes 'i'.
	_, _ = search_field_handle(&sf, Key_Event{key = .Left})
	act, dmg = search_field_handle(&sf, Key_Event{key = .Delete})
	testing.expect_value(t, act, Search_Action.Changed)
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
test_tab_bar_navigation_and_pointer :: proc(t: ^testing.T) {
	labels := []string{"Recent", "Smileys", "Animals"}
	tb: Tab_Bar
	tab_bar_layout(&tb, Rect{0, 0, 300, 30}, labels)

	// Tab wraps forward across all tabs.
	act, dmg := tab_bar_handle(&tb, Key_Event{key = .Tab})
	testing.expect_value(t, act, Tab_Action.Changed)
	testing.expect_value(t, tb.active, 1)
	testing.expect(t, !rect_empty(dmg))

	_, _ = tab_bar_handle(&tb, Key_Event{key = .Tab})
	testing.expect_value(t, tb.active, 2)

	_, _ = tab_bar_handle(&tb, Key_Event{key = .Tab})
	testing.expect_value(t, tb.active, 0)

	// Back_Tab wraps backward.
	act, _ = tab_bar_handle(&tb, Key_Event{key = .Back_Tab})
	testing.expect_value(t, act, Tab_Action.Changed)
	testing.expect_value(t, tb.active, 2)

	// Pointer hover updates only affected tab rect.
	act, dmg = tab_bar_handle(&tb, Pointer_Move{x = 20, y = 10})
	testing.expect_value(t, act, Tab_Action.Ignored)
	testing.expect_value(t, tb.hovered_plus_one, 1)
	testing.expect_value(t, dmg, Rect{0, 0, 100, 30})

	// Clicking tab 1 activates it.
	act, dmg = tab_bar_handle(&tb, Pointer_Click{x = 150, y = 15, button = 1})
	testing.expect_value(t, act, Tab_Action.Changed)
	testing.expect_value(t, tb.active, 1)
	testing.expect_value(t, dmg, Rect{100, 0, 200, 30})

	// Clicking already active tab is ignored.
	act, dmg = tab_bar_handle(&tb, Pointer_Click{x = 150, y = 15, button = 1})
	testing.expect_value(t, act, Tab_Action.Ignored)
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

	// End jumps to last item (14, row 3).
	act, d1, d2 = grid_handle(&g, Key_Event{key = .End})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 14)
	testing.expect_value(t, g.scroll_row, 2)
	testing.expect_value(t, d1, bounds)

	// Home jumps back to 0.
	act, d1, _ = grid_handle(&g, Key_Event{key = .Home})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 0)
	testing.expect_value(t, g.scroll_row, 0)
	testing.expect_value(t, d1, bounds)

	// Page_Down moves by cols * visible_rows (8).
	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Down})
	testing.expect_value(t, act, Grid_Action.Moved)
	testing.expect_value(t, g.selected, 8)

	// Page_Up moves back to 0.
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

	// Pointer click selects and activates cell 2.
	r2, _ := grid_cell_rect(&g, 2)
	act, d1, d2 = grid_handle(&g, Pointer_Click{x = 125, y = 65, button = 1})
	testing.expect_value(t, act, Grid_Action.Activated)
	testing.expect_value(t, g.selected, 2)
	testing.expect_value(t, d1, r0)
	testing.expect_value(t, d2, r2)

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
	th := theme_dark()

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
test_status_bar_dirty_rect :: proc(t: ^testing.T) {
	sb: Status_Bar
	box := Rect{0, 180, 320, 24}
	status_bar_layout(&sb, box)

	testing.expect_value(t, status_bar_set(&sb, "grinning face", "Enter copy"), box)
	testing.expect_value(t, status_bar_set(&sb, "grinning face", "Enter copy"), Rect{})
	testing.expect_value(t, status_bar_set(&sb, "wave", "Enter copy"), box)

	// Switching to items mode damages, repeated call with same revision does not, switching back damages.
	testing.expect_value(t, status_bar_set_items(&sb, 2, 18, "Enter insert", 1), box)
	testing.expect_value(t, status_bar_set_items(&sb, 2, 18, "Enter insert", 1), Rect{})
	testing.expect_value(t, status_bar_set_items(&sb, 3, 18, "Enter insert", 2), box)
	testing.expect_value(t, status_bar_set(&sb, "wave", "Enter copy"), box)
}

@(test)
test_tone_picker_lifecycle :: proc(t: ^testing.T) {
	tp: Tone_Picker
	container := Rect{0, 0, 200, 200}
	anchor := Rect{180, 10, 40, 40}

	bounds := tone_picker_open(&tp, anchor, container, Size{32, 32}, 5, 2)
	testing.expect(t, tp.open)
	testing.expect_value(t, tp.selected, 2)
	testing.expect(t, bounds.x >= container.x && bounds.x + bounds.w <= container.x + container.w)
	testing.expect(t, bounds.y >= container.y && bounds.y + bounds.h <= container.y + container.h)

	act, dmg := tone_picker_handle(&tp, Key_Event{key = .Right})
	testing.expect_value(t, act, Tone_Action.Moved)
	testing.expect_value(t, tp.selected, 3)
	testing.expect(t, !rect_empty(dmg))

	act, _ = tone_picker_handle(&tp, Key_Event{key = .Home})
	testing.expect_value(t, act, Tone_Action.Moved)
	testing.expect_value(t, tp.selected, 0)

	act, _ = tone_picker_handle(&tp, Key_Event{key = .End})
	testing.expect_value(t, act, Tone_Action.Moved)
	testing.expect_value(t, tp.selected, 4)

	act, dmg = tone_picker_handle(&tp, Key_Event{key = .Enter})
	testing.expect_value(t, act, Tone_Action.Picked)
	testing.expect_value(t, dmg, bounds)

	// Clicking outside closes and returns previous bounds.
	act, dmg = tone_picker_handle(&tp, Pointer_Click{x = 0, y = 199, button = 1})
	testing.expect_value(t, act, Tone_Action.Closed)
	testing.expect_value(t, dmg, bounds)
	testing.expect(t, !tp.open)
}

@(test)
test_grid_boundary_actions :: proc(t: ^testing.T) {
	g: Grid
	grid_layout(&g, Rect{0, 0, 200, 100}, Size{50, 50}, 10) // 4 cols x 2 vis rows, 3 total rows

	// At index 0: Left, Up, Page_Up, and scroll up signal Boundary_Prev.
	act, _, _ := grid_handle(&g, Key_Event{key = .Left})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Key_Event{key = .Up})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Up})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)
	act, _, _ = grid_handle(&g, Pointer_Scroll{x = 10, y = 10, steps = -1})
	testing.expect_value(t, act, Grid_Action.Boundary_Prev)

	// Jump to last row via grid_select: Down signals Boundary_Next even when col is empty on next row.
	grid_select(&g, 8)
	testing.expect_value(t, g.selected, 8)
	testing.expect_value(t, g.scroll_row, 1)
	act, _, _ = grid_handle(&g, Key_Event{key = .Down})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
	act, _, _ = grid_handle(&g, Pointer_Scroll{x = 10, y = 10, steps = 1})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)

	// At last item: Right and Page_Down signal Boundary_Next.
	grid_select(&g, 9)
	act, _, _ = grid_handle(&g, Key_Event{key = .Right})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
	act, _, _ = grid_handle(&g, Key_Event{key = .Page_Down})
	testing.expect_value(t, act, Grid_Action.Boundary_Next)
}
