package ui

import "core:unicode/utf8"
import "onaz:gfx/canvas"
import "onaz:gfx/text"

// SEARCH_CAP is the fixed UTF-8 byte capacity of a Search_Field buffer.
SEARCH_CAP :: 128

// Search_Field is a single-line UTF-8 text input with a static caret.
Search_Field :: struct {
	bounds:      Rect,
	buf:         [SEARCH_CAP]u8,
	len:         int,
	caret:       int,
	placeholder: string,
}

// Search_Action reports how a Search_Field responded to an event.
Search_Action :: enum u8 {
	Ignored,
	Changed,
	Cleared,
}

// search_field_layout assigns bounds to sf.
search_field_layout :: proc(sf: ^Search_Field, bounds: Rect) {
	sf.bounds = bounds
	sf.len = clamp(sf.len, 0, SEARCH_CAP)
	sf.caret = clamp(sf.caret, 0, sf.len)
}

// search_field_text returns the current query slice backed by sf.buf.
search_field_text :: proc(sf: ^Search_Field) -> string {
	return string(sf.buf[:clamp(sf.len, 0, SEARCH_CAP)])
}

// search_field_clear empties sf and returns its bounds when content changed.
search_field_clear :: proc(sf: ^Search_Field) -> Rect {
	if sf.len == 0 && sf.caret == 0 {
		return {}
	}
	sf.len = 0
	sf.caret = 0
	return sf.bounds
}

// search_insert_utf8 inserts non-control UTF-8 runes at sf.caret without splitting runes.
@(private)
search_insert_utf8 :: proc(sf: ^Search_Field, src: string) -> bool {
	inserted := false
	i := 0
	for i < len(src) {
		b := src[i]
		if b < 0x20 || b == 0x7f {
			i += 1
			continue
		}
		_, width := utf8.decode_rune_in_string(src[i:])
		if width <= 0 || i + width > len(src) {
			break
		}
		if sf.len + width > SEARCH_CAP {
			break
		}
		if sf.caret < sf.len {
			copy(sf.buf[sf.caret + width:sf.len + width], sf.buf[sf.caret:sf.len])
		}
		copy(sf.buf[sf.caret:sf.caret + width], src[i:i + width])
		sf.caret += width
		sf.len += width
		i += width
		inserted = true
	}
	return inserted
}

// search_delete_bytes removes [start, end) from sf.buf and moves caret to start.
@(private)
search_delete_bytes :: proc(sf: ^Search_Field, start, end: int) {
	if end < sf.len {
		copy(sf.buf[start:sf.len - (end - start)], sf.buf[end:sf.len])
	}
	sf.len -= end - start
	sf.caret = start
}

// search_field_handle updates sf for text and editing keys and returns damage.
search_field_handle :: proc(sf: ^Search_Field, ev: Event) -> (action: Search_Action, damage: Rect) {
	sf.len = clamp(sf.len, 0, SEARCH_CAP)
	sf.caret = clamp(sf.caret, 0, sf.len)

	#partial switch e in ev {
	case Text_Event:
		if search_insert_utf8(sf, e.text) {
			return .Changed, sf.bounds
		}
	case Key_Event:
		#partial switch e.key {
		case .Backspace:
			if e.ctrl {
				d := search_field_clear(sf)
				if !rect_empty(d) {
					return .Cleared, d
				}
				return .Ignored, {}
			}
			if sf.caret == 0 {
				return .Ignored, {}
			}
			_, width := utf8.decode_last_rune_in_string(string(sf.buf[:sf.caret]))
			if width <= 0 {
				width = 1
			}
			search_delete_bytes(sf, sf.caret - width, sf.caret)
			if sf.len == 0 {
				return .Cleared, sf.bounds
			}
			return .Changed, sf.bounds
		case .Delete:
			if sf.caret >= sf.len {
				return .Ignored, {}
			}
			_, width := utf8.decode_rune_in_string(string(sf.buf[sf.caret:sf.len]))
			if width <= 0 {
				width = 1
			}
			search_delete_bytes(sf, sf.caret, min(sf.len, sf.caret + width))
			if sf.len == 0 {
				return .Cleared, sf.bounds
			}
			return .Changed, sf.bounds
		case .Left:
			if sf.caret > 0 {
				_, width := utf8.decode_last_rune_in_string(string(sf.buf[:sf.caret]))
				sf.caret = max(0, sf.caret - max(1, width))
				return .Ignored, sf.bounds
			}
		case .Right:
			if sf.caret < sf.len {
				_, width := utf8.decode_rune_in_string(string(sf.buf[sf.caret:sf.len]))
				sf.caret = min(sf.len, sf.caret + max(1, width))
				return .Ignored, sf.bounds
			}
		case .Home:
			if sf.caret != 0 {
				sf.caret = 0
				return .Ignored, sf.bounds
			}
		case .End:
			if sf.caret != sf.len {
				sf.caret = sf.len
				return .Ignored, sf.bounds
			}
		}
	}
	return .Ignored, {}
}

// search_field_draw paints the query or placeholder and static accent caret (no background fill).
search_field_draw :: proc(sf: ^Search_Field, c: ^canvas.Canvas, eng: ^text.Engine, th: ^Theme) {
	if rect_empty(sf.bounds) || c == nil || th == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if !canvas.canvas_push_clip_rect(c, sf.bounds) {
		return
	}
	defer _ = canvas.canvas_pop_clip(c)
	if rect_empty(c.clip) || eng == nil {
		return
	}

	inner_x := sf.bounds.x
	inner_w := sf.bounds.w
	_ = text.set_pixel_size(eng, th.query_px)
	baseline := text_baseline(eng, sf.bounds.y, sf.bounds.h)

	caret_w := max(i32(2), th.query_px / 8)
	caret_gap := max(i32(2), th.query_px / 8)
	caret_h := min(max(i32(1), sf.bounds.h - 4), th.query_px + max(i32(4), th.query_px / 4))
	caret_y := sf.bounds.y + (sf.bounds.h - caret_h) / 2

	if sf.len == 0 {
		canvas.fill_rect(c, Rect{x = inner_x, y = caret_y, w = caret_w, h = caret_h}, th.accent)
		if len(sf.placeholder) > 0 {
			px := inner_x + caret_w + caret_gap
			pw := max(i32(0), inner_w - caret_w - caret_gap)
			if pw > 0 {
				_, _ = text.draw(eng, c, px, baseline, sf.placeholder, th.text_muted, pw)
			}
		}
		return
	}

	_, _ = text.draw(eng, c, inner_x, baseline, string(sf.buf[:sf.len]), th.text, inner_w)
	caret_dx: i32
	if sf.caret > 0 {
		if w, err := text.measure(eng, string(sf.buf[:sf.caret])); err == nil {
			caret_dx = w
		}
	}
	caret_x := min(inner_x + max(i32(0), inner_w - caret_w), inner_x + caret_dx)
	canvas.fill_rect(c, Rect{x = caret_x, y = caret_y, w = caret_w, h = caret_h}, th.accent)
}
