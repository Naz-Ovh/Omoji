package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Label renders a single line of text clipped with an ellipsis inside its bounds.
Label :: struct {
	bounds:           Rect,
	text:             string,
	muted:            bool,
	align_right:      bool,
	capitalize_first: bool,
	font_px:          i32,
}

// text_baseline returns a vertically centered baseline inside [y, y+h).
@(private)
text_baseline :: proc(eng: ^text.Engine, y, h: i32) -> i32 {
	cap := text.cap_height(eng)
	if cap > 0 {
		return y + (h + cap) / 2
	}
	asc, desc, _ := text.metrics(eng)
	if asc + desc > 0 {
		return y + (h + asc - desc) / 2
	}
	return y + h / 2
}

// label_layout assigns bounds, text, and display flags to l.
label_layout :: proc(
	l: ^Label,
	bounds: Rect,
	text: string,
	muted := false,
	align_right := false,
	capitalize_first := false,
	font_px: i32 = 0,
) {
	l.bounds = bounds
	l.text = text
	l.muted = muted
	l.align_right = align_right
	l.capitalize_first = capitalize_first
	l.font_px = font_px
}

// label_draw paints l inside its bounds and the active canvas clip.
label_draw :: proc(l: ^Label, c: ^canvas.Canvas, eng: ^text.Engine, th: ^Theme) {
	if rect_empty(l.bounds) || len(l.text) == 0 || c == nil || eng == nil || th == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, l.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	px := l.font_px if l.font_px > 0 else th.name_px
	_ = text.set_pixel_size(eng, px)
	baseline := text_baseline(eng, l.bounds.y, l.bounds.h)
	color := th.text_muted if l.muted else th.text

	draw_str := l.text
	cap_buf: [128]u8
	if l.capitalize_first && len(l.text) > 0 && l.text[0] >= 'a' && l.text[0] <= 'z' {
		n := min(len(l.text), len(cap_buf))
		copy(cap_buf[:n], l.text[:n])
		cap_buf[0] -= 'a' - 'A'
		draw_str = string(cap_buf[:n])
	}

	x := l.bounds.x
	if l.align_right {
		tw: i32
		if w, err := text.measure(eng, draw_str); err == nil {
			tw = min(w, l.bounds.w)
		}
		x = l.bounds.x + max(i32(0), l.bounds.w - tw)
	}
	_, _ = text.draw(eng, c, x, baseline, draw_str, color, l.bounds.w)
}
