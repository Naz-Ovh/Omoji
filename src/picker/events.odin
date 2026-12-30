package picker

import "onaz:gfx/canvas"
import "onaz:platform/linux/xkb"

import "../emoji"
import "../gui"
import "../ui"

// picker_handle_event routes one UI event and returns the resulting action and damage.
picker_handle_event :: proc(p: ^Picker, ev: ui.Event) -> Picker_Action {
	if p.tone_dots.open {
		if act, handled := handle_open_tone_row(p, ev); handled {
			return act
		}
		// Any other key or outside click keeps the tone, closes the row, and runs normally.
		saved := close_tone_row_keep(p)
		act := dispatch_normal_event(p, ev)
		if saved {
			act.save_tone = true
		}
		if act.kind == .None {
			act.kind = .Redraw
		}
		if act.kind == .Redraw {
			add_damage(&act, p.search_rect)
		}
		return act
	}
	return dispatch_normal_event(p, ev)
}

@(private)
close_tone_row_keep :: proc(p: ^Picker) -> bool {
	ui.tone_dots_close(&p.tone_dots, keep = true)
	p.skin_tone = p.tone_dots.tone
	if p.skin_tone != p.persisted_tone {
		p.persisted_tone = p.skin_tone
		return true
	}
	return false
}

@(private)
handle_open_tone_row :: proc(p: ^Picker, ev: ui.Event) -> (act: Picker_Action, handled: bool) {
	switch e in ev {
	case ui.Key_Event:
		#partial switch e.key {
		case .Shift_Enter:
			saved := close_tone_row_keep(p)
			out := Picker_Action{kind = .Redraw, save_tone = saved}
			add_damage(&out, p.search_rect)
			return out, true
		case .Left:
			ui.tone_dots_step(&p.tone_dots, -1)
			p.skin_tone = p.tone_dots.tone
			picker_apply_skin_tone(p)
			out := Picker_Action{kind = .Redraw}
			add_damage(&out, p.search_rect)
			add_damage(&out, p.grid_panel_rect)
			return out, true
		case .Right:
			ui.tone_dots_step(&p.tone_dots, 1)
			p.skin_tone = p.tone_dots.tone
			picker_apply_skin_tone(p)
			out := Picker_Action{kind = .Redraw}
			add_damage(&out, p.search_rect)
			add_damage(&out, p.grid_panel_rect)
			return out, true
		case .Escape:
			ui.tone_dots_close(&p.tone_dots, keep = false)
			p.skin_tone = p.tone_dots.tone
			picker_apply_skin_tone(p)
			out := Picker_Action{kind = .Redraw, save_tone = false}
			add_damage(&out, p.search_rect)
			add_damage(&out, p.grid_panel_rect)
			return out, true
		case .Enter:
			if e.shift {
				saved := close_tone_row_keep(p)
				out := Picker_Action{kind = .Redraw, save_tone = saved}
				add_damage(&out, p.search_rect)
				return out, true
			}
			saved := close_tone_row_keep(p)
			if e.ctrl {
				out := Picker_Action{kind = .Redraw, save_tone = saved}
				add_damage(&out, p.search_rect)
				if len(p.filtered) > 0 {
					idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
					add_damage(&out, stage_emoji(p, idx))
				}
				return out, true
			}
			if len(p.filtered) == 0 {
				if p.pack_count > 0 {
					out := make_copy_action(p, 0)
					out.save_tone = saved
					return out, true
				}
				out := Picker_Action{kind = .Redraw, save_tone = saved}
				add_damage(&out, p.search_rect)
				return out, true
			}
			sel_idx := p.filtered[clamp(p.grid.selected, 0, len(p.filtered) - 1)]
			if p.pack_count > 0 && p.pack_count < PACK_MAX {
				p.pack[p.pack_count] = sel_idx
				p.pack_count += 1
				layout_tray(p)
			}
			out := make_copy_action(p, sel_idx)
			out.save_tone = saved
			return out, true
		}
		return {}, false
	case ui.Pointer_Click:
		if tone_idx, hit := ui.tone_dots_hit_row(&p.tone_dots, e.x, e.y); hit {
			p.tone_dots.tone = tone_idx
			saved := close_tone_row_keep(p)
			picker_apply_skin_tone(p)
			out := Picker_Action{kind = .Redraw, save_tone = saved}
			add_damage(&out, p.search_rect)
			add_damage(&out, p.grid_panel_rect)
			return out, true
		}
		return {}, false
	case ui.Text_Event:
		return {}, false
	case ui.Pointer_Move, ui.Pointer_Scroll:
		return {}, true
	}
	return {}, false
}

