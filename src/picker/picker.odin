package picker

import "core:mem"
import "onaz:gfx/canvas"
import "onaz:gfx/text"

import "../emoji"
import "../gui"
import "../ui"
import "../usage"

// PACK_MAX caps the number of emojis collected in the bottom tray.
PACK_MAX :: 16
// FAVORITES_MAX caps pinned favorite emojis loaded from config.
FAVORITES_MAX :: 16
// RECENT_BUF_MAX caps the in-memory Recent list buffer (max clamped grid: 16 * 12).
RECENT_BUF_MAX :: 192
@(private)
PACK_TILE_MAX :: 72
@(private)
MIN_GRID_PANEL_W :: i32(320)

// Picker_Action_Kind reports the high-level outcome of handling one UI event.
Picker_Action_Kind :: enum u8 {
	None,
	Redraw,
	Copy,
	Close,
}

// Picker_Action describes the action, tone persistence signal, and damage rectangles from one event.
Picker_Action :: struct {
	kind:         Picker_Action_Kind,
	copy_index:   u16,
	copy_indices: [PACK_MAX]u16,
	copy_count:   int,
	save_tone:    bool,
	damage_count: int,
	damage:       [8]canvas.Rect,
	full_redraw:  bool,
}

// Picker owns Islands UI components, filtered emoji state, usage data, and the tile cache.
Picker :: struct {
	rail:              ui.Rail,
	search:            ui.Search_Field,
	name_label:        ui.Label,
	tone_dots:         ui.Tone_Dots,
	grid:              ui.Grid,
	tray:              ui.Tray,
	theme:             ui.Theme,
	base_theme:        ui.Theme,
	cfg:               usage.Config,
	store:             usage.Store,
	tiles:             Tile_Cache,
	filtered:          [dynamic]u16,
	visible_mask:      []bool,
	usage_counts:      []u32,
	frequent_buf:      [RECENT_BUF_MAX]u16,
	frequent_explicit: [RECENT_BUF_MAX]bool,
	frequent_len:      int,
	favorites:         [FAVORITES_MAX]u16,
	fav_explicit:      [FAVORITES_MAX]bool,
	favorites_len:     int,
	aliases:           []emoji.Alias,
	rail_icons:        [emoji.GROUP_COUNT]ui.Icon_Kind,
	active_group:      emoji.Group,
	skin_tone:         u8,
	persisted_tone:    u8,
	pack:              [PACK_MAX]u16,
	pack_count:        int,
	content_rect:      canvas.Rect,
	rail_rect:         canvas.Rect,
	search_rect:       canvas.Rect,
	search_right_rect: canvas.Rect,
	search_icon_x:     f32,
	search_icon_y:     f32,
	search_icon_px:    f32,
	search_stroke_w:   f32,
	grid_panel_rect:   canvas.Rect,
	tray_area_rect:    canvas.Rect,
	insert_btn_w:      i32,
	width:             i32,
	height:            i32,
	scale_permille:    i32,
	cell_px:           i32,
	prev_damage:       [8]canvas.Rect,
	prev_damage_count: int,
	prev_full:         bool,
	allocator:         mem.Allocator,
}

// picker_margins returns the logical shadow margins from the theme.
picker_margins :: proc(cfg: usage.Config) -> gui.Window_Margins {
	th := ui.theme_by_name(cfg.theme)
	return gui.Window_Margins{
		left   = th.margin_left,
		right  = th.margin_right,
		top    = th.margin_top,
		bottom = th.margin_bottom,
	}
}

// picker_content_size computes the logical content size excluding shadow margins.
picker_content_size :: proc(cfg: usage.Config) -> (w, h: i32) {
	th := ui.theme_by_name(cfg.theme)
	cols := clamp(cfg.columns, 4, 16)
	rows := clamp(cfg.rows, 3, 12)
	cell := clamp(cfg.cell_px, 28, 72)

	grid_panel_w := max(MIN_GRID_PANEL_W, cols * cell + th.grid_pad * 2)
	grid_panel_h := rows * cell + th.grid_pad * 2
	w = th.rail_w + th.gap + grid_panel_w
	h = th.search_h + th.gap + grid_panel_h + th.gap + th.tray_h
	return w, h
}

