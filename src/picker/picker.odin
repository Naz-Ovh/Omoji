package picker

import "core:mem"
import "onaz:gfx/canvas"
import "onaz:platform/linux/xkb"

import "../emoji"
import "../gui"
import "../ui"
import "../usage"

@(private)
SEARCH_HEIGHT :: i32(38)
@(private)
TAB_BAR_HEIGHT :: i32(30)
@(private)
STATUS_BAR_HEIGHT :: i32(28)
// PACK_MAX caps the number of emojis staged in the bottom-bar pack.
PACK_MAX :: 16
// FAVORITES_MAX caps pinned favorite emojis loaded from config.
FAVORITES_MAX :: 16
@(private)
PACK_TILE_MAX :: 48

// Picker_Action_Kind reports the high-level outcome of handling one UI event.
Picker_Action_Kind :: enum u8 {
	None,
	Redraw,
	Copy,
	Close,
}

// Picker_Action describes the action and damage rectangles produced by one UI event.
Picker_Action :: struct {
	kind:         Picker_Action_Kind,
	copy_index:   u16,
	copy_indices: [PACK_MAX]u16,
	copy_count:   int,
	damage_count: int,
	damage:       [4]canvas.Rect,
	full_redraw:  bool,
}

// Picker owns UI components, filtered emoji state, usage data, and the tile cache.
Picker :: struct {
	search:            ui.Search_Field,
	tabs:              ui.Tab_Bar,
	grid:              ui.Grid,
	status:            ui.Status_Bar,
	tone_picker:       ui.Tone_Picker,
	theme:             ui.Theme,
	base_theme:        ui.Theme,
	cfg:               usage.Config,
	store:             usage.Store,
	tiles:             Tile_Cache,
	filtered:          [dynamic]u16,
	visible_mask:      []bool,
	usage_counts:      []u32,
	frequent_buf:      [64]u16,
	frequent_len:      int,
	favorites:         [FAVORITES_MAX]u16,
	favorites_len:     int,
	aliases:           []emoji.Alias,
	tab_labels:        [emoji.GROUP_COUNT]string,
	active_group:      emoji.Group,
	tone_indices:      [6]u16,
	tone_count:        int,
	pack:              [PACK_MAX]u16,
	pack_count:        int,
	pack_rev:          u32,
	width:             i32,
	height:            i32,
	scale_permille:    i32,
	cell_px:           i32,
	prev_damage:       [4]canvas.Rect,
	prev_damage_count: int,
	prev_full:         bool,
	allocator:         mem.Allocator,
}

// picker_logical_size computes the default logical window dimensions from cfg.
picker_logical_size :: proc(cfg: usage.Config) -> (w, h: i32) {
	base := ui.theme_light() if cfg.theme == "light" else ui.theme_dark()
	cols := clamp(cfg.columns, 4, 16)
	rows := clamp(cfg.rows, 3, 12)
	cell := clamp(cfg.cell_px, 28, 72)
	pad := base.padding
	gap := base.gap

	grid_w := cols * cell
	grid_h := rows * cell
	w = grid_w + pad * 2
	h = pad + SEARCH_HEIGHT + gap + TAB_BAR_HEIGHT + gap + grid_h + gap + STATUS_BAR_HEIGHT
	return w, h
}

