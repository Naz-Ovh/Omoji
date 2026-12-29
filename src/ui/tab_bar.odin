package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Tab_Bar displays a single row of mutually exclusive text tabs.
Tab_Bar :: struct {
	bounds:           Rect,
	labels:           []string,
	active:           int,
	hovered_plus_one: int,
}

// Tab_Action reports whether the active tab changed.
Tab_Action :: enum u8 {
	Ignored,
	Changed,
}

// Tab_Draw_Proc draws the icon or label content inside one tab rectangle.
Tab_Draw_Proc :: proc(c: ^canvas.Canvas, tab_r: Rect, index: int, active, hovered: bool, user: rawptr)

// tab_bar_layout assigns bounds and tab labels and clamps selection indices.
tab_bar_layout :: proc(tb: ^Tab_Bar, bounds: Rect, labels: []string) {
	tb.bounds = bounds
	tb.labels = labels
	if len(labels) == 0 {
		tb.active = 0
		tb.hovered_plus_one = 0
		return
	}
	tb.active = clamp(tb.active, 0, len(labels) - 1)
	if tb.hovered_plus_one > len(labels) {
		tb.hovered_plus_one = 0
	}
}

// tab_rect returns the screen rectangle of tab index.
@(private)
tab_rect :: proc(tb: ^Tab_Bar, index: int) -> Rect {
	n := len(tb.labels)
	if n <= 0 || index < 0 || index >= n || rect_empty(tb.bounds) {
		return {}
	}
	x0 := tb.bounds.x + i32((i64(tb.bounds.w) * i64(index)) / i64(n))
	x1 := tb.bounds.x + i32((i64(tb.bounds.w) * i64(index + 1)) / i64(n))
	return Rect{x = x0, y = tb.bounds.y, w = max(i32(0), x1 - x0), h = tb.bounds.h}
}

// tab_hit returns the tab index under (x, y), if any.
@(private)
tab_hit :: proc(tb: ^Tab_Bar, x, y: i32) -> (int, bool) {
	n := len(tb.labels)
	if n <= 0 || !rect_contains(tb.bounds, x, y) {
		return 0, false
	}
	rel_x := i64(x - tb.bounds.x)
	idx := int((rel_x * i64(n)) / i64(tb.bounds.w))
	if idx < 0 || idx >= n {
		return 0, false
	}
	return idx, true
}

// tab_bar_handle processes Tab/Back_Tab navigation and pointer hover/click.
tab_bar_handle :: proc(tb: ^Tab_Bar, ev: Event) -> (action: Tab_Action, damage: Rect) {
	n := len(tb.labels)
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
			old := tb.active
			next := (old + n - 1) % n if e.shift else (old + 1) % n
			tb.active = next
			return .Changed, rect_union(tab_rect(tb, old), tab_rect(tb, next))
		case .Back_Tab:
			if n <= 1 {
				return .Ignored, {}
			}
			old := tb.active
			next := (old + n - 1) % n
			tb.active = next
			return .Changed, rect_union(tab_rect(tb, old), tab_rect(tb, next))
		}
	case Pointer_Move:
		idx, hit := tab_hit(tb, e.x, e.y)
		new_h := idx + 1 if hit else 0
		if new_h == tb.hovered_plus_one {
			return .Ignored, {}
		}
		old_r := tab_rect(tb, tb.hovered_plus_one - 1) if tb.hovered_plus_one > 0 else Rect{}
		new_r := tab_rect(tb, idx) if hit else Rect{}
		tb.hovered_plus_one = new_h
		return .Ignored, rect_union(old_r, new_r)
	case Pointer_Click:
		idx, hit := tab_hit(tb, e.x, e.y)
		if !hit || idx == tb.active {
			return .Ignored, {}
		}
		old := tb.active
		tb.active = idx
		return .Changed, rect_union(tab_rect(tb, old), tab_rect(tb, idx))
	}
	return .Ignored, {}
}

// tab_bar_draw paints all tabs intersecting the active canvas clip.
tab_bar_draw :: proc(
	tb: ^Tab_Bar,
	c: ^canvas.Canvas,
	eng: ^text.Engine,
	th: ^Theme,
	draw_tab: Tab_Draw_Proc = nil,
	user: rawptr = nil,
) {
	if rect_empty(tb.bounds) || c == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, tb.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	canvas.fill_rect(c, c.clip, th.bg)
	n := len(tb.labels)
	if n == 0 {
		return
	}

	baseline: i32
	if draw_tab == nil {
		if eng != nil {
			_ = text.set_pixel_size(eng, th.small_px)
		}
		baseline = text_baseline(eng, tb.bounds.y, tb.bounds.h) if eng != nil else tb.bounds.y + tb.bounds.h / 2
	}
	radius := min(th.radius, max(i32(0), tb.bounds.h / 4))

	for i in 0 ..< n {
		r := tab_rect(tb, i)
		if rect_empty(canvas.intersect(r, c.clip)) {
			continue
		}
		active := i == tb.active
		hovered := tb.hovered_plus_one == i + 1
		if active {
			fill_rounded_rect(c, r, radius, th.surface_selected)
			bar_h := min(i32(2), r.h)
			bar_inset := min(radius, max(i32(0), r.w / 4))
			canvas.fill_rect(c, Rect{x = r.x + bar_inset, y = r.y + r.h - bar_h, w = max(i32(0), r.w - bar_inset * 2), h = bar_h}, th.accent)
		} else if hovered {
			fill_rounded_rect(c, r, radius, th.surface_hover)
		}
		if draw_tab != nil {
			draw_tab(c, r, i, active, hovered, user)
			continue
		}
		if eng == nil || len(tb.labels[i]) == 0 {
			continue
		}
		max_w := max(i32(0), r.w - 8)
		if max_w == 0 {
			continue
		}
		tw: i32
		if w, err := text.measure(eng, tb.labels[i]); err == nil {
			tw = min(w, max_w)
		}
		tx := r.x + (r.w - tw) / 2
		color := th.text if active else th.text_muted
		_, _ = text.draw(eng, c, tx, baseline, tb.labels[i], color, max_w)
	}
}
