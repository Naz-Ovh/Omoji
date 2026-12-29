package ui

import "onaz:gfx/canvas"

// Theme defines palette colors and integer layout metrics for all components.
Theme :: struct {
	bg:               canvas.Color,
	surface:          canvas.Color,
	surface_hover:    canvas.Color,
	surface_selected: canvas.Color,
	accent:           canvas.Color,
	text:             canvas.Color,
	text_muted:       canvas.Color,
	border:           canvas.Color,
	radius:           i32,
	padding:          i32,
	gap:              i32,
	font_px:          i32,
	small_px:         i32,
	emoji_px:         i32,
}

// theme_dark returns the default dark theme at 1x scale.
theme_dark :: proc() -> Theme {
	return Theme{
		bg               = canvas.rgba(24, 24, 27, 255),
		surface          = canvas.rgba(39, 39, 42, 255),
		surface_hover    = canvas.rgba(52, 52, 58, 255),
		surface_selected = canvas.rgba(63, 63, 72, 255),
		accent           = canvas.rgba(96, 165, 250, 255),
		text             = canvas.rgba(244, 244, 245, 255),
		text_muted       = canvas.rgba(161, 161, 170, 255),
		border           = canvas.rgba(63, 63, 70, 255),
		radius           = 8,
		padding          = 10,
		gap              = 8,
		font_px          = 15,
		small_px         = 12,
		emoji_px         = 26,
	}
}

// theme_light returns the default light theme at 1x scale.
theme_light :: proc() -> Theme {
	return Theme{
		bg               = canvas.rgba(250, 250, 250, 255),
		surface          = canvas.rgba(238, 238, 241, 255),
		surface_hover    = canvas.rgba(226, 226, 232, 255),
		surface_selected = canvas.rgba(212, 226, 248, 255),
		accent           = canvas.rgba(37, 99, 235, 255),
		text             = canvas.rgba(24, 24, 27, 255),
		text_muted       = canvas.rgba(113, 113, 122, 255),
		border           = canvas.rgba(212, 212, 216, 255),
		radius           = 8,
		padding          = 10,
		gap              = 8,
		font_px          = 15,
		small_px         = 12,
		emoji_px         = 26,
	}
}

// scale_dim multiplies a pixel metric by scale_permille using integer rounding.
@(private)
scale_dim :: proc(v, scale_permille: i32) -> i32 {
	if v <= 0 {
		return 0
	}
	return max(1, i32((i64(v) * i64(scale_permille) + 500) / 1000))
}

// theme_scaled returns a copy of t with pixel metrics scaled by scale_permille.
theme_scaled :: proc(t: Theme, scale_permille: i32) -> Theme {
	if scale_permille <= 0 || scale_permille == 1000 {
		return t
	}
	out := t
	out.radius   = scale_dim(t.radius, scale_permille)
	out.padding  = scale_dim(t.padding, scale_permille)
	out.gap      = scale_dim(t.gap, scale_permille)
	out.font_px  = scale_dim(t.font_px, scale_permille)
	out.small_px = scale_dim(t.small_px, scale_permille)
	out.emoji_px = scale_dim(t.emoji_px, scale_permille)
	return out
}