// picker_init_state initializes picker data structures and populates the initial list.
picker_init_state :: proc(p: ^Picker, cfg: usage.Config, allocator: mem.Allocator) {
	p^ = {}
	p.cfg = cfg
	p.allocator = allocator
	p.base_theme = ui.theme_light() if cfg.theme == "light" else ui.theme_dark()
	p.theme = p.base_theme
	p.scale_permille = 1000
	p.cell_px = clamp(cfg.cell_px, 28, 72)
	p.theme.emoji_px = max(12, (p.cell_px * 3) / 4)

	total := emoji.count()
	p.filtered = make([dynamic]u16, 0, total, allocator)
	p.visible_mask = make([]bool, total, allocator)
	for &v in p.visible_mask {
		v = true
	}
	p.usage_counts = make([]u32, total, allocator)

	icons := emoji.GROUP_ICONS
	for i in 0 ..< emoji.GROUP_COUNT {
		p.tab_labels[i] = icons[emoji.Group(i)]
	}

	p.search.placeholder = "Search emoji…"
	p.favorites_len = 0
	for fav in cfg.favorites {
		if p.favorites_len >= FAVORITES_MAX {
			break
		}
		if idx, ok := emoji.find_by_seq(fav); ok {
			dup := false
			for j in 0 ..< p.favorites_len {
				if p.favorites[j] == idx {
					dup = true
					break
				}
			}
			if !dup {
				p.favorites[p.favorites_len] = idx
				p.favorites_len += 1
			}
		}
	}
	p.active_group = .Smileys
	p.tabs.active = int(p.active_group)
	picker_refilter(p)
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

// picker_refresh_usage updates usage_counts, frequent_buf (favorites first), and selects Frequent when populated.
picker_refresh_usage :: proc(p: ^Picker) {
	for &c in p.usage_counts {
		c = 0
	}
	usage.fill_counts(&p.store, p.usage_counts)
	out_len := 0
	for i in 0 ..< p.favorites_len {
		if out_len >= len(p.frequent_buf) {
			break
		}
		p.frequent_buf[out_len] = p.favorites[i]
		out_len += 1
	}
	top_buf: [64]u16
	top_n := usage.top_frequent(&p.store, top_buf[:])
	for i in 0 ..< top_n {
		if out_len >= len(p.frequent_buf) {
			break
		}
		idx := top_buf[i]
		dup := false
		for j in 0 ..< out_len {
			if p.frequent_buf[j] == idx {
				dup = true
				break
			}
		}
		if !dup {
			p.frequent_buf[out_len] = idx
			out_len += 1
		}
	}
	p.frequent_len = out_len
	if p.frequent_len > 0 {
		p.active_group = .Frequent
	} else {
		p.active_group = .Smileys
	}
	p.tabs.active = int(p.active_group)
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
		_ = update_status(p)
		return
	}
	_ = resize(&p.filtered, max_n)
	query := ui.search_field_text(&p.search)
	n: int
	if len(query) > 0 {
		n = emoji.search(query, p.usage_counts, p.visible_mask, p.cfg.skin_tone, p.filtered[:], p.aliases)
	} else {
		n = emoji.filter_group(
			p.active_group,
			p.frequent_buf[:p.frequent_len],
			p.visible_mask,
			p.cfg.skin_tone,
			p.filtered[:],
		)
	}
	_ = resize(&p.filtered, n)
	p.grid.selected = 0
	p.grid.scroll_row = 0
	p.grid.hovered_plus_one = 0
	ui.grid_layout(&p.grid, p.grid.bounds, {p.cell_px, p.cell_px}, len(p.filtered))
	_ = update_status(p)
}

// picker_layout scales theme metrics and positions all child UI components.
picker_layout :: proc(p: ^Picker, width, height, scale_permille: i32) {
	scale := scale_permille if scale_permille > 0 else 1000
	p.width = max(1, width)
	p.height = max(1, height)
	p.scale_permille = scale
	p.theme = ui.theme_scaled(p.base_theme, scale)
	p.cell_px = gui.scale_dim(clamp(p.cfg.cell_px, 28, 72), scale)
	p.theme.emoji_px = max(12, (p.cell_px * 5) / 8)

	pad := p.theme.padding
	gap := p.theme.gap
	search_h := gui.scale_dim(SEARCH_HEIGHT, scale)
	tabs_h := gui.scale_dim(TAB_BAR_HEIGHT, scale)
	status_h := gui.scale_dim(STATUS_BAR_HEIGHT, scale)
	inner_w := max(0, p.width - pad * 2)

	y := pad
	ui.search_field_layout(&p.search, {pad, y, inner_w, search_h})
	y += search_h + gap

	ui.tab_bar_layout(&p.tabs, {pad, y, inner_w, tabs_h}, p.tab_labels[:])
	p.tabs.active = int(p.active_group)
	y += tabs_h + gap

	status_y := max(y, p.height - status_h)
	grid_h := max(0, status_y - gap - y)
	ui.grid_layout(&p.grid, {pad, y, inner_w, grid_h}, {p.cell_px, p.cell_px}, len(p.filtered))
	ui.status_bar_layout(&p.status, {0, status_y, p.width, max(0, p.height - status_y)})
	_ = update_status(p)
}

