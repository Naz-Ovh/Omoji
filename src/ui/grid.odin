package ui

import "onaz:gfx/canvas"

// Grid manages scrolling, selection, and hover over a uniform cell grid.
Grid :: struct {
	bounds:           Rect,
	cell:             Size,
	cols:             int,
	visible_rows:     int,
	count:            int,
	scroll_row:       int,
	selected:         int,
	hovered_plus_one: int,
}

// BTN_RIGHT is the Linux input event code for the secondary pointer button.
BTN_RIGHT :: u32(273)

// Grid_Action reports how a Grid handled an event.
Grid_Action :: enum u8 {
	Ignored,
	Moved,
	Scrolled,
	Activated,
	Secondary_Activated,
	Variant_Requested,
	Boundary_Prev,
	Boundary_Next,
}

// Grid_Cell_Proc paints a single grid or tone-picker cell inside its rect.
Grid_Cell_Proc :: proc(c: ^canvas.Canvas, cell: Rect, index: int, selected, hovered: bool, user: rawptr)

// grid_total_rows returns the total number of rows needed for g.count items.
@(private)
grid_total_rows :: proc(g: ^Grid) -> int {
	if g.cols <= 0 || g.count <= 0 {
		return 0
	}
	return (g.count + g.cols - 1) / g.cols
}

// grid_max_scroll returns the maximum valid scroll_row for g.
@(private)
grid_max_scroll :: proc(g: ^Grid) -> int {
	if g.visible_rows <= 0 {
		return 0
	}
	return max(0, grid_total_rows(g) - g.visible_rows)
}

// grid_layout recomputes columns and visible rows and clamps indices.
grid_layout :: proc(g: ^Grid, bounds: Rect, cell: Size, count: int) {
	g.bounds = bounds
	g.cell = cell
	g.count = max(0, count)
	g.cols = int(bounds.w / cell.w) if cell.w > 0 && bounds.w > 0 else 0
	g.visible_rows = int(bounds.h / cell.h) if cell.h > 0 && bounds.h > 0 else 0
	if g.count == 0 {
		g.selected = 0
		g.scroll_row = 0
		g.hovered_plus_one = 0
		return
	}
	g.selected = clamp(g.selected, 0, g.count - 1)
	g.scroll_row = clamp(g.scroll_row, 0, grid_max_scroll(g))
	if g.hovered_plus_one > g.count {
		g.hovered_plus_one = 0
	}
}

// grid_cell_rect returns the screen rect for index if it is within visible rows.
grid_cell_rect :: proc(g: ^Grid, index: int) -> (Rect, bool) {
	if index < 0 || index >= g.count || g.cols <= 0 || g.visible_rows <= 0 || g.cell.w <= 0 || g.cell.h <= 0 {
		return {}, false
	}
	row := index / g.cols
	col := index % g.cols
	vis_row := row - g.scroll_row
	if vis_row < 0 || vis_row >= g.visible_rows {
		return {}, false
	}
	return Rect{
		x = g.bounds.x + i32(col) * g.cell.w,
		y = g.bounds.y + i32(vis_row) * g.cell.h,
		w = g.cell.w,
		h = g.cell.h,
	}, true
}

// grid_visible_range returns the half-open index range [start, end) currently visible.
grid_visible_range :: proc(g: ^Grid) -> (start, end: int) {
	if g.count <= 0 || g.cols <= 0 || g.visible_rows <= 0 {
		return 0, 0
	}
	start = clamp(g.scroll_row * g.cols, 0, g.count)
	end = clamp((g.scroll_row + g.visible_rows) * g.cols, start, g.count)
	return start, end
}

// grid_ensure_visible adjusts scroll_row so g.selected is visible, returning whether it moved.
@(private)
grid_ensure_visible :: proc(g: ^Grid) -> bool {
	if g.cols <= 0 || g.visible_rows <= 0 || g.count <= 0 {
		return false
	}
	sel_row := g.selected / g.cols
	old_scroll := g.scroll_row
	if sel_row < g.scroll_row {
		g.scroll_row = sel_row
	} else if sel_row >= g.scroll_row + g.visible_rows {
		g.scroll_row = sel_row - g.visible_rows + 1
	}
	g.scroll_row = clamp(g.scroll_row, 0, grid_max_scroll(g))
	return g.scroll_row != old_scroll
}

// grid_hit returns the item index at pointer coordinates (x, y), if any.
@(private)
grid_hit :: proc(g: ^Grid, x, y: i32) -> (int, bool) {
	if g.count <= 0 || g.cols <= 0 || g.visible_rows <= 0 || g.cell.w <= 0 || g.cell.h <= 0 {
		return 0, false
	}
	if !rect_contains(g.bounds, x, y) {
		return 0, false
	}
	col := int((x - g.bounds.x) / g.cell.w)
	vis_row := int((y - g.bounds.y) / g.cell.h)
	if col < 0 || col >= g.cols || vis_row < 0 || vis_row >= g.visible_rows {
		return 0, false
	}
	idx := (g.scroll_row + vis_row) * g.cols + col
	if idx < 0 || idx >= g.count {
		return 0, false
	}
	return idx, true
}

// grid_select clamps target to [0, g.count - 1] and scrolls so it is visible.
grid_select :: proc(g: ^Grid, target: int) {
	if g.count <= 0 {
		g.selected = 0
		g.scroll_row = 0
		return
	}
	g.selected = clamp(target, 0, g.count - 1)
	_ = grid_ensure_visible(g)
}

