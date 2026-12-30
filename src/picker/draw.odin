package picker

import "core:strings"
import "onaz:gfx/canvas"
import "onaz:gfx/text"

import "../emoji"
import "../ui"

@(private)
Cell_Draw_Ctx :: struct {
	p:   ^Picker,
	eng: ^text.Engine,
}

// picker_draw repaints prev_damage union damage (or the full canvas) with clipping.
picker_draw :: proc(
	p: ^Picker,
	c: ^canvas.Canvas,
	eng: ^text.Engine,
	damage: []canvas.Rect,
	full: bool,
) {
	if c == nil || c.width <= 0 || c.height <= 0 {
		return
	}
	if full || p.prev_full || len(damage) == 0 {
		paint_region(p, c, eng, {0, 0, c.width, c.height})
	} else {
		for i in 0 ..< p.prev_damage_count {
			prev := p.prev_damage[i]
			covered := false
			for r in damage {
				if rect_contains_rect(r, prev) {
					covered = true
					break
				}
			}
			if covered {
				continue
			}
			paint_region(p, c, eng, prev)
		}
		for r in damage {
			paint_region(p, c, eng, r)
		}
	}
	canvas.reset_clip(c)
}

@(private)
paint_region :: proc(p: ^Picker, c: ^canvas.Canvas, eng: ^text.Engine, clip_rect: canvas.Rect) {
	if ui.rect_empty(clip_rect) {
		return
	}
	canvas.set_clip(c, clip_rect)
	if ui.rect_empty(c.clip) {
		return
	}

	th := &p.theme
	grad_y0 := p.content_rect.y
	grad_h := p.content_rect.h
	gp := p.grid_panel_rect
	rad := th.radius

	// Fast path: clip strictly inside grid panel's opaque interior skips shadows and other pieces.
	gp_inner := canvas.Rect{
		x = gp.x + max(i32(1), rad),
		y = gp.y + max(i32(1), rad),
		w = max(0, gp.w - 2 * max(i32(1), rad)),
		h = max(0, gp.h - 2 * max(i32(1), rad)),
	}
	if !ui.rect_empty(gp_inner) && rect_contains_rect(gp_inner, c.clip) {
		ui.fill_rounded_rect_vgrad(c, gp, rad, grad_y0, grad_h, th.surface_top, th.surface_bottom)
		draw_grid_contents(p, c, eng)
		return
	}

	canvas.clear(c, canvas.Color(0))

	pieces: [4]canvas.Rect
	piece_count := 3
	pieces[0] = p.rail_rect
	pieces[1] = p.search_rect
	pieces[2] = p.grid_panel_rect
	if p.pack_count > 0 && !ui.rect_empty(p.tray.bounds) {
		pieces[3] = p.tray.bounds
		piece_count = 4
	}

	for i in 0 ..< piece_count {
		pr := pieces[i]
		if ui.rect_empty(canvas.intersect(ui.piece_shadow_bounds(pr, th), c.clip)) {
			continue
		}
		ui.draw_piece_shadow(c, pr, rad, th.far_shadow, pieces[:piece_count])
		ui.draw_piece_shadow(c, pr, rad, th.near_shadow, pieces[:piece_count])
	}

	if !ui.rect_empty(canvas.intersect(p.rail_rect, c.clip)) {
		ui.draw_piece_surface(c, p.rail_rect, rad, grad_y0, grad_h, th)
		ui.rail_draw(&p.rail, c, th)
	}
	if !ui.rect_empty(canvas.intersect(p.search_rect, c.clip)) {
		ui.draw_piece_surface(c, p.search_rect, rad, grad_y0, grad_h, th)
		ui.draw_icon(c, .Search, p.search_icon_x, p.search_icon_y, p.search_icon_px, p.search_stroke_w, th.text_muted)
		ui.search_field_draw(&p.search, c, eng, th)
		if !p.tone_dots.open {
			ui.label_draw(&p.name_label, c, eng, th)
		}
		ui.tone_dots_draw(&p.tone_dots, c, th)
	}
	if !ui.rect_empty(canvas.intersect(p.grid_panel_rect, c.clip)) {
		ui.draw_piece_surface(c, p.grid_panel_rect, rad, grad_y0, grad_h, th)
		draw_grid_contents(p, c, eng)
	}
	if piece_count == 4 && !ui.rect_empty(canvas.intersect(p.tray.bounds, c.clip)) {
		ui.draw_piece_surface(c, p.tray.bounds, rad, grad_y0, grad_h, th)
		tray_ctx := Cell_Draw_Ctx{p = p, eng = eng}
		ui.tray_draw(&p.tray, c, eng, th, draw_tray_item, &tray_ctx)
	}
}

