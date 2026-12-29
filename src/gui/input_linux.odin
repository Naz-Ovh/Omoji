#+build linux
package gui

import "core:sys/linux"
import "onaz:platform/linux/wayland"
import "onaz:platform/linux/xkb"

@(private)
SCROLL_UNIT_FIXED :: i32(15 * 256)

// Disarms the key-repeat timerfd so an idle window wakes zero times.
@(private)
disarm_repeat :: proc(w: ^Window) {
	w.has_held_key = false
	if !w.repeat_open {
		return
	}
	spec: linux.ITimer_Spec
	_ = linux.timerfd_settime(w.repeat_fd, {}, &spec, nil)
}

// Arms the key-repeat timerfd with the compositor's delay and rate.
@(private)
arm_repeat :: proc(w: ^Window, keycode: u32) {
	if !w.repeat_open || w.repeat_rate <= 0 {
		return
	}
	delay_ms := max(w.repeat_delay, 0)
	interval_ns := u64(1_000_000_000) / u64(w.repeat_rate)
	spec := linux.ITimer_Spec {
		value = {
			time_sec  = uint(delay_ms / 1000),
			time_nsec = uint((delay_ms % 1000) * 1_000_000),
		},
		interval = {
			time_sec  = uint(interval_ns / 1_000_000_000),
			time_nsec = uint(interval_ns % 1_000_000_000),
		},
	}
	if spec.value.time_sec == 0 && spec.value.time_nsec == 0 {
		spec.value = spec.interval
	}
	if linux.timerfd_settime(w.repeat_fd, {}, &spec, nil) == .NONE {
		w.held_keycode = keycode
		w.has_held_key = true
	}
}

// Consumes a timerfd expiration and queues one repeated Key_Event.
@(private)
handle_repeat_tick :: proc(w: ^Window) {
	if !w.repeat_open {
		return
	}
	buf: [8]u8
	_, _ = linux.read(w.repeat_fd, buf[:])
	if !w.has_held_key {
		return
	}
	push_key_event(w, w.held_keycode, true)
}

// Converts a 24.8 Wayland fixed value to physical pixels without libm.
@(private)
fixed_to_phys :: proc "contextless" (fixed_val: i32, scale_permille: i32) -> i32 {
	num := i64(fixed_val) * i64(scale_permille)
	if num >= 0 {
		return i32((num + 128_000) / 256_000)
	}
	return i32((num - 128_000) / 256_000)
}

// Decodes a Wayland keycode via xkb and enqueues a Key_Event.
@(private)
push_key_event :: proc(w: ^Window, keycode: u32, is_repeat: bool) {
	ev: Key_Event
	ev.repeat = is_repeat
	utf8_tmp: [16]u8
	sym, text := xkb.key(&w.kbd, keycode, utf8_tmp[:])
	ev.sym = sym
	ev.mods = xkb.modifiers(&w.kbd)
	n := min(len(text), len(ev.utf8_buf))
	if n > 0 {
		copy(ev.utf8_buf[:n], transmute([]u8)text[:n])
		ev.utf8_len = u8(n)
	}
	push_event(w, ev)
}

// Handles all wl_keyboard events.
@(private)
handle_keyboard_event :: proc(w: ^Window, ev: ^wayland.Event) {
	switch ev.opcode {
	case WL_KEYBOARD_EVENT_KEYMAP:
		format, e1 := wayland.read_uint(&ev.args)
		size, e2 := wayland.read_uint(&ev.args)
		fd, fd_err := wayland.take_fd(&w.conn)
		if fd_err != nil {
			return
		}
		if e1 != .None || e2 != .None || format != WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1 {
			_ = linux.close(fd)
			return
		}
		_ = xkb.set_keymap_fd(&w.kbd, fd, size)
	case WL_KEYBOARD_EVENT_ENTER:
		serial, err := wayland.read_uint(&ev.args)
		if err == .None {
			w.last_input_serial = serial
		}
	case WL_KEYBOARD_EVENT_LEAVE:
		disarm_repeat(w)
		push_event(w, Focus_Lost_Event{})
	case WL_KEYBOARD_EVENT_KEY:
		serial, e1 := wayland.read_uint(&ev.args)
		_, e2 := wayland.read_uint(&ev.args)
		keycode, e3 := wayland.read_uint(&ev.args)
		state, e4 := wayland.read_uint(&ev.args)
		if e1 != .None || e2 != .None || e3 != .None || e4 != .None {
			return
		}
		w.last_input_serial = serial
		if state == WL_KEYBOARD_KEY_STATE_PRESSED {
			push_key_event(w, keycode, false)
			if xkb.key_repeats(&w.kbd, keycode) && w.repeat_rate > 0 {
				arm_repeat(w, keycode)
			}
		} else if w.has_held_key && keycode == w.held_keycode {
			disarm_repeat(w)
		}
	case WL_KEYBOARD_EVENT_MODIFIERS:
		_, e1 := wayland.read_uint(&ev.args)
		dep, e2 := wayland.read_uint(&ev.args)
		lat, e3 := wayland.read_uint(&ev.args)
		lock, e4 := wayland.read_uint(&ev.args)
		group, e5 := wayland.read_uint(&ev.args)
		if e1 == .None && e2 == .None && e3 == .None && e4 == .None && e5 == .None {
			xkb.update_mods(&w.kbd, dep, lat, lock, group)
		}
	case WL_KEYBOARD_EVENT_REPEAT_INFO:
		rate, e1 := wayland.read_int(&ev.args)
		delay, e2 := wayland.read_int(&ev.args)
		if e1 == .None && e2 == .None {
			w.repeat_rate = rate
			w.repeat_delay = delay
			if rate <= 0 {
				disarm_repeat(w)
			}
		}
	}
}

