package ui

import "core:math"
import "onaz:gfx/canvas"

// shadow_rect_bounds returns the pixel rectangle affected by spec around r.
shadow_rect_bounds :: proc(r: Rect, spec: Shadow_Spec) -> Rect {
	if rect_empty(r) || spec.blur <= 0 || u32(spec.color) >> 24 == 0 {
		return {}
	}
	sr := Rect{
		x = r.x - spec.spread,
		y = r.y + spec.offset_y - spec.spread,
		w = r.w + 2 * spec.spread,
		h = r.h + 2 * spec.spread,
	}
	if rect_empty(sr) {
		return {}
	}
	return Rect{
		x = sr.x - spec.blur,
		y = sr.y - spec.blur,
		w = sr.w + 2 * spec.blur,
		h = sr.h + 2 * spec.blur,
	}
}

// piece_shadow_bounds returns the union of r with both theme shadow layers.
piece_shadow_bounds :: proc(r: Rect, th: ^Theme) -> Rect {
	if th == nil || rect_empty(r) {
		return r
	}
	near := shadow_rect_bounds(r, th.near_shadow)
	far := shadow_rect_bounds(r, th.far_shadow)
	return rect_union(r, rect_union(near, far))
}

// subtract_opaque_row removes the opaque interior span of occ on row y from segs.
@(private)
subtract_opaque_row :: proc(segs: ^[8][2]i32, seg_count: ^int, occ: Rect, radius, y: i32) {
	if rect_empty(occ) || y < occ.y || y >= occ.y + occ.h {
		return
	}
	rad_o := clamp(radius, 0, min(occ.w, occ.h) / 2)
	skip_lo: i32
	skip_hi: i32
	if y >= occ.y + rad_o && y < occ.y + occ.h - rad_o {
		skip_lo = occ.x
		skip_hi = occ.x + occ.w
	} else {
		skip_lo = occ.x + rad_o
		skip_hi = occ.x + occ.w - rad_o
	}
	if skip_hi <= skip_lo {
		return
	}

	out: [8][2]i32
	out_n := 0
	for i in 0 ..< seg_count^ {
		a := segs[i][0]
		b := segs[i][1]
		if skip_hi <= a || skip_lo >= b {
			if out_n < len(out) {
				out[out_n] = {a, b}
				out_n += 1
			}
			continue
		}
		has_left := skip_lo > a
		has_right := skip_hi < b
		if has_left && has_right && out_n + 2 > len(out) {
			// Conservative fallback if fixed stack buffer is full: keep original segment.
			out[out_n] = {a, b}
			out_n += 1
			continue
		}
		if has_left && out_n < len(out) {
			out[out_n] = {a, skip_lo}
			out_n += 1
		}
		if has_right && out_n < len(out) {
			out[out_n] = {skip_hi, b}
			out_n += 1
		}
	}
	for i in 0 ..< out_n {
		segs[i] = out[i]
	}
	seg_count^ = out_n
}

// draw_shadow_span blends one horizontal shadow segment with rounded-box SDF smoothstep.
@(private)
draw_shadow_span :: proc(
	c: ^canvas.Canvas,
	row: int,
	x0, x1: i32,
	cx, hx, qy, srad_f, blur_f, inv_2blur: f32,
	src: u32,
) {
	for x in x0 ..< x1 {
		px := f32(x) + 0.5
		qx := abs(px - cx) - hx
		sd: f32
		if qx <= 0 && qy <= 0 {
			sd = max(qx, qy) - srad_f
		} else if qx <= 0 {
			sd = qy - srad_f
		} else if qy <= 0 {
			sd = qx - srad_f
		} else {
			sd = math.sqrt(qx * qx + qy * qy) - srad_f
		}
		if sd >= blur_f {
			continue
		}
		t := clamp((blur_f - sd) * inv_2blur, 0, 1)
		w := t * t * (3 - 2 * t)
		alpha := u32(w * 255 + 0.5)
		if alpha == 0 {
			continue
		}
		idx := row + int(x)
		c.pixels[idx] = over_pixel(c.pixels[idx], scale_pixel(src, alpha))
	}
}

