package ui

import "onaz:gfx/canvas"

// Icon_Kind identifies a stroked 20x20 vector icon from the Islands design.
Icon_Kind :: enum u8 {
	Frequent,
	Smileys,
	People,
	Animals,
	Food,
	Travel,
	Activities,
	Objects,
	Symbols,
	Flags,
	Search,
	Return,
}

@(private)
ARC_K :: f32(0.55228475)

@(private)
CUBIC_STEPS :: 8

@(private)
Icon_Path :: struct {
	pts: [64][2]f32,
	n:   int,
	ox:  f32,
	oy:  f32,
	s:   f32,
}

@(private)
ip_pt :: proc(p: ^Icon_Path, vx, vy: f32) -> [2]f32 {
	return {p.ox + vx * p.s, p.oy + vy * p.s}
}

@(private)
ip_reset :: proc(p: ^Icon_Path, vx, vy: f32) {
	p.pts[0] = ip_pt(p, vx, vy)
	p.n = 1
}

@(private)
ip_line :: proc(p: ^Icon_Path, vx, vy: f32) {
	if p.n < len(p.pts) {
		p.pts[p.n] = ip_pt(p, vx, vy)
		p.n += 1
	}
}

// ip_cubic appends a cubic Bezier flattened into CUBIC_STEPS line segments (no trig).
@(private)
ip_cubic :: proc(p: ^Icon_Path, x1, y1, x2, y2, x3, y3: f32) {
	if p.n == 0 {
		return
	}
	p0 := p.pts[p.n - 1]
	p1 := ip_pt(p, x1, y1)
	p2 := ip_pt(p, x2, y2)
	p3 := ip_pt(p, x3, y3)
	for i in 1 ..= CUBIC_STEPS {
		if p.n >= len(p.pts) {
			break
		}
		t := f32(i) / f32(CUBIC_STEPS)
		u := 1 - t
		b0 := u * u * u
		b1 := 3 * u * u * t
		b2 := 3 * u * t * t
		b3 := t * t * t
		p.pts[p.n] = {
			b0 * p0[0] + b1 * p1[0] + b2 * p2[0] + b3 * p3[0],
			b0 * p0[1] + b1 * p1[1] + b2 * p2[1] + b3 * p3[1],
		}
		p.n += 1
	}
}

@(private)
ip_stroke :: proc(c: ^canvas.Canvas, p: ^Icon_Path, w: f32, color: canvas.Color, closed := false) {
	if p.n >= 2 {
		canvas.stroke_polyline(c, p.pts[:p.n], w, color, closed)
	}
}

@(private)
ip_circle :: proc(c: ^canvas.Canvas, p: ^Icon_Path, cx, cy, r, w: f32, color: canvas.Color) {
	canvas.stroke_circle(c, p.ox + cx * p.s, p.oy + cy * p.s, r * p.s, w, color)
}

@(private)
ip_seg :: proc(c: ^canvas.Canvas, p: ^Icon_Path, x0, y0, x1, y1, w: f32, color: canvas.Color) {
	canvas.stroke_line(c, p.ox + x0 * p.s, p.oy + y0 * p.s, p.ox + x1 * p.s, p.oy + y1 * p.s, w, color)
}

