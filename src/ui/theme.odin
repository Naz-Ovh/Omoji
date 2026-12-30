package ui

import "onaz:gfx/canvas"

// Selection_Style chooses how the active grid cell is highlighted.
Selection_Style :: enum u8 {
	Tile,
	Tint,
}

// Shadow_Spec describes a single rounded-box drop shadow layer.
Shadow_Spec :: struct {
	offset_y: i32,
	blur:     i32,
	spread:   i32,
	color:    canvas.Color,
}

// Theme defines palette colors, shadow specs, and logical layout metrics.
Theme :: struct {
	surface_top:    canvas.Color,
	surface_bottom: canvas.Color,
	text:           canvas.Color,
	text_muted:     canvas.Color,
	accent:         canvas.Color,
	accent_text:    canvas.Color,
	hover:          canvas.Color,
	sel_style:      Selection_Style,
	sel_top:        canvas.Color,
	sel_bottom:     canvas.Color,
	sel_highlight:  canvas.Color,
	inner_edge:     canvas.Color,
	near_shadow:    Shadow_Spec,
	far_shadow:     Shadow_Spec,
	thumb:          canvas.Color,
	dot_ring:       canvas.Color,
	dot_inset:      canvas.Color,

	radius:          i32,
	rail_btn_radius: i32,
	cell_radius:     i32,
	btn_radius:      i32,
	gap:             i32,
	grid_pad:        i32,
	rail_w:          i32,
	rail_btn_px:     i32,
	search_h:        i32,
	tray_h:          i32,
	margin_left:     i32,
	margin_right:    i32,
	margin_top:      i32,
	margin_bottom:   i32,
	query_px:        i32,
	name_px:         i32,
	btn_px:          i32,
	emoji_px:        i32,
	icon_px:         i32,
	dot_px:          i32,
	dot_gap:         i32,
	thumb_w:         i32,
	name_max_w:      i32,
}

// theme_graphite returns the default dark Islands theme at 1x scale.
theme_graphite :: proc() -> Theme {
	return Theme{
		surface_top    = canvas.rgba(0x2a, 0x2a, 0x2e, 255),
		surface_bottom = canvas.rgba(0x19, 0x19, 0x1c, 255),
		text           = canvas.rgba(0xf5, 0xf4, 0xf1, 255),
		text_muted     = canvas.rgba(0xaa, 0xa9, 0xa9, 255),
		accent         = canvas.rgba(0xff, 0xc8, 0x3d, 255),
		accent_text    = canvas.rgba(0x1a, 0x17, 0x14, 255),
		hover          = canvas.rgba(0xf5, 0xf4, 0xf1, 23),
		sel_style      = .Tile,
		sel_top        = canvas.rgba(0x55, 0x55, 0x58, 255),
		sel_bottom     = canvas.rgba(0x42, 0x42, 0x46, 255),
		sel_highlight  = canvas.rgba(255, 255, 255, 48),
		inner_edge     = canvas.rgba(255, 255, 255, 18),
		near_shadow    = Shadow_Spec{offset_y = 2, blur = 4, spread = 0, color = canvas.rgba(0, 0, 0, 51)},
		far_shadow     = Shadow_Spec{offset_y = 12, blur = 28, spread = -4, color = canvas.rgba(0, 0, 0, 102)},
		thumb          = canvas.rgba(0xf5, 0xf4, 0xf1, 77),
		dot_ring       = canvas.rgba(0xf5, 0xf4, 0xf1, 82),
		dot_inset      = canvas.rgba(0, 0, 0, 43),

		radius          = 8,
		rail_btn_radius = 4,
		cell_radius     = 3,
		btn_radius      = 4,
		gap             = 10,
		grid_pad        = 16,
		rail_w          = 56,
		rail_btn_px     = 36,
		search_h        = 56,
		tray_h          = 52,
		margin_left     = 24,
		margin_right    = 24,
		margin_top      = 16,
		margin_bottom   = 40,
		query_px        = 17,
		name_px         = 14,
		btn_px          = 14,
		emoji_px        = 30,
		icon_px         = 20,
		dot_px          = 22,
		dot_gap         = 9,
		thumb_w         = 3,
		name_max_w      = 220,
	}
}

