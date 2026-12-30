package picker

import "core:mem"
import "core:mem/virtual"
import "core:os"
import "core:time"
import "onaz:gfx/canvas"
import "onaz:gfx/text"

import "../emoji"
import "../gui"
import "../trace"
import "../usage"

@(private)
MAX_EVENT_BATCH :: 32

// run executes the full Wayland picker lifecycle and returns a process exit code.
run :: proc() -> int {
	defer free_all(context.temp_allocator)
	tr: trace.Tracer
	trace.init(&tr)

	win: gui.Window
	defer gui.destroy(&win)

	toggled, lock_err := gui.instance_acquire_or_toggle(&win.instance)
	if lock_err != nil {
		_, _ = os.write_string(os.stderr, "omoji: single-instance lock failed\n")
		return 1
	}
	if toggled {
		return 0
	}
	if err := gui.connect(&win); err != nil {
		_, _ = os.write_string(os.stderr, "omoji: wayland connect failed\n")
		return 1
	}
	trace.mark(&tr, "connect")

	arena: virtual.Arena
	if err := virtual.arena_init_growing(&arena, 64 * mem.Kilobyte); err != nil {
		_, _ = os.write_string(os.stderr, "omoji: arena init failed\n")
		return 1
	}
	arena_alive := true
	defer if arena_alive {
		virtual.arena_destroy(&arena)
	}
	arena_alloc := virtual.arena_allocator(&arena)

	eng: text.Engine
	eng_loaded := false
	defer if eng_loaded {
		text.unload(&eng)
	}

	cfg := usage.default_config()
	if cfg_path, ok := usage.default_config_path(context.temp_allocator); ok {
		cfg = usage.load_config(cfg_path, arena_alloc)
	}

	p: Picker
	picker_init_state(&p, cfg, arena_alloc)

	tone_path, has_tone_path := usage.default_tone_path(arena_alloc)
	if has_tone_path {
		if saved_tone, ok := usage.load_tone(tone_path); ok {
			picker_set_initial_tone(&p, saved_tone)
		}
	}

	if alias_path, ok := usage.default_aliases_path(context.temp_allocator); ok {
		raw_aliases := usage.load_aliases(alias_path, arena_alloc)
		if len(raw_aliases) > 0 {
			resolved := make([dynamic]emoji.Alias, 0, len(raw_aliases), arena_alloc)
			for ra in raw_aliases {
				if idx, found := emoji.find_by_seq(ra.value); found {
					append(&resolved, emoji.Alias{tag = ra.tag, emoji_idx = idx})
				}
			}
			if len(resolved) > 0 {
				p.aliases = resolved[:]
			}
		}
	}
	defer tiles_destroy(&p.tiles)
	tile_cache_path := ""
	defer if len(tile_cache_path) > 0 {
		tiles_save_atomic(&p.tiles, tile_cache_path)
	}
	if tcp, ok := default_tile_cache_path(arena_alloc); ok {
		tile_cache_path = tcp
	}

	usage_path, has_usage_path := usage.default_usage_path(arena_alloc)
	if has_usage_path {
		if err := usage.load(&p.store, usage_path, arena_alloc); err != nil {
			_, _ = os.write_string(os.stderr, "omoji: usage load failed\n")
		} else {
			usage.merge_with_mapper(&p.store, emoji.base_index)
		}
	}
	picker_refresh_usage(&p)

	content_w, content_h := picker_content_size(cfg)
	win_cfg := gui.Window_Config{
		logical_w = content_w,
		logical_h = content_h,
		title     = "omoji",
		app_id    = "omoji",
		margins   = picker_margins(cfg),
	}
	if err := gui.open(&win, win_cfg); err != nil {
		_, _ = os.write_string(os.stderr, "omoji: window open failed\n")
		return 1
	}
	trace.mark(&tr, "open")

	font_fp, terr := load_text_engine(&eng, context.allocator)
	if terr == nil {
		eng_loaded = true
	} else {
		_, _ = os.write_string(os.stderr, "omoji: text load failed\n")
	}
	trace.mark(&tr, "text_load")

	emoji.build_coverage_mask(&eng, p.visible_mask)
	picker_refilter(&p)
	trace.mark(&tr, "filter")

	ev_buf: [MAX_EVENT_BATCH]gui.Gui_Event
	first_cfg, cfg_ok := wait_initial_configure(&win, ev_buf[:])
	if !cfg_ok {
		return 0
	}
	trace.mark(&tr, "configure")

	picker_layout(&p, first_cfg.width, first_cfg.height, first_cfg.scale_permille, &eng)
	tiles_init(
		&p.tiles,
		emoji.count(),
		p.cell_px,
		p.theme.emoji_px,
		font_fp,
		tile_cache_path,
		arena_alloc,
		context.allocator,
	)

	if c, slot, ok := gui.begin_frame(&win); ok {
		picker_draw(&p, &c, &eng, nil, true)
		if err := gui.commit_frame(&win, slot, nil); err != nil {
			_, _ = os.write_string(os.stderr, "omoji: commit failed\n")
			return 1
		}
		p.prev_full = true
	}
	trace.mark(&tr, "first_frame")
	trace.dump(&tr)

	for {
		free_all(context.temp_allocator)
		count, wait_err := gui.wait_events(&win, ev_buf[:])
		if wait_err != nil {
			save_pending_tone(&p, tone_path, has_tone_path)
			return 0
		}

		pending_full := false
		pending_count := 0
		pending_damage: [8]canvas.Rect
		text_buf: [16]u8

		for i in 0 ..< count {
			ev := ev_buf[i]
			if ce, is_cfg := ev.(gui.Configure_Event); is_cfg {
				prev_scale := p.scale_permille
				picker_layout(&p, ce.width, ce.height, ce.scale_permille, &eng)
				if ce.scale_permille != prev_scale {
					tiles_reset_size(
						&p.tiles,
						emoji.count(),
						p.cell_px,
						p.theme.emoji_px,
						font_fp,
						tile_cache_path,
						arena_alloc,
						context.allocator,
					)
				}
				pending_full = true
				continue
			}

			ui_ev, is_close, ok := translate_gui_event(ev, &text_buf)
			if is_close {
				save_pending_tone(&p, tone_path, has_tone_path)
				return 0
			}
			if !ok {
				continue
			}

			act := picker_handle_event(&p, ui_ev)
			if act.save_tone && has_tone_path {
				_ = usage.save_tone_atomic(tone_path, p.skin_tone)
				p.persisted_tone = p.skin_tone
			}
			switch act.kind {
			case .None:
			case .Close:
				save_pending_tone(&p, tone_path, has_tone_path)
				return 0
			case .Copy:
				save_pending_tone(&p, tone_path, has_tone_path)
				pack_buf: [PACK_MAX * 64]u8
				pack_len := 0
				now_unix := time.to_unix_seconds(time.now())
				for k in 0 ..< act.copy_count {
					idx := act.copy_indices[k]
					s := emoji.seq(idx)
					if pack_len + len(s) <= len(pack_buf) {
						copy(pack_buf[pack_len:], s)
						pack_len += len(s)
					}
					usage.record(&p.store, emoji.base_index(idx), now_unix, arena_alloc)
				}
				copy_text := string(pack_buf[:pack_len])
				if err := gui.copy_to_clipboard(&win, copy_text); err != nil {
					_, _ = os.write_string(os.stderr, "omoji: clipboard copy failed\n")
					return 1
				}
				if has_usage_path {
					_ = usage.save_atomic(&p.store, usage_path)
				}
				if eng_loaded {
					text.unload(&eng)
					eng_loaded = false
				}
				gui.close_window_keep_clipboard(&win)
				_ = bridge_insert(copy_text)
				if len(tile_cache_path) > 0 {
					tiles_save_atomic(&p.tiles, tile_cache_path)
					tile_cache_path = ""
				}
				tiles_destroy(&p.tiles)
				virtual.arena_destroy(&arena)
				arena_alive = false
				gui.serve_clipboard(&win)
				return 0
			case .Redraw:
				if act.full_redraw {
					pending_full = true
				} else {
					for d in 0 ..< act.damage_count {
						append_damage(&pending_damage, &pending_count, &pending_full, act.damage[d])
					}
				}
			}
		}

		if pending_full || pending_count > 0 {
			c, slot, ok := gui.begin_frame(&win)
			if !ok {
				continue
			}
			dmg := pending_damage[:pending_count]
			picker_draw(&p, &c, &eng, dmg, pending_full)
			commit_dmg := dmg if !pending_full else nil
			if err := gui.commit_frame(&win, slot, commit_dmg); err != nil {
				return 1
			}
			p.prev_full = pending_full
			p.prev_damage_count = 0 if pending_full else pending_count
			if !pending_full {
				p.prev_damage = pending_damage
			}
		}
	}
}

// save_pending_tone persists skin_tone if the popup closes with an unsaved change.
@(private)
save_pending_tone :: proc(p: ^Picker, tone_path: string, has_tone_path: bool) {
	if !has_tone_path || p.skin_tone == p.persisted_tone {
		return
	}
	_ = usage.save_tone_atomic(tone_path, p.skin_tone)
	p.persisted_tone = p.skin_tone
}

@(private)
wait_initial_configure :: proc(
	win: ^gui.Window,
	ev_buf: []gui.Gui_Event,
) -> (
	cfg: gui.Configure_Event,
	ok: bool,
) {
	for {
		count, err := gui.wait_events(win, ev_buf)
		if err != nil {
			return {}, false
		}
		for i in 0 ..< count {
			switch e in ev_buf[i] {
			case gui.Configure_Event:
				return e, true
			case gui.Close_Event, gui.Focus_Lost_Event:
				return {}, false
			case gui.Key_Event,
			     gui.Pointer_Move_Event,
			     gui.Pointer_Button_Event,
			     gui.Pointer_Scroll_Event:
			}
		}
	}
}
