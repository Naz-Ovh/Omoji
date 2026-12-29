package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Status_Bar shows a left-aligned title and a right-aligned hint.
Status_Bar :: struct {
	bounds: Rect,
	title:  string,
	hint:   string,
}

// status_bar_layout assigns bounds to sb.
status_bar_layout :: proc(sb: ^Status_Bar, bounds: Rect) {
	sb.bounds = bounds
}

// status_bar_set updates title and hint, returning sb.bounds only when changed.
status_bar_set :: proc(sb: ^Status_Bar, title, hint: string) -> Rect {
	if sb.title == title && sb.hint == hint {
		return {}
	}
	sb.title = title
	sb.hint = hint
	return sb.bounds
}

// status_bar_draw paints the status bar background, border, title, and hint.
status_bar_draw :: proc(sb: ^Status_Bar, c: ^canvas.Canvas, eng: ^text.Engine, th: ^Theme) {
	if rect_empty(sb.bounds) || c == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, sb.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	canvas.fill_rect(c, c.clip, th.surface)
	canvas.fill_rect(c, Rect{x = sb.bounds.x, y = sb.bounds.y, w = sb.bounds.w, h = 1}, th.border)

	inner_x := sb.bounds.x + th.padding
	inner_w := max(i32(0), sb.bounds.w - th.padding * 2)
	if inner_w == 0 || eng == nil {
		return
	}

	_ = text.set_pixel_size(eng, th.small_px)
	baseline := text_baseline(eng, sb.bounds.y, sb.bounds.h)

	title_max := inner_w
	if len(sb.hint) > 0 {
		hint_w: i32
		if w, err := text.measure(eng, sb.hint); err == nil {
			hint_w = min(w, inner_w)
		}
		hint_x := inner_x + inner_w - hint_w
		_, _ = text.draw(eng, c, hint_x, baseline, sb.hint, th.text_muted, hint_w)
		title_max = max(i32(0), inner_w - hint_w - th.gap)
	}
	if len(sb.title) > 0 && title_max > 0 {
		_, _ = text.draw(eng, c, inner_x, baseline, sb.title, th.text, title_max)
	}
}