// draw_icon strokes a 20x20 viewBox vector icon into [x..x+size, y..y+size].
draw_icon :: proc(
	c: ^canvas.Canvas,
	kind: Icon_Kind,
	x, y, size, stroke_w: f32,
	color: canvas.Color,
) {
	if c == nil || size <= 0 || stroke_w <= 0 || u32(color) >> 24 == 0 {
		return
	}
	p := Icon_Path{ox = x, oy = y, s = size / 20.0}
	switch kind {
	case .Frequent:
		ip_circle(c, &p, 10, 10, 7, stroke_w, color)
		ip_reset(&p, 10, 6)
		ip_line(&p, 10, 10.2)
		ip_line(&p, 12.8, 12.0)
		ip_stroke(c, &p, stroke_w, color)
	case .Smileys:
		ip_circle(c, &p, 10, 10, 7, stroke_w, color)
		ip_reset(&p, 7, 11.8)
		ip_cubic(&p, 8.5, 13.8, 11.5, 13.8, 13, 11.8)
		ip_stroke(c, &p, stroke_w, color)
		ip_seg(c, &p, 7.6, 7.8, 7.6, 8.3, stroke_w, color)
		ip_seg(c, &p, 12.4, 7.8, 12.4, 8.3, stroke_w, color)
	case .People:
		ip_circle(c, &p, 10, 6.6, 3, stroke_w, color)
		ip_reset(&p, 4, 16.8)
		ip_cubic(&p, 4.5, 13.2, 7, 11.6, 10, 11.6)
		ip_cubic(&p, 13, 11.6, 15.5, 13.2, 16, 16.8)
		ip_stroke(c, &p, stroke_w, color)
	case .Animals:
		ip_circle(c, &p, 4.6, 9, 1.4, stroke_w, color)
		ip_circle(c, &p, 8, 5.4, 1.5, stroke_w, color)
		ip_circle(c, &p, 12, 5.4, 1.5, stroke_w, color)
		ip_circle(c, &p, 15.4, 9, 1.4, stroke_w, color)
		ip_reset(&p, 10, 10)
		ip_cubic(&p, 7.7, 10, 5.8, 12.3, 5.8, 14.2)
		ip_cubic(&p, 5.8, 16.9, 8.5, 16.1, 10, 16.1)
		ip_cubic(&p, 11.5, 16.1, 14.2, 16.9, 14.2, 14.2)
		ip_cubic(&p, 14.2, 12.3, 12.3, 10, 10, 10)
		ip_stroke(c, &p, stroke_w, color, closed = true)
	case .Food:
		ip_reset(&p, 4, 8.7)
		ip_cubic(&p, 4, 5.6, 6.7, 4, 10, 4)
		ip_cubic(&p, 13.3, 4, 16, 5.6, 16, 8.7)
		ip_stroke(c, &p, stroke_w, color, closed = true)
		ip_seg(c, &p, 3.5, 11.6, 16.5, 11.6, stroke_w, color)
		ip_reset(&p, 4, 14.2)
		ip_line(&p, 16, 14.2)
		ip_cubic(&p, 16, 15.6, 15, 16.5, 13.6, 16.5)
		ip_line(&p, 6.4, 16.5)
		ip_cubic(&p, 5, 16.5, 4, 15.6, 4, 14.2)
		ip_stroke(c, &p, stroke_w, color, closed = true)
	case .Travel:
		kr := f32(5.3) * ARC_K
		ip_reset(&p, 10, 17.3)
		ip_cubic(&p, 6.5, 13.6, 4.7, 11.2, 4.7, 8.6)
		ip_cubic(&p, 4.7, 8.6 - kr, 10 - kr, 3.3, 10, 3.3)
		ip_cubic(&p, 10 + kr, 3.3, 15.3, 8.6 - kr, 15.3, 8.6)
		ip_cubic(&p, 15.3, 11.2, 13.5, 13.6, 10, 17.3)
		ip_stroke(c, &p, stroke_w, color, closed = true)
		ip_circle(c, &p, 10, 8.6, 1.9, stroke_w, color)
	case .Activities:
		ip_circle(c, &p, 10, 10, 7, stroke_w, color)
		ip_seg(c, &p, 3, 10, 17, 10, stroke_w, color)
		ip_seg(c, &p, 10, 3, 10, 17, stroke_w, color)
		ip_reset(&p, 5.1, 5.1)
		ip_cubic(&p, 7.7, 7.8, 7.7, 12.2, 5.1, 14.9)
		ip_stroke(c, &p, stroke_w, color)
		ip_reset(&p, 14.9, 5.1)
		ip_cubic(&p, 12.3, 7.8, 12.3, 12.2, 14.9, 14.9)
		ip_stroke(c, &p, stroke_w, color)
	case .Objects:
		kr := f32(5.1) * ARC_K
		ip_reset(&p, 7.6, 14)
		ip_cubic(&p, 7.6, 12.3, 4.9, 11.2, 4.9, 8.0)
		ip_cubic(&p, 4.9, 8.0 - kr, 10 - kr, 2.9, 10, 2.9)
		ip_cubic(&p, 10 + kr, 2.9, 15.1, 8.0 - kr, 15.1, 8.0)
		ip_cubic(&p, 15.1, 11.2, 12.4, 12.3, 12.4, 14.0)
		ip_stroke(c, &p, stroke_w, color, closed = true)
		ip_seg(c, &p, 8, 17, 12, 17, stroke_w, color)
	case .Symbols:
		ip_reset(&p, 10, 16.5)
		ip_cubic(&p, 10, 16.5, 3.5, 12.7, 3.5, 8.2)
		ip_cubic(&p, 3.5, 6.0, 5.1, 4.5, 7.0, 4.5)
		ip_cubic(&p, 8.3, 4.5, 9.4, 5.2, 10.0, 6.3)
		ip_cubic(&p, 10.6, 5.2, 11.7, 4.5, 13.0, 4.5)
		ip_cubic(&p, 14.9, 4.5, 16.5, 6.0, 16.5, 8.2)
		ip_cubic(&p, 16.5, 12.7, 10.0, 16.5, 10.0, 16.5)
		ip_stroke(c, &p, stroke_w, color, closed = true)
	case .Flags:
		ip_seg(c, &p, 5, 17.5, 5, 3.5, stroke_w, color)
		ip_reset(&p, 5, 4.5)
		ip_cubic(&p, 8, 2.7, 11, 6.1, 15, 4.5)
		ip_line(&p, 15, 12)
		ip_cubic(&p, 11, 13.6, 8, 10.2, 5, 12)
		ip_stroke(c, &p, stroke_w, color)
	case .Search:
		ip_circle(c, &p, 9, 9, 5.5, stroke_w, color)
		ip_seg(c, &p, 13.2, 13.2, 17, 17, stroke_w, color)
	case .Return:
		kr := f32(2.5) * ARC_K
		ip_reset(&p, 16, 5)
		ip_line(&p, 16, 9.5)
		ip_cubic(&p, 16, 9.5 + kr, 13.5 + kr, 12, 13.5, 12)
		ip_line(&p, 4.5, 12)
		ip_stroke(c, &p, stroke_w, color)
		ip_reset(&p, 8, 8)
		ip_line(&p, 4, 12)
		ip_line(&p, 8, 16)
		ip_stroke(c, &p, stroke_w, color)
	}
}