// picker_surface_size computes the logical surface size including shadow margins.
picker_surface_size :: proc(cfg: usage.Config) -> (w, h: i32) {
	cw, ch := picker_content_size(cfg)
	m := picker_margins(cfg)
	return gui.surface_size_from_content(cw, ch, m)
}

// picker_init_state initializes picker state, config favorites, and initial emoji list.
picker_init_state :: proc(p: ^Picker, cfg: usage.Config, allocator: mem.Allocator) {
	p^ = {}
	p.cfg = cfg
	p.allocator = allocator
	p.base_theme = ui.theme_by_name(cfg.theme)
	p.theme = p.base_theme
	p.scale_permille = 1000
	p.cell_px = clamp(cfg.cell_px, 28, 72)
	p.theme.emoji_px = max(12, (p.cell_px * 5) / 8)
	p.skin_tone = min(cfg.skin_tone, 5)
	p.persisted_tone = p.skin_tone
	p.tone_dots.tone = p.skin_tone

	total := emoji.count()
	p.filtered = make([dynamic]u16, 0, total, allocator)
	p.visible_mask = make([]bool, total, allocator)
	for &v in p.visible_mask {
		v = true
	}
	p.usage_counts = make([]u32, total, allocator)

	p.rail_icons = [emoji.GROUP_COUNT]ui.Icon_Kind{
		.Frequent,
		.Smileys,
		.People,
		.Animals,
		.Food,
		.Travel,
		.Activities,
		.Objects,
		.Symbols,
		.Flags,
	}

	p.search.placeholder = "Search"
	p.favorites_len = 0
	for fav in cfg.favorites {
		if p.favorites_len >= FAVORITES_MAX {
			break
		}
		if idx, ok := emoji.find_by_seq(fav); ok {
			explicit := !emoji.is_base(idx)
			dup := false
			for j in 0 ..< p.favorites_len {
				if p.favorites[j] == idx {
					dup = true
					break
				}
			}
			if !dup {
				p.favorites[p.favorites_len] = idx
				p.fav_explicit[p.favorites_len] = explicit
				p.favorites_len += 1
			}
		}
	}
	p.active_group = .Smileys
	p.rail.active = int(p.active_group)
	picker_refilter(p)
}

// picker_set_initial_tone sets the remembered skin tone overriding config skin_tone.
picker_set_initial_tone :: proc(p: ^Picker, tone: u8) {
	t := min(tone, 5)
	p.skin_tone = t
	p.persisted_tone = t
	p.tone_dots.tone = t
	p.tone_dots.prev_tone = t
}

// picker_destroy_state releases heap storage owned by p (safe for arena allocators).
picker_destroy_state :: proc(p: ^Picker) {
	usage.destroy(&p.store)
	if p.filtered != nil {
		delete(p.filtered)
	}
	if p.visible_mask != nil && p.allocator.procedure != nil {
		delete(p.visible_mask, p.allocator)
	}
	if p.usage_counts != nil && p.allocator.procedure != nil {
		delete(p.usage_counts, p.allocator)
	}
	p^ = {}
}

// recent_limit returns the one-screen Recent cap (columns * rows, bounded by RECENT_BUF_MAX).
@(private)
recent_limit :: proc(p: ^Picker) -> int {
	cols := int(clamp(p.cfg.columns, 4, 16))
	rows := int(clamp(p.cfg.rows, 3, 12))
	return clamp(cols * rows, 1, RECENT_BUF_MAX)
}

