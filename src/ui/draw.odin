package ui

import "core:math"
import "onaz:gfx/canvas"

// div255 divides a channel product by 255 with rounding.
@(private)
div255 :: proc(x: u32) -> u32 {
	x2 := x + 128
	return (x2 + (x2 >> 8)) >> 8
}

// over_pixel composites a premultiplied ARGB source pixel over dst.
@(private)
over_pixel :: proc(dst, src: u32) -> u32 {
	inv := 255 - (src >> 24)
	a := (src >> 24) + div255((dst >> 24) * inv)
	r := ((src >> 16) & 255) + div255(((dst >> 16) & 255) * inv)
	g := ((src >> 8) & 255) + div255(((dst >> 8) & 255) * inv)
	b := (src & 255) + div255((dst & 255) * inv)
	return a << 24 | r << 16 | g << 8 | b
}

// scale_pixel multiplies all premultiplied ARGB channels by coverage in 0..255.
@(private)
scale_pixel :: proc(color, cov: u32) -> u32 {
	return(
		div255((color >> 24) * cov) << 24 |
		div255(((color >> 16) & 255) * cov) << 16 |
		div255(((color >> 8) & 255) * cov) << 8 |
		div255((color & 255) * cov) \
	)
}

// blend_cov_pixel blends src scaled by cov onto c.pixels[idx].
@(private)
blend_cov_pixel :: proc(c: ^canvas.Canvas, idx: int, src: u32, cov: u32) {
	if cov == 0 {
		return
	}
	sc := src if cov == 255 else scale_pixel(src, cov)
	if (sc >> 24) == 255 {
		c.pixels[idx] = sc
	} else {
		c.pixels[idx] = over_pixel(c.pixels[idx], sc)
	}
}

// lerp_color_row interpolates two premultiplied ARGB colors along y in [y0, y0+h).
lerp_color_row :: proc(top, bot: canvas.Color, y, y0, h: i32) -> canvas.Color {
	if h <= 1 || y <= y0 {
		return top
	}
	if y >= y0 + h - 1 {
		return bot
	}
	t := u32((i64(y - y0) * 255 + i64(h - 1) / 2) / i64(h - 1))
	inv := 255 - t
	tc := u32(top)
	bc := u32(bot)
	a := div255((tc >> 24) * inv + (bc >> 24) * t)
	r := div255(((tc >> 16) & 255) * inv + ((bc >> 16) & 255) * t)
	g := div255(((tc >> 8) & 255) * inv + ((bc >> 8) & 255) * t)
	b := div255((tc & 255) * inv + (bc & 255) * t)
	return canvas.Color(a << 24 | r << 16 | g << 8 | b)
}

// rounded_rect_coverage returns antialiased SDF coverage 0..255 at local pixel (lx, ly).
rounded_rect_coverage :: proc(lx, ly, w, h, rad: i32) -> u32 {
	if lx < 0 || ly < 0 || lx >= w || ly >= h {
		return 0
	}
	rc := clamp(rad, 0, min(w, h) / 2)
	if rc <= 0 {
		return 255
	}
	px := f32(lx) + 0.5
	py := f32(ly) + 0.5
	if lx >= w - rc {
		px = f32(w - 1 - lx) + 0.5
	}
	if ly >= h - rc {
		py = f32(h - 1 - ly) + 0.5
	}
	rf := f32(rc)
	if px >= rf || py >= rf {
		return 255
	}
	dx := rf - px
	dy := rf - py
	d2 := dx * dx + dy * dy
	r_in := max(f32(0), rf - 0.5)
	r_out := rf + 0.5
	if d2 <= r_in * r_in {
		return 255
	}
	if d2 >= r_out * r_out {
		return 0
	}
	d := math.sqrt(d2)
	return u32(clamp(r_out - d, 0, 1) * 255 + 0.5)
}

// fill_rounded_rect_corners draws corner pixels for one row of a rounded rectangle.
@(private)
fill_rr_row_corners :: proc(c: ^canvas.Canvas, r, bounds: Rect, y, rad: i32, src: u32) {
	row := int(y) * int(c.stride)
	ly := y - r.y
	lx0 := max(bounds.x, r.x)
	lx1 := min(bounds.x + bounds.w, r.x + rad)
	for x in lx0 ..< lx1 {
		blend_cov_pixel(c, row + int(x), src, rounded_rect_coverage(x - r.x, ly, r.w, r.h, rad))
	}
	rx0 := max(bounds.x, r.x + r.w - rad)
	rx1 := min(bounds.x + bounds.w, r.x + r.w)
	for x in rx0 ..< rx1 {
		blend_cov_pixel(c, row + int(x), src, rounded_rect_coverage(x - r.x, ly, r.w, r.h, rad))
	}
}