// theme_porcelain returns the default light Islands theme at 1x scale.
theme_porcelain :: proc() -> Theme {
	out := theme_graphite()
	out.surface_top    = canvas.rgba(0xff, 0xff, 0xff, 255)
	out.surface_bottom = canvas.rgba(0xf8, 0xf7, 0xf9, 255)
	out.text           = canvas.rgba(0x1c, 0x1b, 0x20, 255)
	out.text_muted     = canvas.rgba(0x60, 0x5f, 0x63, 255)
	out.accent         = canvas.rgba(0xf0, 0x4a, 0x2a, 255)
	out.accent_text    = canvas.rgba(0xff, 0xff, 0xff, 255)
	out.hover          = canvas.rgba(0x1c, 0x1b, 0x20, 23)
	out.sel_style      = .Tint
	out.sel_top        = canvas.rgba(0xff, 0xe3, 0xdc, 255)
	out.sel_bottom     = canvas.rgba(0xff, 0xe3, 0xdc, 255)
	out.sel_highlight  = 0
	out.inner_edge     = canvas.rgba(0x1c, 0x1b, 0x20, 20)
	out.near_shadow    = Shadow_Spec{offset_y = 2, blur = 5, spread = 0, color = canvas.rgba(0x1c, 0x1b, 0x20, 20)}
	out.far_shadow     = Shadow_Spec{offset_y = 12, blur = 28, spread = -4, color = canvas.rgba(0x1c, 0x1b, 0x20, 56)}
	out.thumb          = canvas.rgba(0x1c, 0x1b, 0x20, 77)
	out.dot_ring       = canvas.rgba(0x1c, 0x1b, 0x20, 82)
	out.dot_inset      = canvas.rgba(0, 0, 0, 43)
	return out
}

// theme_by_name resolves a theme name to porcelain or graphite (default).
theme_by_name :: proc(name: string) -> Theme {
	if name == "porcelain" || name == "light" {
		return theme_porcelain()
	}
	return theme_graphite()
}

// scale_dim multiplies a non-negative pixel metric by scale_permille with rounding.
scale_dim :: proc(v, scale_permille: i32) -> i32 {
	if v <= 0 {
		return 0
	}
	return max(1, i32((i64(v) * i64(scale_permille) + 500) / 1000))
}

// scale_signed_dim multiplies a signed pixel metric by scale_permille with symmetric rounding.
scale_signed_dim :: proc(v, scale_permille: i32) -> i32 {
	if v == 0 {
		return 0
	}
	if v > 0 {
		return i32((i64(v) * i64(scale_permille) + 500) / 1000)
	}
	return -i32((i64(-v) * i64(scale_permille) + 500) / 1000)
}

// theme_scaled returns a copy of t with all pixel metrics and shadow specs scaled.
theme_scaled :: proc(t: Theme, scale_permille: i32) -> Theme {
	if scale_permille <= 0 || scale_permille == 1000 {
		return t
	}
	out := t
	out.near_shadow = Shadow_Spec{
		offset_y = scale_signed_dim(t.near_shadow.offset_y, scale_permille),
		blur     = scale_dim(t.near_shadow.blur, scale_permille),
		spread   = scale_signed_dim(t.near_shadow.spread, scale_permille),
		color    = t.near_shadow.color,
	}
	out.far_shadow = Shadow_Spec{
		offset_y = scale_signed_dim(t.far_shadow.offset_y, scale_permille),
		blur     = scale_dim(t.far_shadow.blur, scale_permille),
		spread   = scale_signed_dim(t.far_shadow.spread, scale_permille),
		color    = t.far_shadow.color,
	}
	out.radius          = scale_dim(t.radius, scale_permille)
	out.rail_btn_radius = scale_dim(t.rail_btn_radius, scale_permille)
	out.cell_radius     = scale_dim(t.cell_radius, scale_permille)
	out.btn_radius      = scale_dim(t.btn_radius, scale_permille)
	out.gap             = scale_dim(t.gap, scale_permille)
	out.grid_pad        = scale_dim(t.grid_pad, scale_permille)
	out.rail_w          = scale_dim(t.rail_w, scale_permille)
	out.rail_btn_px     = scale_dim(t.rail_btn_px, scale_permille)
	out.search_h        = scale_dim(t.search_h, scale_permille)
	out.tray_h          = scale_dim(t.tray_h, scale_permille)
	out.margin_left     = scale_dim(t.margin_left, scale_permille)
	out.margin_right    = scale_dim(t.margin_right, scale_permille)
	out.margin_top      = scale_dim(t.margin_top, scale_permille)
	out.margin_bottom   = scale_dim(t.margin_bottom, scale_permille)
	out.query_px        = scale_dim(t.query_px, scale_permille)
	out.name_px         = scale_dim(t.name_px, scale_permille)
	out.btn_px          = scale_dim(t.btn_px, scale_permille)
	out.emoji_px        = scale_dim(t.emoji_px, scale_permille)
	out.icon_px         = scale_dim(t.icon_px, scale_permille)
	out.dot_px          = scale_dim(t.dot_px, scale_permille)
	out.dot_gap         = scale_dim(t.dot_gap, scale_permille)
	out.thumb_w         = scale_dim(t.thumb_w, scale_permille)
	out.name_max_w      = scale_dim(t.name_max_w, scale_permille)
	return out
}
