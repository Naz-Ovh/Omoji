package ui

import "onaz:gfx/canvas"

// Tone_Picker is a single-row popup for choosing a variant from a cell strip.
Tone_Picker :: struct {
	open:     bool,
	bounds:   Rect,
	cell:     Size,
	count:    int,
	selected: int,
}

// Tone_Action reports how a Tone_Picker responded to an event.
Tone_Action :: enum u8 {
	Ignored,
	Moved,
	Picked,
	Closed,
}

// TONE_PICKER_PAD is the inner pixel margin around variant cells.
@(private)
TONE_PICKER_PAD :: i32(4)

// tone_picker_cell_rect returns the screen rectangle of variant cell index.
@(private)
tone_picker_cell_rect :: proc(tp: ^Tone_Picker, index: int) -> Rect {
	if !tp.open || index < 0 || index >= tp.count {
		return {}
	}
	return Rect{
		x = tp.bounds.x + TONE_PICKER_PAD + i32(index) * tp.cell.w,
		y = tp.bounds.y + TONE_PICKER_PAD,
		w = tp.cell.w,
		h = tp.cell.h,
	}
}

// tone_picker_open positions the popup row clamped inside container and returns its bounds.
tone_picker_open :: proc(tp: ^Tone_Picker, anchor: Rect, container: Rect, cell: Size, count: int, initial: int) -> Rect {
	if count <= 0 || cell.w <= 0 || cell.h <= 0 {
		tp.open = false
		tp.bounds = {}
		tp.count = 0
		tp.selected = 0
		return {}
	}

	w := i32(count) * cell.w + TONE_PICKER_PAD * 2
	h := cell.h + TONE_PICKER_PAD * 2

	x := anchor.x + (anchor.w - w) / 2
	if w >= container.w {
		x = container.x
	} else {
		x = clamp(x, container.x, container.x + container.w - w)
	}

	y := anchor.y - h - 2
	if y < container.y {
		y = anchor.y + anchor.h + 2
	}
	if h >= container.h {
		y = container.y
	} else {
		y = clamp(y, container.y, container.y + container.h - h)
	}

	tp.open = true
	tp.bounds = Rect{x = x, y = y, w = w, h = h}
	tp.cell = cell
	tp.count = count
	tp.selected = clamp(initial, 0, count - 1)
	return tp.bounds
}

// tone_picker_close closes tp and returns its previous bounds for repainting.
tone_picker_close :: proc(tp: ^Tone_Picker) -> Rect {
	if !tp.open {
		return {}
	}
	prev := tp.bounds
	tp.open = false
	tp.bounds = {}
	tp.count = 0
	tp.selected = 0
	return prev
}

// tone_picker_hit returns the variant cell index under (x, y), if any.
@(private)
tone_picker_hit :: proc(tp: ^Tone_Picker, x, y: i32) -> (int, bool) {
	if !tp.open || tp.count <= 0 || tp.cell.w <= 0 || tp.cell.h <= 0 {
		return 0, false
	}
	inner := Rect{
		x = tp.bounds.x + TONE_PICKER_PAD,
		y = tp.bounds.y + TONE_PICKER_PAD,
		w = i32(tp.count) * tp.cell.w,
		h = tp.cell.h,
	}
	if !rect_contains(inner, x, y) {
		return 0, false
	}
	idx := int((x - inner.x) / tp.cell.w)
	if idx < 0 || idx >= tp.count {
		return 0, false
	}
	return idx, true
}

// tone_picker_move updates selection and returns the union of old and new cell rects.
@(private)
tone_picker_move :: proc(tp: ^Tone_Picker, target: int) -> (Tone_Action, Rect) {
	next := clamp(target, 0, tp.count - 1)
	if next == tp.selected {
		return .Ignored, {}
	}
	old_r := tone_picker_cell_rect(tp, tp.selected)
	tp.selected = next
	new_r := tone_picker_cell_rect(tp, next)
	return .Moved, rect_union(old_r, new_r)
}

// tone_picker_handle processes keyboard selection, Escape, and pointer events.
tone_picker_handle :: proc(tp: ^Tone_Picker, ev: Event) -> (action: Tone_Action, damage: Rect) {
	if !tp.open || tp.count <= 0 {
		return .Ignored, {}
	}

	#partial switch e in ev {
	case Key_Event:
		#partial switch e.key {
		case .Left:
			return tone_picker_move(tp, tp.selected - 1)
		case .Right:
			return tone_picker_move(tp, tp.selected + 1)
		case .Home:
			return tone_picker_move(tp, 0)
		case .End:
			return tone_picker_move(tp, tp.count - 1)
		case .Enter, .Shift_Enter:
			return .Picked, tp.bounds
		case .Escape:
			return .Closed, tone_picker_close(tp)
		}
	case Pointer_Move:
		idx, hit := tone_picker_hit(tp, e.x, e.y)
		if hit {
			return tone_picker_move(tp, idx)
		}
	case Pointer_Click:
		if !rect_contains(tp.bounds, e.x, e.y) {
			return .Closed, tone_picker_close(tp)
		}
		idx, hit := tone_picker_hit(tp, e.x, e.y)
		if hit {
			tp.selected = idx
			return .Picked, tp.bounds
		}
	}
	return .Ignored, {}
}

// tone_picker_draw renders the popup frame and cells intersecting the canvas clip.
tone_picker_draw :: proc(tp: ^Tone_Picker, c: ^canvas.Canvas, th: ^Theme, draw_cell: Grid_Cell_Proc, user: rawptr) {
	if !tp.open || rect_empty(tp.bounds) || c == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, tp.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	fill_rounded_rect(c, tp.bounds, th.radius, th.border)
	if tp.bounds.w > 2 && tp.bounds.h > 2 {
		inner := Rect{tp.bounds.x + 1, tp.bounds.y + 1, tp.bounds.w - 2, tp.bounds.h - 2}
		fill_rounded_rect(c, inner, max(i32(0), th.radius - 1), th.surface)
	}
	if draw_cell == nil {
		return
	}
	for i in 0 ..< tp.count {
		cell_r := tone_picker_cell_rect(tp, i)
		if rect_empty(canvas.intersect(cell_r, c.clip)) {
			continue
		}
		draw_cell(c, cell_r, i, i == tp.selected, false, user)
	}
}