@(private)
dispatch_normal_event :: proc(p: ^Picker, ev: ui.Event) -> Picker_Action {
	switch e in ev {
	case ui.Key_Event:
		#partial switch e.key {
		case .Shift_Enter:
			ui.tone_dots_open(&p.tone_dots)
			act := Picker_Action{kind = .Redraw}
			add_damage(&act, p.search_rect)
			return act
		case .Escape:
			if len(ui.search_field_text(&p.search)) > 0 {
				prev_rail := p.rail.active
				_ = ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, p.search_rect)
				add_damage(&act, p.grid_panel_rect)
				if p.rail.active != prev_rail {
					add_damage(&act, p.rail_rect)
				}
				return act
			}
			if p.pack_count > 0 {
				old_tray := current_tray_damage(p)
				p.pack_count = 0
				layout_tray(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, old_tray)
				return act
			}
			return Picker_Action{kind = .Close}
		case .Tab, .Back_Tab:
			p.rail.active = int(p.active_group)
			r_act, _ := ui.rail_handle(&p.rail, ev)
			if r_act == .Changed {
				p.active_group = emoji.Group(p.rail.active)
				_ = ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, p.rail_rect)
				add_damage(&act, p.search_rect)
				add_damage(&act, p.grid_panel_rect)
				return act
			}
			return Picker_Action{kind = .None}
		case .Backspace, .Delete:
			prev_rail := p.rail.active
			s_act, _ := ui.search_field_handle(&p.search, ev)
			if s_act == .Changed || s_act == .Cleared {
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, p.search_rect)
				add_damage(&act, p.grid_panel_rect)
				if p.rail.active != prev_rail {
					add_damage(&act, p.rail_rect)
				}
				return act
			}
			if e.key == .Backspace && len(ui.search_field_text(&p.search)) == 0 && p.pack_count > 0 {
				old_tray := current_tray_damage(p)
				p.pack_count -= 1
				layout_tray(p)
				new_tray := current_tray_damage(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, ui.rect_union(old_tray, new_tray))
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
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, stage_emoji(p, idx))
				return act
			}
			return make_copy_action(p, idx)
		case .Enter:
			if e.shift {
				ui.tone_dots_open(&p.tone_dots)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, p.search_rect)
				return act
			}
			return handle_grid_event(p, ev)
		case:
			return handle_grid_event(p, ev)
		}
	case ui.Text_Event:
		prev_rail := p.rail.active
		s_act, _ := ui.search_field_handle(&p.search, ev)
		if s_act == .Changed || s_act == .Cleared {
			picker_refilter(p)
			act := Picker_Action{kind = .Redraw}
			add_damage(&act, p.search_rect)
			add_damage(&act, p.grid_panel_rect)
			if p.rail.active != prev_rail {
				add_damage(&act, p.rail_rect)
			}
			return act
		}
		return Picker_Action{kind = .None}
	case ui.Pointer_Move:
		_, r_dmg := ui.rail_handle(&p.rail, ev)
		_, g_d1, g_d2 := ui.grid_handle(&p.grid, ev)
		_, t_dmg := ui.tray_handle(&p.tray, ev)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, r_dmg)
		add_damage(&act, g_d1)
		add_damage(&act, g_d2)
		add_damage(&act, t_dmg)
		if act.damage_count == 0 && !act.full_redraw {
			return Picker_Action{kind = .None}
		}
		return act
	case ui.Pointer_Click:
		if ui.tone_dots_hit_single(&p.tone_dots, e.x, e.y) {
			ui.tone_dots_open(&p.tone_dots)
			act := Picker_Action{kind = .Redraw}
			add_damage(&act, p.search_rect)
			return act
		}
		if ui.rect_contains(p.rail_rect, e.x, e.y) {
			r_act, _ := ui.rail_handle(&p.rail, ev)
			if r_act == .Changed {
				p.active_group = emoji.Group(p.rail.active)
				_ = ui.search_field_clear(&p.search)
				picker_refilter(p)
				act := Picker_Action{kind = .Redraw}
				add_damage(&act, p.rail_rect)
				add_damage(&act, p.search_rect)
				add_damage(&act, p.grid_panel_rect)
				return act
			}
			return Picker_Action{kind = .None}
		}
		if ui.rect_contains(p.grid_panel_rect, e.x, e.y) {
			if ui.rect_contains(p.grid.bounds, e.x, e.y) {
				return handle_grid_event(p, ev)
			}
			return Picker_Action{kind = .None}
		}
		if p.pack_count > 0 && ui.rect_contains(p.tray.bounds, e.x, e.y) {
			t_act, _ := ui.tray_handle(&p.tray, ev)
			if t_act == .Activate {
				return make_copy_action(p, 0)
			}
			return Picker_Action{kind = .None}
		}
		if p.pack_count == 0 && ui.rect_contains(p.tray_area_rect, e.x, e.y) {
			return Picker_Action{kind = .Close}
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
		n_dmg := update_name_label(p)
		act := Picker_Action{kind = .Redraw}
		if g_d1 == p.grid.bounds {
			add_damage(&act, p.grid_panel_rect)
		} else {
			add_damage(&act, g_d1)
			add_damage(&act, g_d2)
		}
		add_damage(&act, n_dmg)
		return act
	case .Scrolled:
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, p.grid_panel_rect)
		add_damage(&act, p.search_right_rect)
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
		n_dmg := update_name_label(p)
		st_dmg := stage_emoji(p, idx)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, g_d1)
		add_damage(&act, g_d2)
		add_damage(&act, n_dmg)
		add_damage(&act, st_dmg)
		return act
	case .Variant_Requested:
		ui.tone_dots_open(&p.tone_dots)
		act := Picker_Action{kind = .Redraw}
		add_damage(&act, p.search_rect)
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
		_ = update_name_label(p)
	}
	act := Picker_Action{kind = .Redraw}
	add_damage(&act, p.rail_rect)
	add_damage(&act, p.search_right_rect)
	add_damage(&act, p.grid_panel_rect)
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
		p.rail.active = next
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
	old_tray := current_tray_damage(p)
	if p.pack_count < PACK_MAX {
		p.pack[p.pack_count] = idx
		p.pack_count += 1
		layout_tray(p)
	}
	new_tray := current_tray_damage(p)
	return ui.rect_union(old_tray, new_tray)
}
