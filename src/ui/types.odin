package ui

import "onaz:gfx/canvas"

// Rect is an axis-aligned half-open pixel rectangle.
Rect :: canvas.Rect

// Size holds a width and height in pixels.
Size :: struct {
	w, h: i32,
}

// Key identifies a navigation or editing key independent of backend keycodes.
Key :: enum u8 {
	None,
	Left,
	Right,
	Up,
	Down,
	Page_Up,
	Page_Down,
	Home,
	End,
	Tab,
	Back_Tab,
	Enter,
	Shift_Enter,
	Escape,
	Backspace,
	Delete,
	Quick_Pick,
}

// Key_Event reports a key press with modifier flags.
Key_Event :: struct {
	key:   Key,
	ctrl:  bool,
	shift: bool,
	digit: u8,
}

// Text_Event carries UTF-8 text input for the focused control.
Text_Event :: struct {
	text: string,
}

// Pointer_Move reports pointer motion in logical surface pixels.
Pointer_Move :: struct {
	x, y: i32,
}

// Pointer_Click reports a pointer button press in logical surface pixels.
Pointer_Click :: struct {
	x, y:   i32,
	button: u32,
}

// Pointer_Scroll reports discrete scroll steps (positive = down, negative = up).
Pointer_Scroll :: struct {
	x, y:  i32,
	steps: i32,
}

// Event is any input event routed to a UI component.
Event :: union {
	Key_Event,
	Text_Event,
	Pointer_Move,
	Pointer_Click,
	Pointer_Scroll,
}

// rect_empty reports whether r has zero or negative area.
rect_empty :: proc(r: Rect) -> bool {
	return r.w <= 0 || r.h <= 0
}

// rect_contains reports whether (x, y) lies inside the half-open rectangle r.
rect_contains :: proc(r: Rect, x, y: i32) -> bool {
	if r.w <= 0 || r.h <= 0 {
		return false
	}
	return x >= r.x && y >= r.y && i64(x) < i64(r.x) + i64(r.w) && i64(y) < i64(r.y) + i64(r.h)
}

// rect_union returns the smallest rectangle covering a and b, ignoring empty inputs.
rect_union :: proc(a, b: Rect) -> Rect {
	a_empty := rect_empty(a)
	b_empty := rect_empty(b)
	if a_empty && b_empty {
		return {}
	}
	if a_empty {
		return b
	}
	if b_empty {
		return a
	}
	x0 := min(i64(a.x), i64(b.x))
	y0 := min(i64(a.y), i64(b.y))
	x1 := max(i64(a.x) + i64(a.w), i64(b.x) + i64(b.w))
	y1 := max(i64(a.y) + i64(a.h), i64(b.y) + i64(b.h))
	return Rect{x = i32(x0), y = i32(y0), w = i32(x1 - x0), h = i32(y1 - y0)}
}

// isqrt_u64 returns floor(sqrt(n)) using integer math only (avoids libm).
@(private)
isqrt_u64 :: proc(n: u64) -> u64 {
	if n == 0 {
		return 0
	}
	bit := u64(1) << 62
	for bit > n {
		bit >>= 2
	}
	res: u64 = 0
	rem := n
	for bit != 0 {
		if rem >= res + bit {
			rem -= res + bit
			res = (res >> 1) + bit
		} else {
			res >>= 1
		}
		bit >>= 2
	}
	return res
}

// fill_rounded_rect draws a rounded rectangle with integer horizontal spans and zero libm calls.
fill_rounded_rect :: proc(c: ^canvas.Canvas, r: Rect, radius: i32, color: canvas.Color) {
	if rect_empty(r) {
		return
	}
	rad := clamp(radius, 0, min(r.w, r.h) / 2)
	if rad <= 0 {
		canvas.fill_rect(c, r, color)
		return
	}
	// Middle straight band.
	if r.h > 2 * rad {
		canvas.fill_rect(c, Rect{r.x, r.y + rad, r.w, r.h - 2 * rad}, color)
	}
	rad_sq := u64(rad) * u64(rad)
	for i in 0 ..< rad {
		dy := u64(rad - 1 - i)
		dx := i32(isqrt_u64(rad_sq - dy * dy))
		inset := rad - dx
		span_w := r.w - 2 * inset
		if span_w <= 0 {
			continue
		}
		canvas.fill_rect(c, Rect{r.x + inset, r.y + i, span_w, 1}, color)
		canvas.fill_rect(c, Rect{r.x + inset, r.y + r.h - 1 - i, span_w, 1}, color)
	}
}