@(private)
rect_contains_rect :: proc(outer, inner: canvas.Rect) -> bool {
	if ui.rect_empty(outer) || ui.rect_empty(inner) {
		return false
	}
	return inner.x >= outer.x &&
	       inner.y >= outer.y &&
	       i64(inner.x) + i64(inner.w) <= i64(outer.x) + i64(outer.w) &&
	       i64(inner.y) + i64(inner.h) <= i64(outer.y) + i64(outer.h)
}

@(private)
draw_grid_contents :: proc(p: ^Picker, c: ^canvas.Canvas, eng: ^text.Engine) {
	if len(p.filtered) == 0 {
		draw_no_results(p, c, eng)
		return
	}
	grid_ctx := Cell_Draw_Ctx{p = p, eng = eng}
	ui.grid_draw(&p.grid, c, &p.theme, draw_emoji_cell, &grid_ctx)

	// Recent is capped to one screen and never shows a scroll thumb.
	if p.active_group == .Frequent && len(ui.search_field_text(&p.search)) == 0 {
		return
	}
	scroll_row, vis_rows, total_rows := ui.grid_scroll_metrics(&p.grid)
	min_h := ui.scale_dim(24, p.scale_permille)
	if thumb_r, ok := ui.scroll_thumb_rect(
		p.grid.bounds,
		p.grid_panel_rect,
		scroll_row,
		vis_rows,
		total_rows,
		p.theme.thumb_w,
		min_h,
	); ok && !ui.rect_empty(canvas.intersect(thumb_r, c.clip)) {
		ui.scroll_thumb_draw(c, thumb_r, &p.theme)
	}
}

@(private)
draw_no_results :: proc(p: ^Picker, c: ^canvas.Canvas, eng: ^text.Engine) {
	if eng == nil || !eng.loaded {
		return
	}
	query := ui.search_field_text(&p.search)
	sb: strings.Builder
	buf: [256]u8
	sb = strings.builder_from_bytes(buf[:])
	strings.write_string(&sb, "No emoji for \u201c")
	strings.write_string(&sb, query)
	strings.write_string(&sb, "\u201d")
	msg := strings.to_string(sb)

	_ = text.set_pixel_size(eng, p.theme.name_px)
	max_w := max(0, p.grid.bounds.w)
	tw: i32
	if w, err := text.measure(eng, msg); err == nil {
		tw = min(w, max_w)
	}
	tx := p.grid.bounds.x + max(0, (p.grid.bounds.w - tw) / 2)
	ty := p.grid.bounds.y + p.grid.bounds.h / 2
	_, _ = text.draw(eng, c, tx, ty, msg, p.theme.text_muted, max_w)
}

