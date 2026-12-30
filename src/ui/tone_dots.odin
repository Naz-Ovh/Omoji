package ui

import "onaz:gfx/canvas"

// TONE_COUNT is the number of skin tone options (default plus 5 Fitzpatrick modifiers).
TONE_COUNT :: 6

// TONE_DOT_COLORS holds the opaque ARGB preview colors for skin tones 0 (default) through 5 (dark).
TONE_DOT_COLORS :: [TONE_COUNT]canvas.Color{
	canvas.Color(0xffffcf33),
	canvas.Color(0xfff8dfc9),
	canvas.Color(0xffefc9a0),
	canvas.Color(0xffcf9f78),
	canvas.Color(0xffa87450),
	canvas.Color(0xff6d4735),
}

// Tone_Dots displays either the current skin tone dot or the expanded 6-dot selector row.
Tone_Dots :: struct {
	single_rect: Rect,
	row_rect:    Rect,
	dot_px:      i32,
	dot_gap:     i32,
	ring_offset: f32,
	ring_w:      f32,
	sel_ring_w:  f32,
	open:        bool,
	tone:        u8,
	prev_tone:   u8,
}

// tone_dots_layout positions the single dot and 6-dot row right-aligned inside the search bar.
tone_dots_layout :: proc(
	td: ^Tone_Dots,
	right_edge: i32,
	center_y: i32,
	dot_px, dot_gap: i32,
	scale_permille: i32 = 1000,
) {
	sc := scale_permille if scale_permille > 0 else 1000
	s := f32(sc) / 1000.0
	td.dot_px = max(i32(4), dot_px)
	td.dot_gap = max(i32(1), dot_gap)
	td.ring_offset = 2.5 * s
	td.ring_w = max(f32(1.0), 1.5 * s)
	td.sel_ring_w = max(f32(1.5), 2.0 * s)

	y := center_y - td.dot_px / 2
	td.single_rect = Rect{x = right_edge - td.dot_px, y = y, w = td.dot_px, h = td.dot_px}
	row_w := i32(TONE_COUNT) * td.dot_px + i32(TONE_COUNT - 1) * td.dot_gap
	td.row_rect = Rect{x = right_edge - row_w, y = y, w = row_w, h = td.dot_px}
	td.tone = min(td.tone, TONE_COUNT - 1)
	td.prev_tone = min(td.prev_tone, TONE_COUNT - 1)
}

// tone_dots_dot_rect returns the screen rectangle of tone k in the expanded row.
tone_dots_dot_rect :: proc(td: ^Tone_Dots, k: int) -> Rect {
	if k < 0 || k >= TONE_COUNT {
		return {}
	}
	step := td.dot_px + td.dot_gap
	return Rect{
		x = td.row_rect.x + i32(k) * step,
		y = td.row_rect.y,
		w = td.dot_px,
		h = td.dot_px,
	}
}

// tone_dots_open expands the 6-dot selector row and snapshots the previous tone.
tone_dots_open :: proc(td: ^Tone_Dots) {
	td.prev_tone = min(td.tone, TONE_COUNT - 1)
	td.open = true
}

// tone_dots_close collapses the selector row, keeping the current tone or restoring prev_tone.
tone_dots_close :: proc(td: ^Tone_Dots, keep: bool) {
	if !keep {
		td.tone = min(td.prev_tone, TONE_COUNT - 1)
	}
	td.open = false
}

// tone_dots_step moves the current tone by delta modulo TONE_COUNT.
tone_dots_step :: proc(td: ^Tone_Dots, delta: int) {
	next := (int(td.tone) + delta + TONE_COUNT * 4) % TONE_COUNT
	td.tone = u8(next)
}

// tone_dots_hit_single reports whether (x, y) hits the closed single dot (including ring slack).
tone_dots_hit_single :: proc(td: ^Tone_Dots, x, y: i32) -> bool {
	if td.open || rect_empty(td.single_rect) {
		return false
	}
	pad := i32(td.ring_offset + td.ring_w + 1)
	hit_r := Rect{
		x = td.single_rect.x - pad,
		y = td.single_rect.y - pad,
		w = td.single_rect.w + pad * 2,
		h = td.single_rect.h + pad * 2,
	}
	return rect_contains(hit_r, x, y)
}

// tone_dots_hit_row returns the tone index under (x, y) when the 6-dot row is open.
tone_dots_hit_row :: proc(td: ^Tone_Dots, x, y: i32) -> (u8, bool) {
	if !td.open || rect_empty(td.row_rect) {
		return 0, false
	}
	pad := i32(td.ring_offset + td.sel_ring_w + 1)
	for k in 0 ..< TONE_COUNT {
		dr := tone_dots_dot_rect(td, k)
		hit_r := Rect{x = dr.x - 2, y = dr.y - pad, w = dr.w + 4, h = dr.h + pad * 2}
		if rect_contains(hit_r, x, y) {
			return u8(k), true
		}
	}
	return 0, false
}

// tone_dots_draw paints either the single dot or the 6-dot row over the search bar surface.
tone_dots_draw :: proc(td: ^Tone_Dots, c: ^canvas.Canvas, th: ^Theme) {
	if c == nil || th == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	colors := TONE_DOT_COLORS
	scale_px := max(f32(1.0), td.ring_w / 1.5)
	if !td.open {
		if rect_empty(td.single_rect) {
			return
		}
		cx := f32(td.single_rect.x) + f32(td.single_rect.w) * 0.5
		cy := f32(td.single_rect.y) + f32(td.single_rect.h) * 0.5
		rad := f32(td.dot_px) * 0.5
		fill_circle(c, cx, cy, rad, colors[min(td.tone, TONE_COUNT - 1)])
		stroke_circle_ring(c, cx, cy, max(f32(0.5), rad - scale_px * 0.5), scale_px, th.dot_inset)
		stroke_circle_ring(c, cx, cy, rad + td.ring_offset, td.ring_w, th.dot_ring)
		return
	}

	if rect_empty(td.row_rect) {
		return
	}
	for k in 0 ..< TONE_COUNT {
		dr := tone_dots_dot_rect(td, k)
		cx := f32(dr.x) + f32(dr.w) * 0.5
		cy := f32(dr.y) + f32(dr.h) * 0.5
		rad := f32(td.dot_px) * 0.5
		fill_circle(c, cx, cy, rad, colors[k])
		stroke_circle_ring(c, cx, cy, max(f32(0.5), rad - scale_px * 0.5), scale_px, th.dot_inset)
		if u8(k) == td.tone {
			stroke_circle_ring(c, cx, cy, rad + td.ring_offset, td.sel_ring_w, th.text)
		}
	}
}