// picker_refresh_usage updates full usage_counts for search and builds the one-screen Recent list.
picker_refresh_usage :: proc(p: ^Picker) {
	for &c in p.usage_counts {
		c = 0
	}
	usage.fill_counts(&p.store, p.usage_counts)

	limit := recent_limit(p)
	out_len := 0
	for i in 0 ..< p.favorites_len {
		if out_len >= limit {
			break
		}
		p.frequent_buf[out_len] = p.favorites[i]
		p.frequent_explicit[out_len] = p.fav_explicit[i]
		out_len += 1
	}

	top_buf: [RECENT_BUF_MAX]u16
	top_n := usage.top_frequent(&p.store, top_buf[:limit])
	for i in 0 ..< top_n {
		if out_len >= limit {
			break
		}
		base := emoji.base_index(top_buf[i])
		dup := false
		for j in 0 ..< out_len {
			if emoji.base_index(p.frequent_buf[j]) == base {
				dup = true
				break
			}
		}
		if !dup {
			p.frequent_buf[out_len] = base
			p.frequent_explicit[out_len] = false
			out_len += 1
		}
	}
	p.frequent_len = out_len
	if p.frequent_len > 0 {
		p.active_group = .Frequent
	} else {
		p.active_group = .Smileys
	}
	p.rail.active = int(p.active_group)
}

// picker_refilter rebuilds p.filtered from the active search query or category group.
picker_refilter :: proc(p: ^Picker) {
	max_n := emoji.count()
	if max_n <= 0 {
		clear(&p.filtered)
		p.grid.selected = 0
		p.grid.scroll_row = 0
		p.grid.hovered_plus_one = 0
		ui.grid_layout(&p.grid, p.grid.bounds, {p.cell_px, p.cell_px}, 0)
		update_name_label(p)
		return
	}
	_ = resize(&p.filtered, max_n)
	query := ui.search_field_text(&p.search)
	n: int
	if len(query) > 0 {
		p.rail.active = -1
		n = emoji.search(query, p.usage_counts, p.visible_mask, p.skin_tone, p.filtered[:], p.aliases)
	} else {
		p.rail.active = int(p.active_group)
		if p.active_group == .Frequent {
			n = fill_recent_filtered(p, p.filtered[:])
		} else {
			n = emoji.filter_group(
				p.active_group,
				nil,
				p.visible_mask,
				p.skin_tone,
				p.filtered[:],
			)
		}
	}
	_ = resize(&p.filtered, n)
	p.grid.selected = 0
	p.grid.scroll_row = 0
	p.grid.hovered_plus_one = 0
	ui.grid_layout(&p.grid, p.grid.bounds, {p.cell_px, p.cell_px}, len(p.filtered))
	update_name_label(p)
}

// picker_apply_skin_tone updates p.filtered for p.skin_tone without moving selection or scroll.
picker_apply_skin_tone :: proc(p: ^Picker) {
	if p.active_group == .Frequent && len(ui.search_field_text(&p.search)) == 0 {
		n := fill_recent_filtered(p, p.filtered[:])
		_ = resize(&p.filtered, n)
		p.grid.count = len(p.filtered)
		update_name_label(p)
		return
	}
	for &idx in p.filtered {
		base := emoji.base_index(idx)
		toned := emoji.apply_tone(base, p.skin_tone)
		if is_emoji_visible(p.visible_mask, toned) {
			idx = toned
		} else {
			idx = base
		}
	}
	update_name_label(p)
}

@(private)
fill_recent_filtered :: proc(p: ^Picker, out: []u16) -> int {
	limit := min(recent_limit(p), len(out))
	n := 0
	for i in 0 ..< p.frequent_len {
		if n >= limit {
			break
		}
		idx := p.frequent_buf[i]
		if int(idx) >= emoji.count() || !is_emoji_visible(p.visible_mask, idx) {
			continue
		}
		chosen := idx
		if !p.frequent_explicit[i] {
			base := emoji.base_index(idx)
			toned := emoji.apply_tone(base, p.skin_tone)
			chosen = toned if is_emoji_visible(p.visible_mask, toned) else base
		}
		out[n] = chosen
		n += 1
	}
	return n
}

@(private)
is_emoji_visible :: proc(mask: []bool, idx: u16) -> bool {
	if len(mask) == 0 {
		return true
	}
	return int(idx) < len(mask) && mask[idx]
}