// draw_piece_shadow renders a clip-invariant rounded-box drop shadow skipping opaque piece interiors.
draw_piece_shadow :: proc(
	c: ^canvas.Canvas,
	r: Rect,
	radius: i32,
	spec: Shadow_Spec,
	occluders: []Rect = nil,
) {
	if c == nil || rect_empty(r) || spec.blur <= 0 {
		return
	}
	src := u32(spec.color)
	if src >> 24 == 0 {
		return
	}
	sr := Rect{
		x = r.x - spec.spread,
		y = r.y + spec.offset_y - spec.spread,
		w = r.w + 2 * spec.spread,
		h = r.h + 2 * spec.spread,
	}
	if rect_empty(sr) {
		return
	}
	outer := Rect{
		x = sr.x - spec.blur,
		y = sr.y - spec.blur,
		w = sr.w + 2 * spec.blur,
		h = sr.h + 2 * spec.blur,
	}
	bounds := canvas.intersect(outer, canvas.intersect(c.clip, {0, 0, c.width, c.height}))
	if bounds.w == 0 || bounds.h == 0 {
		return
	}
	srad := clamp(max(i32(0), radius + spec.spread), 0, min(sr.w, sr.h) / 2)
	srad_f := f32(srad)
	cx := f32(sr.x) + f32(sr.w) * 0.5
	cy := f32(sr.y) + f32(sr.h) * 0.5
	hx := max(f32(0), f32(sr.w) * 0.5 - srad_f)
	hy := max(f32(0), f32(sr.h) * 0.5 - srad_f)
	blur_f := f32(spec.blur)
	inv_2blur := 1.0 / (2.0 * blur_f)
	mid_x0 := sr.x + srad
	mid_x1 := sr.x + sr.w - srad
	row_x0 := bounds.x
	row_x1 := bounds.x + bounds.w

	for y in bounds.y ..< bounds.y + bounds.h {
		segs: [8][2]i32
		segs[0] = {row_x0, row_x1}
		seg_count := 1

		subtract_opaque_row(&segs, &seg_count, r, radius, y)
		for occ in occluders {
			if seg_count == 0 {
				break
			}
			if occ == r {
				continue
			}
			subtract_opaque_row(&segs, &seg_count, occ, radius, y)
		}
		if seg_count == 0 {
			continue
		}

		row := int(y) * int(c.stride)
		py := f32(y) + 0.5
		qy := abs(py - cy) - hy
		if qy > 0 {
			row_sd := qy - srad_f
			row_alpha: u32
			row_scaled: u32
			if row_sd < blur_f {
				t := clamp((blur_f - row_sd) * inv_2blur, 0, 1)
				w := t * t * (3 - 2 * t)
				row_alpha = u32(w * 255 + 0.5)
				if row_alpha > 0 {
					row_scaled = scale_pixel(src, row_alpha)
				}
			}
			for i in 0 ..< seg_count {
				sx0 := segs[i][0]
				sx1 := segs[i][1]
				l_end := min(sx1, mid_x0)
				if l_end > sx0 {
					draw_shadow_span(c, row, sx0, l_end, cx, hx, qy, srad_f, blur_f, inv_2blur, src)
				}
				m_lo := max(sx0, mid_x0)
				m_hi := min(sx1, mid_x1)
				if row_alpha > 0 && m_hi > m_lo {
					for x in m_lo ..< m_hi {
						idx := row + int(x)
						if c.pixels[idx] == 0 {
							c.pixels[idx] = row_scaled
						} else {
							c.pixels[idx] = over_pixel(c.pixels[idx], row_scaled)
						}
					}
				}
				r_start := max(sx0, mid_x1)
				if sx1 > r_start {
					draw_shadow_span(c, row, r_start, sx1, cx, hx, qy, srad_f, blur_f, inv_2blur, src)
				}
			}
		} else {
			for i in 0 ..< seg_count {
				draw_shadow_span(c, row, segs[i][0], segs[i][1], cx, hx, qy, srad_f, blur_f, inv_2blur, src)
			}
		}
	}
}