// fill_rounded_rect draws an antialiased rounded rectangle without libm trig/exp.
fill_rounded_rect :: proc(c: ^canvas.Canvas, r: Rect, radius: i32, color: canvas.Color) {
	if c == nil || rect_empty(r) || u32(color) >> 24 == 0 {
		return
	}
	rad := clamp(radius, 0, min(r.w, r.h) / 2)
	if rad <= 0 {
		canvas.fill_rect(c, r, color)
		return
	}
	bounds := canvas.intersect(canvas.intersect(r, c.clip), {0, 0, c.width, c.height})
	if bounds.w == 0 || bounds.h == 0 {
		return
	}
	if r.h > 2 * rad {
		canvas.fill_rect(c, Rect{r.x, r.y + rad, r.w, r.h - 2 * rad}, color)
	}
	mid_w := r.w - 2 * rad
	src := u32(color)
	top_y0 := max(bounds.y, r.y)
	top_y1 := min(bounds.y + bounds.h, r.y + rad)
	for y in top_y0 ..< top_y1 {
		fill_rr_row_corners(c, r, bounds, y, rad, src)
		if mid_w > 0 {
			canvas.fill_rect(c, Rect{r.x + rad, y, mid_w, 1}, color)
		}
	}
	bot_y0 := max(bounds.y, r.y + r.h - rad)
	bot_y1 := min(bounds.y + bounds.h, r.y + r.h)
	for y in bot_y0 ..< bot_y1 {
		fill_rr_row_corners(c, r, bounds, y, rad, src)
		if mid_w > 0 {
			canvas.fill_rect(c, Rect{r.x + rad, y, mid_w, 1}, color)
		}
	}
}

// fill_rounded_rect_vgrad draws an antialiased rounded rect with a vertical gradient.
fill_rounded_rect_vgrad :: proc(
	c: ^canvas.Canvas,
	r: Rect,
	radius: i32,
	grad_y0, grad_h: i32,
	top, bot: canvas.Color,
) {
	if c == nil || rect_empty(r) {
		return
	}
	if u32(top) >> 24 == 0 && u32(bot) >> 24 == 0 {
		return
	}
	bounds := canvas.intersect(canvas.intersect(r, c.clip), {0, 0, c.width, c.height})
	if bounds.w == 0 || bounds.h == 0 {
		return
	}
	rad := clamp(radius, 0, min(r.w, r.h) / 2)
	mid_w := r.w - 2 * rad
	for y in bounds.y ..< bounds.y + bounds.h {
		col := lerp_color_row(top, bot, y, grad_y0, grad_h)
		src := u32(col)
		if src >> 24 == 0 {
			continue
		}
		ly := y - r.y
		if rad <= 0 || (ly >= rad && ly < r.h - rad) {
			canvas.fill_rect(c, Rect{r.x, y, r.w, 1}, col)
			continue
		}
		fill_rr_row_corners(c, r, bounds, y, rad, src)
		if mid_w > 0 {
			canvas.fill_rect(c, Rect{r.x + rad, y, mid_w, 1}, col)
		}
	}
}

// draw_piece_surface fills a floating piece gradient and its masked 1px inner edge.
draw_piece_surface :: proc(
	c: ^canvas.Canvas,
	r: Rect,
	radius: i32,
	grad_y0, grad_h: i32,
	th: ^Theme,
) {
	if c == nil || th == nil || rect_empty(r) {
		return
	}
	fill_rounded_rect_vgrad(c, r, radius, grad_y0, grad_h, th.surface_top, th.surface_bottom)
	edge := u32(th.inner_edge)
	if edge >> 24 == 0 {
		return
	}
	rad := clamp(radius, 0, min(r.w, r.h) / 2)
	inner_w := r.w - 2
	inner_h := r.h - 2
	if inner_w <= 0 || inner_h <= 0 {
		fill_rounded_rect(c, r, rad, th.inner_edge)
		return
	}
	bounds := canvas.intersect(canvas.intersect(r, c.clip), {0, 0, c.width, c.height})
	if bounds.w == 0 || bounds.h == 0 {
		return
	}
	inner_rad := max(i32(0), rad - 1)
	mid_w := r.w - 2 * rad
	mid_h := r.h - 2 * rad
	if mid_w > 0 {
		canvas.fill_rect(c, Rect{r.x + rad, r.y, mid_w, 1}, th.inner_edge)
		canvas.fill_rect(c, Rect{r.x + rad, r.y + r.h - 1, mid_w, 1}, th.inner_edge)
	}
	if mid_h > 0 {
		canvas.fill_rect(c, Rect{r.x, r.y + rad, 1, mid_h}, th.inner_edge)
		canvas.fill_rect(c, Rect{r.x + r.w - 1, r.y + rad, 1, mid_h}, th.inner_edge)
	}
	if rad <= 0 {
		return
	}
	// Four corner squares: mask inner edge strictly inside outer rounded rect coverage.
	corners := [4]Rect{
		{r.x, r.y, rad, rad},
		{r.x + r.w - rad, r.y, rad, rad},
		{r.x, r.y + r.h - rad, rad, rad},
		{r.x + r.w - rad, r.y + r.h - rad, rad, rad},
	}
	for cr in corners {
		cb := canvas.intersect(cr, bounds)
		if cb.w == 0 || cb.h == 0 {
			continue
		}
		for y in cb.y ..< cb.y + cb.h {
			row := int(y) * int(c.stride)
			ly := y - r.y
			for x in cb.x ..< cb.x + cb.w {
				lx := x - r.x
				cov_outer := rounded_rect_coverage(lx, ly, r.w, r.h, rad)
				if cov_outer == 0 {
					continue
				}
				cov_inner := rounded_rect_coverage(lx - 1, ly - 1, inner_w, inner_h, inner_rad)
				edge_cov := div255(cov_outer * (255 - cov_inner))
				blend_cov_pixel(c, row + int(x), edge, edge_cov)
			}
		}
	}
}