// picker_layout scales theme metrics and positions every Islands piece inside the surface.
picker_layout :: proc(p: ^Picker, surf_w, surf_h, scale_permille: i32, eng: ^text.Engine = nil) {
	scale := scale_permille if scale_permille > 0 else 1000
	p.width = max(1, surf_w)
	p.height = max(1, surf_h)
	p.scale_permille = scale
	p.theme = ui.theme_scaled(p.base_theme, scale)
	th := &p.theme
	p.cell_px = ui.scale_dim(clamp(p.cfg.cell_px, 28, 72), scale)
	th.emoji_px = max(12, (p.cell_px * 5) / 8)

	content_x := th.margin_left
	content_y := th.margin_top
	content_w := max(1, p.width - th.margin_left - th.margin_right)
	content_h := max(1, p.height - th.margin_top - th.margin_bottom)
	p.content_rect = canvas.Rect{content_x, content_y, content_w, content_h}

	gap := th.gap
	rail_w := min(th.rail_w, content_w)
	search_h := min(th.search_h, content_h)
	tray_h := min(th.tray_h, max(i32(0), content_h - search_h - gap * 2))
	right_x := content_x + rail_w + gap
	right_w := max(0, content_w - rail_w - gap)
	grid_panel_y := content_y + search_h + gap
	grid_panel_h := max(0, content_h - search_h - tray_h - gap * 2)

	p.rail_rect = canvas.Rect{content_x, content_y, rail_w, search_h + gap + grid_panel_h}
	p.search_rect = canvas.Rect{right_x, content_y, right_w, search_h}
	p.grid_panel_rect = canvas.Rect{right_x, grid_panel_y, right_w, grid_panel_h}
	p.tray_area_rect = canvas.Rect{right_x, grid_panel_y + grid_panel_h + gap, right_w, tray_h}

	stroke_scale := f32(scale) / 1000.0
	ui.rail_layout(&p.rail, p.rail_rect, p.rail_icons[:], th.rail_btn_px, 1.5 * stroke_scale)
	p.rail.active = -1 if len(ui.search_field_text(&p.search)) > 0 else int(p.active_group)

	// Center grid inside grid_panel_rect so configured cols x rows fit cleanly at fractional scales.
	cols := int(clamp(p.cfg.columns, 4, 16))
	rows := int(clamp(p.cfg.rows, 3, 12))
	want_w := i32(cols) * p.cell_px
	want_h := i32(rows) * p.cell_px
	grid_w := want_w if want_w <= p.grid_panel_rect.w else max(0, p.grid_panel_rect.w - th.grid_pad * 2)
	grid_h := want_h if want_h <= p.grid_panel_rect.h else max(0, p.grid_panel_rect.h - th.grid_pad * 2)
	grid_x := p.grid_panel_rect.x + max(0, (p.grid_panel_rect.w - grid_w) / 2)
	grid_y := p.grid_panel_rect.y + max(0, (p.grid_panel_rect.h - grid_h) / 2)
	ui.grid_layout(&p.grid, {grid_x, grid_y, grid_w, grid_h}, {p.cell_px, p.cell_px}, len(p.filtered))

	layout_search_bar(p)
	p.insert_btn_w = measure_insert_btn_width(p, eng)
	layout_tray(p)
	update_name_label(p)
}

