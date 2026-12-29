package ui

import "onaz:gfx/canvas"
import "onaz:gfx/text"

// Label renders a single line of text clipped to its bounds.
Label :: struct {
	bounds: Rect,
	text:   string,
	muted:  bool,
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

// label_layout assigns bounds, text, and muted flag to l.
label_layout :: proc(l: ^Label, bounds: Rect, text: string, muted := false) {
	l.bounds = bounds
	l.text = text
	l.muted = muted
}

// label_draw paints l inside its bounds and the active canvas clip.
label_draw :: proc(l: ^Label, c: ^canvas.Canvas, eng: ^text.Engine, th: ^Theme) {
	if rect_empty(l.bounds) || len(l.text) == 0 || c == nil || eng == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, l.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) {
		return
	}

	_ = text.set_pixel_size(eng, th.font_px)
	baseline := text_baseline(eng, l.bounds.y, l.bounds.h)
	color := th.text_muted if l.muted else th.text
	_, _ = text.draw(eng, c, l.bounds.x, baseline, l.text, color, l.bounds.w)
}
