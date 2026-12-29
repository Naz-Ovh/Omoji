package picker

import "onaz:gfx/canvas"
import "onaz:gfx/text"

import "../emoji"
import "../ui"

@(private)
Cell_Draw_Ctx :: struct {
	p:    ^Picker,
	eng:  ^text.Engine,
	tone: bool,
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
			paint_region(p, c, eng, p.prev_damage[i])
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
	canvas.fill_rect(c, c.clip, p.theme.bg)
	ui.search_field_draw(&p.search, c, eng, &p.theme)
	tab_ctx := Cell_Draw_Ctx{p = p, eng = eng, tone = false}
	ui.tab_bar_draw(&p.tabs, c, eng, &p.theme, draw_tab_icon, &tab_ctx)
	grid_ctx := Cell_Draw_Ctx{p = p, eng = eng, tone = false}
	ui.grid_draw(&p.grid, c, &p.theme, draw_emoji_cell, &grid_ctx)
	ui.status_bar_draw(&p.status, c, eng, &p.theme, draw_pack_item, &tab_ctx)
	if p.tone_picker.open {
		tone_ctx := Cell_Draw_Ctx{p = p, eng = eng, tone = true}
		ui.tone_picker_draw(&p.tone_picker, c, &p.theme, draw_emoji_cell, &tone_ctx)
	}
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
	radius := min(p.theme.radius, max(i32(0), cell_r.h / 4))
	if selected {
		ui.fill_rounded_rect(c, cell_r, radius, p.theme.accent)
		if cell_r.w > 2 && cell_r.h > 2 {
			inner := canvas.Rect{cell_r.x + 1, cell_r.y + 1, cell_r.w - 2, cell_r.h - 2}
			ui.fill_rounded_rect(c, inner, max(i32(0), radius - 1), p.theme.surface_selected)
		}
	} else if hovered {
		ui.fill_rounded_rect(c, cell_r, radius, p.theme.surface_hover)
	}

	emoji_idx: u16
	if ctx.tone {
		if index < 0 || index >= p.tone_count {
			return
		}
		emoji_idx = p.tone_indices[index]
	} else {
		if index < 0 || index >= len(p.filtered) {
			return
		}
		emoji_idx = p.filtered[index]
	}

	pixels, tw, th, ok := tiles_get_or_decode(
		&p.tiles,
		ctx.eng,
		int(emoji_idx),
		emoji.seq(emoji_idx),
		p.theme.emoji_px,
		p.tiles.tile_px,
	)
	if !ok {
		return
	}
	tx := cell_r.x + (cell_r.w - tw) / 2
	ty := cell_r.y + (cell_r.h - th) / 2
	canvas.blend_bitmap(c, tx, ty, pixels, tw, th, tw)
}

@(private)
draw_tab_icon :: proc(
	c: ^canvas.Canvas,
	tab_r: canvas.Rect,
	index: int,
	active, hovered: bool,
	user: rawptr,
) {
	_ = active
	_ = hovered
	ctx := (^Cell_Draw_Ctx)(user)
	p := ctx.p
	if index < 0 || index >= len(p.tab_labels) {
		return
	}
	pixels, tw, th, ok := tiles_get_or_decode(
		&p.tiles,
		ctx.eng,
		p.tiles.emoji_count + index,
		p.tab_labels[index],
		p.theme.small_px,
		p.tiles.tab_tile_px,
	)
	if !ok {
		return
	}
	tx := tab_r.x + (tab_r.w - tw) / 2
	ty := tab_r.y + (tab_r.h - th) / 2
	canvas.blend_bitmap(c, tx, ty, pixels, tw, th, tw)
}

@(private)
draw_pack_item :: proc(c: ^canvas.Canvas, slot: canvas.Rect, index: int, user: rawptr) {
	ctx := (^Cell_Draw_Ctx)(user)
	p := ctx.p
	if index < 0 || index >= p.pack_count {
		return
	}
	emoji_idx := p.pack[index]
	pixels, tw, th, ok := tiles_get_or_decode(
		&p.tiles,
		ctx.eng,
		int(emoji_idx),
		emoji.seq(emoji_idx),
		p.theme.emoji_px,
		p.tiles.tile_px,
	)
	if !ok || tw <= 0 || th <= 0 {
		return
	}
	dw := min(slot.w, i32(PACK_TILE_MAX))
	dh := min(slot.h, i32(PACK_TILE_MAX))
	if dw <= 0 || dh <= 0 {
		return
	}
	if tw <= dw && th <= dh {
		tx := slot.x + (slot.w - tw) / 2
		ty := slot.y + (slot.h - th) / 2
		canvas.blend_bitmap(c, tx, ty, pixels, tw, th, tw)
		return
	}
	// Downsample cached tile with integer area averaging (zero heap alloc, zero libm).
	scaled: [PACK_TILE_MAX * PACK_TILE_MAX]u32
	for y in 0 ..< dh {
		sy0 := (y * th) / dh
		sy1 := max(sy0 + 1, ((y + 1) * th) / dh)
		if sy1 > th {
			sy1 = th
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