@(private)
layout_search_bar :: proc(p: ^Picker) {
	th := &p.theme
	sc := p.scale_permille
	pad_l := ui.scale_dim(20, sc)
	pad_r := ui.scale_dim(22, sc)
	inner_gap := ui.scale_dim(12, sc)
	icon_px := min(th.icon_px, max(i32(8), p.search_rect.h - 12))

	p.search_icon_px = f32(icon_px)
	p.search_icon_x = f32(p.search_rect.x + pad_l)
	p.search_icon_y = f32(p.search_rect.y) + f32(p.search_rect.h - icon_px) * 0.5
	p.search_stroke_w = 1.5 * f32(sc) / 1000.0

	right_edge := p.search_rect.x + p.search_rect.w - pad_r
	center_y := p.search_rect.y + p.search_rect.h / 2
	ui.tone_dots_layout(&p.tone_dots, right_edge, center_y, th.dot_px, th.dot_gap, sc)

	sf_x := p.search_rect.x + pad_l + icon_px + inner_gap
	single_left := p.tone_dots.single_rect.x - inner_gap
	avail := max(i32(0), single_left - sf_x)
	name_w := min(th.name_max_w, avail / 2)
	if avail > th.name_max_w + ui.scale_dim(90, sc) {
		name_w = th.name_max_w
	}
	name_x := single_left - name_w
	sf_w := max(i32(0), name_x - inner_gap - sf_x)

	ui.search_field_layout(&p.search, {sf_x, p.search_rect.y, sf_w, p.search_rect.h})
	ui.label_layout(
		&p.name_label,
		{name_x, p.search_rect.y, name_w, p.search_rect.h},
		p.name_label.text,
		muted            = true,
		align_right      = true,
		capitalize_first = true,
		font_px          = th.name_px,
	)

	right_x := min(name_x, p.tone_dots.row_rect.x - ui.scale_dim(6, sc))
	right_x = max(p.search_rect.x, right_x)
	p.search_right_rect = canvas.Rect{
		x = right_x,
		y = p.search_rect.y,
		w = max(0, p.search_rect.x + p.search_rect.w - right_x),
		h = p.search_rect.h,
	}
}

@(private)
measure_insert_btn_width :: proc(p: ^Picker, eng: ^text.Engine) -> i32 {
	sc := p.scale_permille
	btn_pad_x := ui.scale_dim(13, sc)
	icon_px := ui.scale_dim(16, sc)
	icon_gap := ui.scale_dim(7, sc)
	text_w := ui.scale_dim(42, sc)
	if eng != nil && eng.loaded {
		_ = text.set_pixel_size(eng, p.theme.btn_px)
		if w, err := text.measure(eng, "Insert"); err == nil && w > 0 {
			text_w = w
		}
	}
	return btn_pad_x * 2 + text_w + icon_gap + icon_px
}

@(private)
layout_tray :: proc(p: ^Picker) {
	sc := p.scale_permille
	btn_h := ui.scale_dim(34, sc)
	slot_px := ui.scale_dim(34, sc)
	pad_x := ui.scale_dim(10, sc)
	item_gap := ui.scale_dim(0, sc)
	btn_gap := ui.scale_dim(8, sc)
	btn_pad_x := ui.scale_dim(13, sc)
	icon_px := ui.scale_dim(16, sc)
	icon_gap := ui.scale_dim(7, sc)
	btn_w := p.insert_btn_w if p.insert_btn_w > 0 else measure_insert_btn_width(p, nil)
	ui.tray_layout(
		&p.tray,
		p.tray_area_rect,
		p.pack_count,
		btn_w,
		btn_h,
		slot_px,
		pad_x,
		item_gap,
		btn_gap,
		btn_pad_x,
		icon_px,
		icon_gap,
		1.8 * f32(sc) / 1000.0,
	)
}

@(private)
update_name_label :: proc(p: ^Picker) -> canvas.Rect {
	new_text := ""
	if len(p.filtered) > 0 {
		idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
		new_text = emoji.name(idx)
	}
	if p.name_label.text == new_text {
		return {}
	}
	p.name_label.text = new_text
	return p.search_right_rect
}

@(private)
current_tray_damage :: proc(p: ^Picker) -> canvas.Rect {
	if p.pack_count == 0 || ui.rect_empty(p.tray.bounds) {
		return {}
	}
	return ui.piece_shadow_bounds(p.tray.bounds, &p.theme)
}

@(private)
add_damage :: proc(act: ^Picker_Action, r: canvas.Rect) {
	append_damage(&act.damage, &act.damage_count, &act.full_redraw, r)
}

@(private)
append_damage :: proc(dst: ^[8]canvas.Rect, count: ^int, full: ^bool, r: canvas.Rect) {
	if ui.rect_empty(r) || full^ {
		return
	}
	if count^ >= len(dst^) {
		full^ = true
		count^ = 0
		return
	}
	dst[count^] = r
	count^ += 1
}
