package ui

import "onaz:gfx/canvas"

// Rail displays a vertical stack of icon buttons for mutually exclusive groups.
Rail :: struct {
	bounds:           Rect,
	icons:            []Icon_Kind,
	active:           int,
	hovered_plus_one: int,
	btn_px:           i32,
	pad_y:            i32,
	stroke_w:         f32,
}

// Rail_Action reports whether the active rail item changed.
Rail_Action :: enum u8 {
	Ignored,
	Changed,
}

// rail_layout assigns bounds and icon kinds, spreading buttons evenly across the rail.
rail_layout :: proc(r: ^Rail, bounds: Rect, icons: []Icon_Kind, btn_px: i32, stroke_w: f32 = 1.5) {
	r.bounds = bounds
	r.icons = icons
	r.stroke_w = stroke_w if stroke_w > 0 else 1.5
	n := len(icons)
	if n == 0 || rect_empty(bounds) {
		r.active = -1
		r.hovered_plus_one = 0
		r.btn_px = 0
		r.pad_y = 0
		return
	}
	if r.active >= n {
		r.active = n - 1
	} else if r.active < -1 {
		r.active = -1
	}
	if r.hovered_plus_one > n {
		r.hovered_plus_one = 0
	}
	max_btn := min(bounds.w, max(i32(1), bounds.h / i32(n)))
	r.btn_px = clamp(btn_px, 1, max_btn)
	r.pad_y = max(i32(0), (bounds.w - r.btn_px) / 2)
	if r.pad_y * 2 + i32(n) * r.btn_px > bounds.h {
		r.pad_y = max(i32(0), (bounds.h - i32(n) * r.btn_px) / 2)
	}
}

// rail_button_rect returns the screen rectangle of button index.
rail_button_rect :: proc(r: ^Rail, index: int) -> Rect {
	n := len(r.icons)
	if n <= 0 || index < 0 || index >= n || rect_empty(r.bounds) || r.btn_px <= 0 {
		return {}
	}
	x := r.bounds.x + (r.bounds.w - r.btn_px) / 2
	if n == 1 {
		y := r.bounds.y + (r.bounds.h - r.btn_px) / 2
		return Rect{x = x, y = y, w = r.btn_px, h = r.btn_px}
	}
	span := max(i32(0), r.bounds.h - r.pad_y * 2 - r.btn_px)
	y := r.bounds.y + r.pad_y + i32((i64(span) * i64(index)) / i64(n - 1))
	return Rect{x = x, y = y, w = r.btn_px, h = r.btn_px}
}

// rail_hit returns the button index under (x, y), if any.
@(private)
rail_hit :: proc(r: ^Rail, x, y: i32) -> (int, bool) {
	if !rect_contains(r.bounds, x, y) {
		return 0, false
	}
	for i in 0 ..< len(r.icons) {
		if rect_contains(rail_button_rect(r, i), x, y) {
			return i, true
		}
	}
	return 0, false
}

// rail_handle processes Tab/Back_Tab navigation and pointer hover/click.
rail_handle :: proc(r: ^Rail, ev: Event) -> (action: Rail_Action, damage: Rect) {
	n := len(r.icons)
	if n == 0 {
		return .Ignored, {}
	}

	#partial switch e in ev {
	case Key_Event:
		#partial switch e.key {
		case .Tab:
			if n <= 1 {
				return .Ignored, {}
			}
			old := r.active
			base := old if old >= 0 else 0
			next := (base + n - 1) % n if e.shift else (base + 1) % n
			r.active = next
			return .Changed, rect_union(rail_button_rect(r, old), rail_button_rect(r, next))
		case .Back_Tab:
			if n <= 1 {
				return .Ignored, {}
			}
			old := r.active
			base := old if old >= 0 else 0
			next := (base + n - 1) % n
			r.active = next
			return .Changed, rect_union(rail_button_rect(r, old), rail_button_rect(r, next))
		}
	case Pointer_Move:
		idx, hit := rail_hit(r, e.x, e.y)
		new_h := idx + 1 if hit else 0
		if new_h == r.hovered_plus_one {
			return .Ignored, {}
		}
		old_r := rail_button_rect(r, r.hovered_plus_one - 1) if r.hovered_plus_one > 0 else Rect{}
		new_r := rail_button_rect(r, idx) if hit else Rect{}
		r.hovered_plus_one = new_h
		return .Ignored, rect_union(old_r, new_r)
	case Pointer_Click:
		if e.button != 272 && e.button != 1 {
			return .Ignored, {}
		}
		idx, hit := rail_hit(r, e.x, e.y)
		if !hit || idx == r.active {
			return .Ignored, {}
		}
		old := r.active
		r.active = idx
		return .Changed, rect_union(rail_button_rect(r, old), rail_button_rect(r, idx))
	}
	return .Ignored, {}
}

// rail_draw paints all rail buttons intersecting the active canvas clip (no background fill).
rail_draw :: proc(r: ^Rail, c: ^canvas.Canvas, th: ^Theme) {
	if rect_empty(r.bounds) || c == nil || th == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, r.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	icon_sz := f32(min(th.icon_px, max(i32(8), r.btn_px - 4)))
	stroke_w := r.stroke_w if r.stroke_w > 0 else 1.5
	for kind, i in r.icons {
		br := rail_button_rect(r, i)
		if rect_empty(canvas.intersect(br, c.clip)) {
			continue
		}
		active := i == r.active
		hovered := r.hovered_plus_one == i + 1
		fg := th.text_muted
		if active {
			fill_rounded_rect(c, br, th.rail_btn_radius, th.accent)
			fg = th.accent_text
		} else if hovered {
			fill_rounded_rect(c, br, th.rail_btn_radius, th.hover)
			fg = th.text
		}
		ix := f32(br.x) + (f32(br.w) - icon_sz) * 0.5
		iy := f32(br.y) + (f32(br.h) - icon_sz) * 0.5
		draw_icon(c, kind, ix, iy, icon_sz, stroke_w, fg)
	}
}
