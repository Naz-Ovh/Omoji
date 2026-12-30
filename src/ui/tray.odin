package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Tray_Item_Proc paints one collected emoji slot inside the tray.
Tray_Item_Proc :: proc(c: ^canvas.Canvas, slot: Rect, index: int, user: rawptr)

// Tray_Action reports whether the user clicked the tray's Insert button.
Tray_Action :: enum u8 {
	Ignored,
	Activate,
}

// Tray displays collected items alongside an accent Insert button.
Tray :: struct {
	area:          Rect,
	bounds:        Rect,
	btn_rect:      Rect,
	item_count:    int,
	first_visible: int,
	slot_px:       i32,
	pad_x:         i32,
	item_gap:      i32,
	btn_gap:       i32,
	btn_pad_x:     i32,
	icon_px:       i32,
	icon_gap:      i32,
	icon_stroke:   f32,
	btn_hovered:   bool,
}

// tray_layout sizes the tray to its content (showing the last items that fit) inside area.
tray_layout :: proc(
	tr: ^Tray,
	area: Rect,
	item_count: int,
	btn_w, btn_h, slot_px, pad_x, item_gap, btn_gap, btn_pad_x, icon_px, icon_gap: i32,
	icon_stroke: f32 = 1.8,
) {
	tr.area = area
	tr.item_count = max(0, item_count)
	tr.slot_px = max(i32(8), slot_px)
	tr.pad_x = max(i32(0), pad_x)
	tr.item_gap = max(i32(0), item_gap)
	tr.btn_gap = max(i32(0), btn_gap)
	tr.btn_pad_x = max(i32(0), btn_pad_x)
	tr.icon_px = max(i32(8), icon_px)
	tr.icon_gap = max(i32(0), icon_gap)
	tr.icon_stroke = icon_stroke if icon_stroke > 0 else 1.8

	if tr.item_count == 0 || rect_empty(area) {
		tr.bounds = {}
		tr.btn_rect = {}
		tr.first_visible = 0
		tr.btn_hovered = false
		return
	}

	bw := min(max(i32(1), btn_w), max(i32(1), area.w - tr.pad_x * 2))
	bh := min(max(i32(1), btn_h), area.h)
	step := tr.slot_px + tr.item_gap
	fixed_w := tr.pad_x * 2 + tr.btn_gap + bw
	avail_items := max(i32(0), area.w - fixed_w)
	max_vis := 0
	if avail_items >= tr.slot_px {
		max_vis = 1 + int((avail_items - tr.slot_px) / step)
	}
	max_vis = min(max_vis, tr.item_count)
	tr.first_visible = max(0, tr.item_count - max_vis)

	items_w := i32(0)
	if max_vis > 0 {
		items_w = i32(max_vis) * tr.slot_px + i32(max_vis - 1) * tr.item_gap
	}
	total_w := min(area.w, fixed_w + items_w)
	tr.bounds = Rect{x = area.x, y = area.y, w = total_w, h = area.h}
	tr.btn_rect = Rect{
		x = tr.bounds.x + tr.bounds.w - tr.pad_x - bw,
		y = tr.bounds.y + (tr.bounds.h - bh) / 2,
		w = bw,
		h = bh,
	}
}

// tray_slot_rect returns the screen rectangle of collected item index if visible.
tray_slot_rect :: proc(tr: ^Tray, index: int) -> (Rect, bool) {
	if tr.item_count == 0 || index < tr.first_visible || index >= tr.item_count {
		return {}, false
	}
	vis_idx := index - tr.first_visible
	step := tr.slot_px + tr.item_gap
	x := tr.bounds.x + tr.pad_x + i32(vis_idx) * step
	y := tr.bounds.y + (tr.bounds.h - tr.slot_px) / 2
	return Rect{x = x, y = y, w = tr.slot_px, h = tr.slot_px}, true
}

// tray_handle handles hover and left-click on the tray's Insert button.
tray_handle :: proc(tr: ^Tray, ev: Event) -> (action: Tray_Action, damage: Rect) {
	if tr.item_count == 0 || rect_empty(tr.btn_rect) {
		return .Ignored, {}
	}
	#partial switch e in ev {
	case Pointer_Move:
		now_hover := rect_contains(tr.btn_rect, e.x, e.y)
		if now_hover != tr.btn_hovered {
			tr.btn_hovered = now_hover
			return .Ignored, tr.btn_rect
		}
	case Pointer_Click:
		if (e.button == 272 || e.button == 1) && rect_contains(tr.btn_rect, e.x, e.y) {
			return .Activate, {}
		}
	}
	return .Ignored, {}
}

// tray_draw paints collected slots and the accent Insert button (no tray background fill).
tray_draw :: proc(
	tr: ^Tray,
	c: ^canvas.Canvas,
	eng: ^text.Engine,
	th: ^Theme,
	draw_item: Tray_Item_Proc,
	user: rawptr,
) {
	if tr.item_count == 0 || rect_empty(tr.bounds) || c == nil || th == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, tr.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	if draw_item != nil {
		for i in tr.first_visible ..< tr.item_count {
			slot, ok := tray_slot_rect(tr, i)
			if !ok || rect_empty(canvas.intersect(slot, c.clip)) {
				continue
			}
			draw_item(c, slot, i, user)
		}
	}

	if rect_empty(tr.btn_rect) || rect_empty(canvas.intersect(tr.btn_rect, c.clip)) {
		return
	}
	fill_rounded_rect(c, tr.btn_rect, th.btn_radius, th.accent)
	if tr.btn_hovered {
		fill_rounded_rect(c, tr.btn_rect, th.btn_radius, th.hover)
	}
	if eng == nil {
		return
	}
	label := "Insert"
	_ = text.set_pixel_size(eng, th.btn_px)
	tw: i32
	if w, err := text.measure(eng, label); err == nil {
		tw = w
	}
	total_content := tw + tr.icon_gap + tr.icon_px
	tx := tr.btn_rect.x + max(tr.btn_pad_x, (tr.btn_rect.w - total_content) / 2)
	baseline := text_baseline(eng, tr.btn_rect.y, tr.btn_rect.h)
	_, _ = text.draw(eng, c, tx, baseline, label, th.accent_text, max(i32(0), tr.btn_rect.w - tr.btn_pad_x))
	ix := f32(tx + tw + tr.icon_gap)
	iy := f32(tr.btn_rect.y) + (f32(tr.btn_rect.h) - f32(tr.icon_px)) * 0.5
	draw_icon(c, .Return, ix, iy, f32(tr.icon_px), tr.icon_stroke, th.accent_text)
}