// Handles all wl_pointer events, scaling coordinates to physical pixels.
@(private)
handle_pointer_event :: proc(w: ^Window, ev: ^wayland.Event) {
	switch ev.opcode {
	case WL_POINTER_EVENT_ENTER:
		serial, e1 := wayland.read_uint(&ev.args)
		_, e2 := wayland.read_object(&ev.args)
		sx, e3 := wayland.read_int(&ev.args)
		sy, e4 := wayland.read_int(&ev.args)
		if e1 != .None || e2 != .None || e3 != .None || e4 != .None {
			return
		}
		w.last_input_serial = serial
		w.pointer_x = fixed_to_phys(sx, w.scale_permille)
		w.pointer_y = fixed_to_phys(sy, w.scale_permille)
		push_event(w, Pointer_Move_Event{x = w.pointer_x, y = w.pointer_y})
	case WL_POINTER_EVENT_LEAVE:
		w.scroll_discrete = 0
		w.scroll_accum = 0
		w.scroll_has_discrete = false
	case WL_POINTER_EVENT_MOTION:
		_, e1 := wayland.read_uint(&ev.args)
		sx, e2 := wayland.read_int(&ev.args)
		sy, e3 := wayland.read_int(&ev.args)
		if e1 != .None || e2 != .None || e3 != .None {
			return
		}
		w.pointer_x = fixed_to_phys(sx, w.scale_permille)
		w.pointer_y = fixed_to_phys(sy, w.scale_permille)
		push_event(w, Pointer_Move_Event{x = w.pointer_x, y = w.pointer_y})
	case WL_POINTER_EVENT_BUTTON:
		serial, e1 := wayland.read_uint(&ev.args)
		_, e2 := wayland.read_uint(&ev.args)
		button, e3 := wayland.read_uint(&ev.args)
		state, e4 := wayland.read_uint(&ev.args)
		if e1 != .None || e2 != .None || e3 != .None || e4 != .None {
			return
		}
		w.last_input_serial = serial
		push_event(
			w,
			Pointer_Button_Event {
				x       = w.pointer_x,
				y       = w.pointer_y,
				button  = button,
				pressed = state == WL_POINTER_BUTTON_STATE_PRESSED,
			},
		)
	case WL_POINTER_EVENT_AXIS:
		_, e1 := wayland.read_uint(&ev.args)
		axis, e2 := wayland.read_uint(&ev.args)
		value, e3 := wayland.read_int(&ev.args)
		if e1 != .None || e2 != .None || e3 != .None {
			return
		}
		if axis == WL_POINTER_AXIS_VERTICAL_SCROLL {
			w.scroll_accum += value
		}
	case WL_POINTER_EVENT_AXIS_DISCRETE:
		axis, e1 := wayland.read_uint(&ev.args)
		discrete, e2 := wayland.read_int(&ev.args)
		if e1 != .None || e2 != .None {
			return
		}
		if axis == WL_POINTER_AXIS_VERTICAL_SCROLL {
			w.scroll_discrete += discrete
			w.scroll_has_discrete = true
		}
	case WL_POINTER_EVENT_FRAME:
		flush_pointer_scroll(w)
	}
}

// Emits accumulated scroll steps once per wl_pointer.frame.
@(private)
flush_pointer_scroll :: proc(w: ^Window) {
	steps: i32
	if w.scroll_has_discrete {
		steps = w.scroll_discrete
		w.scroll_discrete = 0
		w.scroll_accum = 0
		w.scroll_has_discrete = false
	} else {
		steps = w.scroll_accum / SCROLL_UNIT_FIXED
		w.scroll_accum -= steps * SCROLL_UNIT_FIXED
	}
	if steps != 0 {
		push_event(w, Pointer_Scroll_Event{x = w.pointer_x, y = w.pointer_y, steps = steps})
	}
}