// fill_top_highlight draws a 1px highlight along the top edge masked by rounded corners.
fill_top_highlight :: proc(c: ^canvas.Canvas, r: Rect, radius: i32, color: canvas.Color) {
	if c == nil || rect_empty(r) || u32(color) >> 24 == 0 {
		return
	}
	bounds := canvas.intersect(canvas.intersect(r, c.clip), {0, 0, c.width, c.height})
	if bounds.w == 0 || bounds.h == 0 || r.y < bounds.y || r.y >= bounds.y + bounds.h {
		return
	}
	rad := clamp(radius, 0, min(r.w, r.h) / 2)
	if rad <= 0 {
		canvas.fill_rect(c, Rect{r.x, r.y, r.w, 1}, color)
		return
	}
	src := u32(color)
	fill_rr_row_corners(c, r, bounds, r.y, rad, src)
	mid_w := r.w - 2 * rad
	if mid_w > 0 {
		canvas.fill_rect(c, Rect{r.x + rad, r.y, mid_w, 1}, color)
	}
}

// fill_circle draws an antialiased filled circle using math.sqrt only (no trig).
fill_circle :: proc(c: ^canvas.Canvas, cx, cy, radius: f32, color: canvas.Color) {
	if c == nil || radius <= 0 || u32(color) >> 24 == 0 {
		return
	}
	pad := radius + 1
	area := Rect{
		x = i32(math.floor(cx - pad)),
		y = i32(math.floor(cy - pad)),
		w = i32(math.ceil(cx + pad)) - i32(math.floor(cx - pad)) + 1,
		h = i32(math.ceil(cy + pad)) - i32(math.floor(cy - pad)) + 1,
	}
	bounds := canvas.intersect(canvas.intersect(area, c.clip), {0, 0, c.width, c.height})
	if bounds.w == 0 || bounds.h == 0 {
		return
	}
	src := u32(color)
	r_out := radius + 0.5
	r_in := max(f32(0), radius - 0.5)
	r_out2 := r_out * r_out
	r_in2 := r_in * r_in
	for y in bounds.y ..< bounds.y + bounds.h {
		dy := f32(y) + 0.5 - cy
		dy2 := dy * dy
		if dy2 >= r_out2 {
			continue
		}
		row := int(y) * int(c.stride)
		dx_out := math.sqrt(r_out2 - dy2)
		ox0 := max(bounds.x, i32(math.floor(cx - dx_out)))
		ox1 := min(bounds.x + bounds.w, i32(math.ceil(cx + dx_out)))
		ix0 := ox1
		ix1 := ox1
		if dy2 < r_in2 {
			dx_in := math.sqrt(r_in2 - dy2)
			ix0 = clamp(i32(math.ceil(cx - dx_in)), ox0, ox1)
			ix1 = clamp(i32(math.floor(cx + dx_in)), ix0, ox1)
		}
		for x in ox0 ..< ix0 {
			dx := f32(x) + 0.5 - cx
			cov := u32(clamp(r_out - math.sqrt(dx * dx + dy2), 0, 1) * 255 + 0.5)
			blend_cov_pixel(c, row + int(x), src, cov)
		}
		if ix1 > ix0 {
			canvas.fill_rect(c, Rect{ix0, y, ix1 - ix0, 1}, color)
		}
		for x in ix1 ..< ox1 {
			dx := f32(x) + 0.5 - cx
			cov := u32(clamp(r_out - math.sqrt(dx * dx + dy2), 0, 1) * 255 + 0.5)
			blend_cov_pixel(c, row + int(x), src, cov)
		}
	}
}

// stroke_circle_ring draws an antialiased circular ring using math.sqrt only.
stroke_circle_ring :: proc(c: ^canvas.Canvas, cx, cy, radius, width: f32, color: canvas.Color) {
	if c == nil || radius < 0 || width <= 0 || u32(color) >> 24 == 0 {
		return
	}
	canvas.stroke_circle(c, cx, cy, radius, width, color)
}