// picker_handle_event routes one UI event and returns the resulting action and damage.
picker_handle_event :: proc(p: ^Picker, ev: ui.Event) -> Picker_Action {
	if p.tone_picker.open {
		t_act, t_dmg := ui.tone_picker_handle(&p.tone_picker, ev)
		switch t_act {
		case .Picked:
			sel := clamp(p.tone_picker.selected, 0, max(0, p.tone_count - 1))
			copy_idx := p.tone_indices[sel] if p.tone_count > 0 else u16(0)
			_ = ui.tone_picker_close(&p.tone_picker)
			if ke, is_key := ev.(ui.Key_Event); is_key && ke.ctrl {
				st_dmg := stage_emoji(p, copy_idx)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, t_dmg)
				add_damage(&act, st_dmg)
				return act
			}
			if p.pack_count > 0 {
				if p.pack_count < PACK_MAX {
					p.pack[p.pack_count] = copy_idx
					p.pack_count += 1
				}
				return make_copy_action(p, copy_idx)
			}
			return make_copy_action(p, copy_idx)
		case .Closed, .Moved:
			act := Picker_Action{kind = .Redraw}
			add_damage(&act, t_dmg)
			return act
		case .Ignored:
			return Picker_Action{kind = .None}
		}
	}

	switch e in ev {
	case ui.Key_Event:
		#partial switch e.key {
		case .Escape:
			if len(ui.search_field_text(&p.search)) > 0 {
				sd := ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, sd)
				add_damage(&act, p.grid.bounds)
				add_damage(&act, p.status.bounds)
				return act
			}
			if p.pack_count > 0 {
				p.pack_count = 0
				p.pack_rev += 1
				st_dmg := update_status(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, st_dmg)
				return act
			}
			return Picker_Action{kind = .Close}
		case .Tab, .Back_Tab:
			tb_act, tb_dmg := ui.tab_bar_handle(&p.tabs, ev)
			if tb_act == .Changed {
				p.active_group = emoji.Group(p.tabs.active)
				sd := ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, tb_dmg)
				add_damage(&act, sd)
				add_damage(&act, p.grid.bounds)
				add_damage(&act, p.status.bounds)
				return act
			}
			return Picker_Action{kind = .None}
		case .Backspace, .Delete:
			s_act, s_dmg := ui.search_field_handle(&p.search, ev)
			if s_act == .Changed || s_act == .Cleared {
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, s_dmg)
				add_damage(&act, p.grid.bounds)
				add_damage(&act, p.status.bounds)
				return act
			}
			if e.key == .Backspace && len(ui.search_field_text(&p.search)) == 0 && p.pack_count > 0 {
				p.pack_count -= 1
				p.pack_rev += 1
				st_dmg := update_status(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, st_dmg)
				return act
			}
			return Picker_Action{kind = .None}
		case .Quick_Pick:
			if e.digit < 1 || e.digit > 9 {
				return Picker_Action{kind = .None}
			}
			start, end := ui.grid_visible_range(&p.grid)
			vis_idx := start + int(e.digit) - 1
			if vis_idx < start || vis_idx >= end || vis_idx >= len(p.filtered) {
				return Picker_Action{kind = .None}
			}
			idx := p.filtered[vis_idx]
			if e.ctrl {
				st_dmg := stage_emoji(p, idx)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, st_dmg)
				return act
			}
			return make_copy_action(p, idx)
		case:
			return handle_grid_event(p, ev)
		}
	case ui.Text_Event:
		s_act, s_dmg := ui.search_field_handle(&p.search, ev)
		if s_act == .Changed || s_act == .Cleared {
			picker_refilter(p)
			act := Picker_Action{kind = .Redraw}
			add_damage(&act, s_dmg)
			add_damage(&act, p.grid.bounds)
			add_damage(&act, p.status.bounds)
			return act
		}
		return Picker_Action{kind = .None}
	case ui.Pointer_Move:
		_, tb_dmg := ui.tab_bar_handle(&p.tabs, ev)
		_, g_d1, g_d2 := ui.grid_handle(&p.grid, ev)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, tb_dmg)
		add_damage(&act, g_d1)
		add_damage(&act, g_d2)
		if act.damage_count == 0 && !act.full_redraw {
			return Picker_Action{kind = .None}
		}
		return act
	case ui.Pointer_Click:
		if ui.rect_contains(p.tabs.bounds, e.x, e.y) {
			tb_act, tb_dmg := ui.tab_bar_handle(&p.tabs, ev)
			if tb_act == .Changed {
				p.active_group = emoji.Group(p.tabs.active)
				sd := ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, tb_dmg)
				add_damage(&act, sd)
				add_damage(&act, p.grid.bounds)
				add_damage(&act, p.status.bounds)
				return act
			}
			return Picker_Action{kind = .None}
		}
		if ui.rect_contains(p.grid.bounds, e.x, e.y) {
			return handle_grid_event(p, ev)
		}
		return Picker_Action{kind = .None}
	case ui.Pointer_Scroll:
		return handle_grid_event(p, ev)
	}
	return Picker_Action{kind = .None}
}

