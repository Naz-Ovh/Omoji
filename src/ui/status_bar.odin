package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Status_Item_Proc paints one staged item slot inside the status bar.
Status_Item_Proc :: proc(c: ^canvas.Canvas, slot: Rect, index: int, user: rawptr)

// Status_Bar shows a left-aligned title (or item strip) and a right-aligned hint.
Status_Bar :: struct {
	bounds:     Rect,
	title:      string,
	hint:       string,
	item_count: int,
	item_size:  i32,
	item_rev:   u32,
}

// status_bar_layout assigns bounds to sb.
status_bar_layout :: proc(sb: ^Status_Bar, bounds: Rect) {
	sb.bounds = bounds
}

// status_bar_set updates title and hint, returning sb.bounds only when changed.
status_bar_set :: proc(sb: ^Status_Bar, title, hint: string) -> Rect {
	if sb.item_count == 0 && sb.title == title && sb.hint == hint {
		return {}
	}
	sb.item_count = 0
	sb.title = title
	sb.hint = hint
	return sb.bounds
}

// status_bar_set_items switches the left side to an item strip, returning sb.bounds when changed.
status_bar_set_items :: proc(sb: ^Status_Bar, count: int, item_size: i32, hint: string, revision: u32) -> Rect {
	if sb.item_count == count && sb.item_size == item_size && sb.hint == hint && sb.item_rev == revision {
		return {}
	}
	sb.item_count = max(0, count)
	sb.item_size = item_size
	sb.item_rev = revision
	sb.title = ""
	sb.hint = hint
	return sb.bounds
}

// status_bar_draw paints the status bar background, border, title or item strip, and hint.
status_bar_draw :: proc(
	sb: ^Status_Bar,
	c: ^canvas.Canvas,
	eng: ^text.Engine,
	th: ^Theme,
	draw_item: Status_Item_Proc = nil,
	user: rawptr = nil,
) {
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

	left_max := inner_w
	if len(sb.hint) > 0 {
		hint_w: i32
		if w, err := text.measure(eng, sb.hint); err == nil {
			hint_w = min(w, inner_w)
		}
		hint_x := inner_x + inner_w - hint_w
		_, _ = text.draw(eng, c, hint_x, baseline, sb.hint, th.text_muted, hint_w)
		left_max = max(i32(0), inner_w - hint_w - th.gap)
	}
	if sb.item_count > 0 && draw_item != nil && left_max > 0 {
		slot_px := sb.item_size if sb.item_size > 0 else max(i32(12), sb.bounds.h - 4)
		slot_px = min(slot_px, max(i32(1), sb.bounds.h - 2))
		step := slot_px + max(i32(2), th.gap / 2)
		if left_max >= slot_px {
			max_vis := int((left_max - slot_px) / step) + 1
			first := max(0, sb.item_count - max_vis)
			slot_y := sb.bounds.y + (sb.bounds.h - slot_px) / 2
			x := inner_x
			for i in first ..< sb.item_count {
				slot := Rect{x = x, y = slot_y, w = slot_px, h = slot_px}
				if !rect_empty(canvas.intersect(slot, c.clip)) {
					draw_item(c, slot, i, user)
				}
				x += step
			}
		}
		return
	}
	if len(sb.title) > 0 && left_max > 0 {
		_, _ = text.draw(eng, c, inner_x, baseline, sb.title, th.text, left_max)
	}
}