@(private)
draw_emoji_cell :: proc(
	c: ^canvas.Canvas,
	cell_r: canvas.Rect,
	index: int,
	selected, hovered: bool,
	user: rawptr,
) {
	ctx := (^Cell_Draw_Ctx)(user)
	p := ctx.p
	th := &p.theme
	inset := ui.scale_dim(1, p.scale_permille)
	inner := canvas.Rect{
		x = cell_r.x + inset,
		y = cell_r.y + inset,
		w = max(0, cell_r.w - inset * 2),
		h = max(0, cell_r.h - inset * 2),
	}
	if selected {
		switch th.sel_style {
		case .Tile:
			ui.fill_rounded_rect_vgrad(c, inner, th.cell_radius, inner.y, inner.h, th.sel_top, th.sel_bottom)
			ui.fill_top_highlight(c, inner, th.cell_radius, th.sel_highlight)
		case .Tint:
			ui.fill_rounded_rect(c, inner, th.cell_radius, th.sel_top)
		}
	} else if hovered {
		ui.fill_rounded_rect(c, inner, th.cell_radius, th.hover)
	}

	if index < 0 || index >= len(p.filtered) {
		return
	}
	emoji_idx := p.filtered[index]
	pixels, tw, th_px, ok := tiles_get_or_decode(
		&p.tiles,
		ctx.eng,
		int(emoji_idx),
		emoji.seq(emoji_idx),
		th.emoji_px,
		p.tiles.tile_px,
	)
	if !ok {
		return
	}
	tx := cell_r.x + (cell_r.w - tw) / 2
	ty := cell_r.y + (cell_r.h - th_px) / 2
	canvas.blend_bitmap(c, tx, ty, pixels, tw, th_px, tw)
}

@(private)
draw_tray_item :: proc(c: ^canvas.Canvas, slot: canvas.Rect, index: int, user: rawptr) {
	ctx := (^Cell_Draw_Ctx)(user)
	p := ctx.p
	if index < 0 || index >= p.pack_count {
		return
	}
	emoji_idx := p.pack[index]
	pixels, tw, th_px, ok := tiles_get_or_decode(
		&p.tiles,
		ctx.eng,
		int(emoji_idx),
		emoji.seq(emoji_idx),
		p.theme.emoji_px,
		p.tiles.tile_px,
	)
	if !ok || tw <= 0 || th_px <= 0 {
		return
	}
	dw := min(slot.w, i32(PACK_TILE_MAX))
	dh := min(slot.h, i32(PACK_TILE_MAX))
	if dw <= 0 || dh <= 0 {
		return
	}
	if tw <= dw && th_px <= dh {
		tx := slot.x + (slot.w - tw) / 2
		ty := slot.y + (slot.h - th_px) / 2
		canvas.blend_bitmap(c, tx, ty, pixels, tw, th_px, tw)
		return
	}
	// Downsample cached tile with integer area averaging (zero heap alloc, zero libm).
	scaled: [PACK_TILE_MAX * PACK_TILE_MAX]u32
	for y in 0 ..< dh {
		sy0 := (y * th_px) / dh
		sy1 := max(sy0 + 1, ((y + 1) * th_px) / dh)
		if sy1 > th_px {
			sy1 = th_px
		}
		for x in 0 ..< dw {
			sx0 := (x * tw) / dw
			sx1 := max(sx0 + 1, ((x + 1) * tw) / dw)
			if sx1 > tw {
				sx1 = tw
			}
			a_sum, r_sum, g_sum, b_sum, cnt: u32
			for sy in sy0 ..< sy1 {
				row := sy * tw
				for sx in sx0 ..< sx1 {
					px := pixels[row + sx]
					a_sum += (px >> 24) & 0xff
					r_sum += (px >> 16) & 0xff
					g_sum += (px >> 8) & 0xff
					b_sum += px & 0xff
					cnt += 1
				}
			}
			if cnt > 0 {
				a := a_sum / cnt
				r := r_sum / cnt
				g := g_sum / cnt
				b := b_sum / cnt
				scaled[y * dw + x] = (a << 24) | (r << 16) | (g << 8) | b
			}
		}
	}
	tx := slot.x + (slot.w - dw) / 2
	ty := slot.y + (slot.h - dh) / 2
	canvas.blend_bitmap(c, tx, ty, scaled[:dw * dh], dw, dh, dw)
}