// grid_move_to updates selection and returns two cell rects unless scrolling occurred.
@(private)
grid_move_to :: proc(g: ^Grid, target: int) -> (action: Grid_Action, damage: Rect, damage2: Rect) {
	if g.count <= 0 {
		return .Ignored, {}, {}
	}
	next := clamp(target, 0, g.count - 1)
	if next == g.selected {
		return .Ignored, {}, {}
	}
	old_r, old_ok := grid_cell_rect(g, g.selected)
	g.selected = next
	if grid_ensure_visible(g) {
		return .Moved, g.bounds, {}
	}
	new_r, new_ok := grid_cell_rect(g, next)
	if old_ok && new_ok {
		return .Moved, old_r, new_r
	}
	return .Moved, new_r if new_ok else old_r, {}
}

// grid_handle handles keyboard navigation, activation, and pointer events with minimal damage.
grid_handle :: proc(g: ^Grid, ev: Event) -> (action: Grid_Action, damage: Rect, damage2: Rect) {
	#partial switch e in ev {
	case Key_Event:
		if g.count <= 0 {
			return .Ignored, {}, {}
		}
		#partial switch e.key {
		case .Left:
			if g.selected == 0 {
				return .Boundary_Prev, {}, {}
			}
			return grid_move_to(g, g.selected - 1)
		case .Right:
			if g.selected >= g.count - 1 {
				return .Boundary_Next, {}, {}
			}
			return grid_move_to(g, g.selected + 1)
		case .Up:
			if g.cols <= 0 || g.selected < g.cols {
				return .Boundary_Prev, {}, {}
			}
			return grid_move_to(g, g.selected - g.cols)
		case .Down:
			if g.cols <= 0 {
				return .Boundary_Next, {}, {}
			}
			cur_row := g.selected / g.cols
			last_row := (g.count - 1) / g.cols
			if cur_row >= last_row {
				return .Boundary_Next, {}, {}
			}
			return grid_move_to(g, g.selected + g.cols)
		case .Page_Up:
			if g.selected == 0 {
				return .Boundary_Prev, {}, {}
			}
			if g.cols <= 0 {
				return .Ignored, {}, {}
			}
			step := max(1, g.visible_rows) * g.cols
			return grid_move_to(g, g.selected - step)
		case .Page_Down:
			if g.selected >= g.count - 1 {
				return .Boundary_Next, {}, {}
			}
			if g.cols <= 0 {
				return .Ignored, {}, {}
			}
			step := max(1, g.visible_rows) * g.cols
			return grid_move_to(g, g.selected + step)
		case .Home:
			return grid_move_to(g, 0)
		case .End:
			return grid_move_to(g, g.count - 1)
		case .Enter:
			if e.ctrl {
				return .Secondary_Activated, {}, {}
			}
			if e.shift {
				return .Variant_Requested, {}, {}
			}
			return .Activated, {}, {}
		case .Shift_Enter:
			return .Variant_Requested, {}, {}
		}
	case Pointer_Move:
		idx, hit := grid_hit(g, e.x, e.y)
		new_h := idx + 1 if hit else 0
		if new_h == g.hovered_plus_one {
			return .Ignored, {}, {}
		}
		old_r: Rect
		old_ok: bool
		if g.hovered_plus_one > 0 {
			old_r, old_ok = grid_cell_rect(g, g.hovered_plus_one - 1)
		}
		new_r: Rect
		new_ok: bool
		if hit {
			new_r, new_ok = grid_cell_rect(g, idx)
		}
		g.hovered_plus_one = new_h
		if old_ok && new_ok {
			return .Ignored, old_r, new_r
		}
		return .Ignored, new_r if new_ok else old_r, {}
	case Pointer_Click:
		idx, hit := grid_hit(g, e.x, e.y)
		if !hit {
			return .Ignored, {}, {}
		}
		act: Grid_Action = .Secondary_Activated if e.button == BTN_RIGHT else .Activated
		if idx == g.selected {
			return act, {}, {}
		}
		old_r, old_ok := grid_cell_rect(g, g.selected)
		g.selected = idx
		new_r, new_ok := grid_cell_rect(g, idx)
		if old_ok && new_ok {
			return act, old_r, new_r
		}
		return act, new_r if new_ok else old_r, {}
	case Pointer_Scroll:
		if e.steps == 0 || g.count <= 0 || g.cols <= 0 || g.visible_rows <= 0 {
			return .Ignored, {}, {}
		}
		max_s := grid_max_scroll(g)
		if e.steps < 0 && g.scroll_row == 0 {
			return .Boundary_Prev, {}, {}
		}
		if e.steps > 0 && g.scroll_row >= max_s {
			return .Boundary_Next, {}, {}
		}
		next := clamp(g.scroll_row + int(e.steps), 0, max_s)
		if next == g.scroll_row {
			return .Ignored, {}, {}
		}
		g.scroll_row = next
		return .Scrolled, g.bounds, {}
	}
	return .Ignored, {}, {}
}

// grid_scroll_metrics returns scroll_row, visible_rows, and total_rows for g.
grid_scroll_metrics :: proc(g: ^Grid) -> (scroll_row, visible_rows, total_rows: int) {
	return g.scroll_row, g.visible_rows, grid_total_rows(g)
}

// grid_draw invokes draw_cell only for visible cells intersecting the canvas clip (no background fill).
grid_draw :: proc(g: ^Grid, c: ^canvas.Canvas, th: ^Theme, draw_cell: Grid_Cell_Proc, user: rawptr) {
	_ = th
	if rect_empty(g.bounds) || c == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, g.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	if draw_cell == nil {
		return
	}
	start, end := grid_visible_range(g)
	for i in start ..< end {
		cell_r, ok := grid_cell_rect(g, i)
		if !ok || rect_empty(canvas.intersect(cell_r, c.clip)) {
			continue
		}
		draw_cell(c, cell_r, i, i == g.selected, g.hovered_plus_one == i + 1, user)
	}
}