// translate_gui_event maps backend input events into UI events using text_buf for UTF-8.
translate_gui_event :: proc(
	ev: gui.Gui_Event,
	text_buf: ^[16]u8,
) -> (
	ui_ev: ui.Event,
	is_close: bool,
	ok: bool,
) {
	switch e in ev {
	case gui.Close_Event, gui.Focus_Lost_Event:
		return {}, true, true
	case gui.Pointer_Move_Event:
		return ui.Pointer_Move{x = e.x, y = e.y}, false, true
	case gui.Pointer_Button_Event:
		if !e.pressed {
			return {}, false, false
		}
		return ui.Pointer_Click{x = e.x, y = e.y, button = e.button}, false, true
	case gui.Pointer_Scroll_Event:
		return ui.Pointer_Scroll{x = e.x, y = e.y, steps = e.steps}, false, true
	case gui.Configure_Event:
		return {}, false, false
	case gui.Key_Event:
		ctrl := .Ctrl in e.mods
		shift := .Shift in e.mods
		alt := .Alt in e.mods
		super := .Super in e.mods
		switch e.sym {
		case xkb.KEY_LEFT:
			return ui.Key_Event{key = .Left, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_RIGHT:
			return ui.Key_Event{key = .Right, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_UP:
			return ui.Key_Event{key = .Up, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_DOWN:
			return ui.Key_Event{key = .Down, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_PAGE_UP:
			return ui.Key_Event{key = .Page_Up, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_PAGE_DOWN:
			return ui.Key_Event{key = .Page_Down, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_HOME:
			return ui.Key_Event{key = .Home, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_END:
			return ui.Key_Event{key = .End, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_TAB:
			key: ui.Key = .Back_Tab if shift else .Tab
			return ui.Key_Event{key = key, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_ISO_LEFT_TAB:
			return ui.Key_Event{key = .Back_Tab, ctrl = ctrl, shift = true}, false, true
		case xkb.KEY_RETURN, xkb.KEY_KP_ENTER:
			key: ui.Key = .Shift_Enter if shift else .Enter
			return ui.Key_Event{key = key, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_ESCAPE:
			return ui.Key_Event{key = .Escape, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_BACKSPACE:
			return ui.Key_Event{key = .Backspace, ctrl = ctrl, shift = shift}, false, true
		case xkb.KEY_DELETE:
			return ui.Key_Event{key = .Delete, ctrl = ctrl, shift = shift}, false, true
		}
		if alt && !super && e.sym >= '1' && e.sym <= '9' {
			return ui.Key_Event{key = .Quick_Pick, ctrl = ctrl, shift = shift, digit = u8(e.sym - '0')}, false, true
		}
		if ctrl || alt || super || e.utf8_len == 0 || text_buf == nil {
			return {}, false, false
		}
		n := min(int(e.utf8_len), len(e.utf8_buf))
		out_len := 0
		for i in 0 ..< n {
			b := e.utf8_buf[i]
			if b < 0x20 || b == 0x7f {
				continue
			}
			text_buf[out_len] = b
			out_len += 1
		}
		if out_len == 0 {
			return {}, false, false
		}
		return ui.Text_Event{text = string(text_buf[:out_len])}, false, true
	}
	return {}, false, false
}

@(private)
handle_grid_event :: proc(p: ^Picker, ev: ui.Event) -> Picker_Action {
	g_act, g_d1, g_d2 := ui.grid_handle(&p.grid, ev)
	switch g_act {
	case .Moved:
		st_dmg := update_status(p)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, g_d1)
		add_damage(&act, g_d2)
		add_damage(&act, st_dmg)
		return act
	case .Scrolled:
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, g_d1)
		return act
	case .Activated:
		if len(p.filtered) == 0 {
			return Picker_Action{kind = .None}
		}
		idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
		return make_copy_action(p, idx)
	case .Secondary_Activated:
		if len(p.filtered) == 0 {
			return Picker_Action{kind = .None}
		}
		idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
		st_dmg := stage_emoji(p, idx)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, g_d1)
		add_damage(&act, g_d2)
		add_damage(&act, st_dmg)
		return act
	case .Variant_Requested:
		if len(p.filtered) == 0 {
			return Picker_Action{kind = .None}
		}
		sel_idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
		count := emoji.tone_variants(sel_idx, &p.tone_indices)
		if count <= 1 {
			return Picker_Action{kind = .None}
		}
		p.tone_count = count
		initial := 0
		if p.cfg.skin_tone > 0 && int(p.cfg.skin_tone) < count {
			initial = int(p.cfg.skin_tone)
		}
		for i in 0 ..< count {
			if p.tone_indices[i] == sel_idx {
				initial = i
				break
			}
		}
		anchor, ok := ui.grid_cell_rect(&p.grid, p.grid.selected)
		if !ok {
			anchor = p.grid.bounds
		}
		tp_bounds := ui.tone_picker_open(
			&p.tone_picker,
			anchor,
			{0, 0, p.width, p.height},
			{p.cell_px, p.cell_px},
			count,
			initial,
		)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, tp_bounds)
		return act
	case .Boundary_Next:
		return switch_group_on_boundary(p, ev, 1)
	case .Boundary_Prev:
		return switch_group_on_boundary(p, ev, -1)
	case .Ignored:
		return Picker_Action{kind = .None}
	}
	return Picker_Action{kind = .None}
}

@(private)
switch_group_on_boundary :: proc(p: ^Picker, ev: ui.Event, dir: int) -> Picker_Action {
	if len(ui.search_field_text(&p.search)) > 0 {
		return Picker_Action{kind = .None}
	}
	prev_col := 0
	if p.grid.cols > 0 {
		prev_col = p.grid.selected % p.grid.cols
	}
	if !step_group(p, dir) {
		return Picker_Action{kind = .None}
	}
	picker_refilter(p)
	if len(p.filtered) > 0 {
		target := 0
		ke, is_key := ev.(ui.Key_Event)
		if dir > 0 {
			if is_key && ke.key == .Down {
				target = min(prev_col, len(p.filtered) - 1)
			} else {
				target = 0
			}
		} else {
			if is_key && ke.key == .Up && p.grid.cols > 0 {
				last_row_start := ((len(p.filtered) - 1) / p.grid.cols) * p.grid.cols
				target = min(last_row_start + prev_col, len(p.filtered) - 1)
			} else {
				target = len(p.filtered) - 1
			}
		}
		ui.grid_select(&p.grid, target)
		_ = update_status(p)
	}
	act := Picker_Action{kind = .Redraw}
	add_damage(&act, p.tabs.bounds)
	add_damage(&act, p.grid.bounds)
	add_damage(&act, p.status.bounds)
	return act
}

@(private)
step_group :: proc(p: ^Picker, dir: int) -> bool {
	total := emoji.GROUP_COUNT
	if total <= 1 {
		return false
	}
	cur := int(p.active_group)
	for step in 1 ..< total {
		next := (cur + dir * step + total * 4) % total
		grp := emoji.Group(next)
		if grp == .Frequent && p.frequent_len == 0 {
			continue
		}
		p.active_group = grp
		p.tabs.active = next
		return true
	}
	return false
}

@(private)
make_copy_action :: proc(p: ^Picker, single_idx: u16) -> Picker_Action {
	act := Picker_Action{kind = .Copy}
	if p.pack_count > 0 {
		n := min(p.pack_count, PACK_MAX)
		for i in 0 ..< n {
			act.copy_indices[i] = p.pack[i]
		}
		act.copy_count = n
		act.copy_index = act.copy_indices[0]
		return act
	}
	act.copy_count = 1
	act.copy_indices[0] = single_idx
	act.copy_index = single_idx
	return act
}

@(private)
stage_emoji :: proc(p: ^Picker, idx: u16) -> canvas.Rect {
	if p.pack_count < PACK_MAX {
		p.pack[p.pack_count] = idx
		p.pack_count += 1
		p.pack_rev += 1
	}
	return update_status(p)
}

@(private)
update_status :: proc(p: ^Picker) -> canvas.Rect {
	if p.pack_count > 0 {
		slot_px := clamp(p.status.bounds.h - 6, i32(12), i32(PACK_TILE_MAX))
		return ui.status_bar_set_items(&p.status, p.pack_count, slot_px, "Enter insert · Bksp pop", p.pack_rev)
	}
	if len(p.filtered) == 0 {
		return ui.status_bar_set(&p.status, "No matching emoji", "Esc close")
	}
	idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
	title := emoji.name(idx)
	hint := "Enter insert · Shift+Enter tone" if emoji.has_skin_tones(idx) else "Enter insert · Ctrl+Enter pack"
	return ui.status_bar_set(&p.status, title, hint)
}

@(private)
add_damage :: proc(act: ^Picker_Action, r: canvas.Rect) {
	append_damage(&act.damage, &act.damage_count, &act.full_redraw, r)
}

@(private)
append_damage :: proc(dst: ^[4]canvas.Rect, count: ^int, full: ^bool, r: canvas.Rect) {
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
