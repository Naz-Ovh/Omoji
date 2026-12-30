package ui

import "onaz:gfx/canvas"

// scroll_thumb_rect computes the scroll thumb rectangle in the panel's right padding.
scroll_thumb_rect :: proc(
	grid_bounds: Rect,
	panel_bounds: Rect,
	scroll_row, visible_rows, total_rows: int,
	thumb_w, min_h: i32,
) -> (Rect, bool) {
	if total_rows <= visible_rows || visible_rows <= 0 || rect_empty(grid_bounds) || rect_empty(panel_bounds) {
		return {}, false
	}
	max_scroll := total_rows - visible_rows
	cur_scroll := clamp(scroll_row, 0, max_scroll)
	track_h := grid_bounds.h
	tw := max(i32(1), thumb_w)
	mh := min(track_h, max(i32(4), min_h))
	thumb_h := max(mh, i32((i64(track_h) * i64(visible_rows)) / i64(total_rows)))
	travel := max(i32(0), track_h - thumb_h)
	thumb_y := grid_bounds.y + i32((i64(travel) * i64(cur_scroll)) / i64(max_scroll))

	right_pad := max(i32(0), (panel_bounds.x + panel_bounds.w) - (grid_bounds.x + grid_bounds.w))
	thumb_x := grid_bounds.x + grid_bounds.w + max(i32(0), (right_pad - tw) / 2)
	if right_pad < tw {
		thumb_x = panel_bounds.x + panel_bounds.w - tw
	}
	return Rect{x = thumb_x, y = thumb_y, w = tw, h = thumb_h}, true
}

// scroll_thumb_draw paints the rounded scroll thumb pill using the theme's thumb color.
scroll_thumb_draw :: proc(c: ^canvas.Canvas, r: Rect, th: ^Theme) {
	if c == nil || th == nil || rect_empty(r) {
		return
	}
	fill_rounded_rect(c, r, max(i32(1), r.w / 2), th.thumb)
}
