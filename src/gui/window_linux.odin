#+build linux
package gui

import "core:mem"
import "core:sys/linux"
import "onaz:platform/linux/wayland"
import "onaz:platform/linux/xkb"

@(private)
EVENT_QUEUE_CAP :: 64
@(private)
CLIPBOARD_WRITE_TIMEOUT_MS :: 1000
@(private)
DEFAULT_REPEAT_RATE :: 25
@(private)
DEFAULT_REPEAT_DELAY :: 400

// Wayland window, input state, double-buffered SHM surfaces, and clipboard owner.
Window :: struct {
	conn:                wayland.Connection,
	kbd:                 xkb.Keyboard,
	instance:            Instance_Lock,
	buffers:             [BUFFER_SLOTS]Shm_Buffer,
	allocator:           mem.Allocator,
	registry:            u32,
	compositor:          u32,
	compositor_version:  u32,
	shm:                 u32,
	seat:                u32,
	seat_version:        u32,
	data_device_mgr:     u32,
	data_device_mgr_ver: u32,
	data_device:         u32,
	xdg_wm_base:         u32,
	layer_shell:         u32,
	layer_shell_ver:     u32,
	viewporter:          u32,
	frac_scale_mgr:      u32,
	surface:             u32,
	viewport:            u32,
	frac_scale:          u32,
	xdg_surface:         u32,
	xdg_toplevel:        u32,
	layer_surface:       u32,
	keyboard:            u32,
	pointer:             u32,
	width:               i32,
	height:              i32,
	logical_w:           i32,
	logical_h:           i32,
	content_w:           i32,
	content_h:           i32,
	margins:             Window_Margins,
	pending_logical_w:   i32,
	pending_logical_h:   i32,
	scale_permille:      i32,
	configured:          bool,
	using_layer_shell:   bool,
	repeat_fd:           linux.Fd,
	repeat_open:         bool,
	repeat_rate:         i32,
	repeat_delay:        i32,
	held_keycode:        u32,
	has_held_key:        bool,
	last_input_serial:   u32,
	pointer_x:           i32,
	pointer_y:           i32,
	scroll_accum:        i32,
	scroll_discrete:     i32,
	scroll_has_discrete: bool,
	clip_source:         u32,
	clip_bytes:          [dynamic]u8,
	clip_cancelled:      bool,
	events:              [EVENT_QUEUE_CAP]Gui_Event,
	ev_head:             int,
	ev_count:            int,
}

// Connects to Wayland, binds globals, sets up seat devices, and loads xkb.
@(require_results)
connect :: proc(w: ^Window, allocator := context.allocator) -> (err: Error) {
	w.allocator = allocator
	w.scale_permille = 1000
	w.repeat_fd = linux.Fd(-1)
	w.repeat_rate = DEFAULT_REPEAT_RATE
	w.repeat_delay = DEFAULT_REPEAT_DELAY
	w.clip_bytes = make([dynamic]u8, allocator)
	for &b in w.buffers {
		b.fd = linux.Fd(-1)
	}
	wayland.connect(&w.conn, allocator) or_return
	defer if err != nil {
		destroy(w)
	}
	w.registry = wayland.get_registry(&w.conn) or_return
	roundtrip_registry(w) or_return
	if w.compositor == 0 || w.shm == 0 || w.seat == 0 || w.data_device_mgr == 0 || w.xdg_wm_base == 0 {
		return Gui_Error.Missing_Globals
	}
	w.data_device = wayland.new_id(&w.conn) or_return
	msg: wayland.Message
	wayland.message_begin(&msg, w.data_device_mgr, wayland.WL_DATA_DEVICE_MANAGER_REQUEST_GET_DATA_DEVICE)
	wayland.put_new_id(&msg, w.data_device)
	wayland.put_object(&msg, w.seat)
	wayland.send(&w.conn, &msg) or_return

	caps := wait_seat_capabilities(w) or_return
	if caps & WL_SEAT_CAPABILITY_KEYBOARD != 0 {
		w.keyboard = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.seat, WL_SEAT_REQUEST_GET_KEYBOARD)
		wayland.put_new_id(&msg, w.keyboard)
		wayland.send(&w.conn, &msg) or_return
	}
	if caps & WL_SEAT_CAPABILITY_POINTER != 0 {
		w.pointer = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.seat, WL_SEAT_REQUEST_GET_POINTER)
		wayland.put_new_id(&msg, w.pointer)
		wayland.send(&w.conn, &msg) or_return
	}
	xkb.load(&w.kbd) or_return
	wayland.flush(&w.conn) or_return
	return nil
}

// Creates the surface, role object, optional viewporter/scale, and repeat timerfd.
@(require_results)
open :: proc(w: ^Window, cfg: Window_Config) -> Error {
	if w.compositor == 0 || cfg.logical_w <= 0 || cfg.logical_h <= 0 {
		return Gui_Error.Missing_Globals
	}
	if w.scale_permille <= 0 {
		w.scale_permille = 1000
	}
	w.margins = cfg.margins
	w.content_w = cfg.logical_w
	w.content_h = cfg.logical_h
	w.logical_w, w.logical_h = surface_size_from_content(w.content_w, w.content_h, w.margins)
	w.width = scale_dim(w.logical_w, w.scale_permille)
	w.height = scale_dim(w.logical_h, w.scale_permille)

	w.surface = wayland.new_id(&w.conn) or_return
	msg: wayland.Message
	wayland.message_begin(&msg, w.compositor, WL_COMPOSITOR_REQUEST_CREATE_SURFACE)
	wayland.put_new_id(&msg, w.surface)
	wayland.send(&w.conn, &msg) or_return

	if w.viewporter != 0 {
		w.viewport = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.viewporter, WP_VIEWPORTER_REQUEST_GET_VIEWPORT)
		wayland.put_new_id(&msg, w.viewport)
		wayland.put_object(&msg, w.surface)
		wayland.send(&w.conn, &msg) or_return
	}
	if w.frac_scale_mgr != 0 && w.viewport != 0 {
		w.frac_scale = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.frac_scale_mgr, WP_FRACTIONAL_SCALE_MANAGER_V1_REQUEST_GET_FRACTIONAL_SCALE)
		wayland.put_new_id(&msg, w.frac_scale)
		wayland.put_object(&msg, w.surface)
		wayland.send(&w.conn, &msg) or_return
	}

	if w.layer_shell != 0 {
		ns := cfg.app_id
		if len(ns) == 0 {
			ns = "omoji"
		}
		w.layer_surface = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.layer_shell, ZWLR_LAYER_SHELL_V1_REQUEST_GET_LAYER_SURFACE)
		wayland.put_new_id(&msg, w.layer_surface)
		wayland.put_object(&msg, w.surface)
		wayland.put_object(&msg, 0)
		wayland.put_uint(&msg, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY)
		wayland.put_string(&msg, ns)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.layer_surface, ZWLR_LAYER_SURFACE_V1_REQUEST_SET_SIZE)
		wayland.put_uint(&msg, u32(w.logical_w))
		wayland.put_uint(&msg, u32(w.logical_h))
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.layer_surface, ZWLR_LAYER_SURFACE_V1_REQUEST_SET_ANCHOR)
		wayland.put_uint(&msg, 0)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.layer_surface, ZWLR_LAYER_SURFACE_V1_REQUEST_SET_KEYBOARD_INTERACTIVITY)
		wayland.put_uint(&msg, ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_EXCLUSIVE)
		wayland.send(&w.conn, &msg) or_return
		w.using_layer_shell = true
	} else {
		w.xdg_surface = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.xdg_wm_base, XDG_WM_BASE_REQUEST_GET_XDG_SURFACE)
		wayland.put_new_id(&msg, w.xdg_surface)
		wayland.put_object(&msg, w.surface)
		wayland.send(&w.conn, &msg) or_return

		w.xdg_toplevel = wayland.new_id(&w.conn) or_return
		wayland.message_begin(&msg, w.xdg_surface, XDG_SURFACE_REQUEST_GET_TOPLEVEL)
		wayland.put_new_id(&msg, w.xdg_toplevel)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.xdg_toplevel, XDG_TOPLEVEL_REQUEST_SET_TITLE)
		wayland.put_string(&msg, cfg.title)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.xdg_toplevel, XDG_TOPLEVEL_REQUEST_SET_APP_ID)
		wayland.put_string(&msg, cfg.app_id)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.xdg_toplevel, XDG_TOPLEVEL_REQUEST_SET_MIN_SIZE)
		wayland.put_int(&msg, w.content_w)
		wayland.put_int(&msg, w.content_h)
		wayland.send(&w.conn, &msg) or_return

		wayland.message_begin(&msg, w.xdg_toplevel, XDG_TOPLEVEL_REQUEST_SET_MAX_SIZE)
		wayland.put_int(&msg, w.content_w)
		wayland.put_int(&msg, w.content_h)
		wayland.send(&w.conn, &msg) or_return
		w.using_layer_shell = false
	}

	if !w.repeat_open {
		tfd, terr := linux.timerfd_create(.MONOTONIC, {.NONBLOCK, .CLOEXEC})
		if terr != .NONE {
			return terr
		}
		w.repeat_fd = tfd
		w.repeat_open = true
	}

	set_surface_input_region(w) or_return

	wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_COMMIT)
	wayland.send(&w.conn, &msg) or_return
	return wayland.flush(&w.conn)
}

// Drains queued events or blocks with zero CPU in poll until an event arrives.
@(require_results)
wait_events :: proc(w: ^Window, out: []Gui_Event) -> (count: int, err: Error) {
	if len(out) == 0 {
		return 0, nil
	}
	if n := drain_events(w, out); n > 0 {
		return n, nil
	}
	process_pending_wayland(w) or_return
	if n := drain_events(w, out); n > 0 {
		return n, nil
	}
	wayland.flush(&w.conn) or_return
	for {
		fds := [3]linux.Poll_Fd{
			{fd = w.conn.fd, events = {.IN}},
			{fd = w.instance.open ? w.instance.sock_fd : linux.Fd(-1), events = {.IN}},
			{fd = w.repeat_open ? w.repeat_fd : linux.Fd(-1), events = {.IN}},
		}
		_, poll_err := linux.poll(fds[:], -1)
		if poll_err == .EINTR {
			continue
		}
		if poll_err != .NONE {
			return 0, poll_err
		}
		if .IN in fds[0].revents {
			_, read_err := wayland.read_events(&w.conn)
			if read_err != nil {
				return 0, read_err
			}
			process_pending_wayland(w) or_return
		} else if .HUP in fds[0].revents || .ERR in fds[0].revents {
			return 0, wayland.Error(wayland.Wayland_Error.Connection_Lost)
		}
		if .IN in fds[1].revents && instance_poll_close(&w.instance) {
			push_event(w, Close_Event{})
		}
		if .IN in fds[2].revents {
			handle_repeat_tick(w)
		}
		wayland.flush(&w.conn) or_return
		if n := drain_events(w, out); n > 0 {
			return n, nil
		}
	}
}

// Publishes UTF-8 text on the Wayland clipboard using wl_data_source.
@(require_results)
copy_to_clipboard :: proc(w: ^Window, text: string) -> Error {
	if w.data_device_mgr == 0 || w.data_device == 0 {
		return Gui_Error.Clipboard_Failed
	}
	clear(&w.clip_bytes)
	_, alloc_err := append(&w.clip_bytes, text)
	if alloc_err != nil {
		return alloc_err
	}
	if w.clip_source != 0 {
		send_destroy(&w.conn, w.clip_source, wayland.WL_DATA_SOURCE_REQUEST_DESTROY)
		w.clip_source = 0
	}
	source := wayland.new_id(&w.conn) or_return
	msg: wayland.Message
	wayland.message_begin(&msg, w.data_device_mgr, wayland.WL_DATA_DEVICE_MANAGER_REQUEST_CREATE_DATA_SOURCE)
	wayland.put_new_id(&msg, source)
	wayland.send(&w.conn, &msg) or_return

	mimes := [3]string{"text/plain;charset=utf-8", "UTF8_STRING", "text/plain"}
	for mime in mimes {
		wayland.message_begin(&msg, source, wayland.WL_DATA_SOURCE_REQUEST_OFFER)
		wayland.put_string(&msg, mime)
		wayland.send(&w.conn, &msg) or_return
	}

	wayland.message_begin(&msg, w.data_device, wayland.WL_DATA_DEVICE_REQUEST_SET_SELECTION)
	wayland.put_object(&msg, source)
	wayland.put_uint(&msg, w.last_input_serial)
	wayland.send(&w.conn, &msg) or_return

	w.clip_source = source
	w.clip_cancelled = false
	return wayland.flush(&w.conn)
}

// Destroys window, buffers, xkb, and lock while keeping the clipboard alive.
close_window_keep_clipboard :: proc(w: ^Window) {
	disarm_repeat(w)
	if w.repeat_open {
		_ = linux.close(w.repeat_fd)
		w.repeat_fd = linux.Fd(-1)
		w.repeat_open = false
	}
	if w.conn.open {
		if w.layer_surface != 0 {
			send_destroy(&w.conn, w.layer_surface, ZWLR_LAYER_SURFACE_V1_REQUEST_DESTROY)
			w.layer_surface = 0
		}
		if w.xdg_toplevel != 0 {
			send_destroy(&w.conn, w.xdg_toplevel, XDG_TOPLEVEL_REQUEST_DESTROY)
			w.xdg_toplevel = 0
		}
		if w.xdg_surface != 0 {
			send_destroy(&w.conn, w.xdg_surface, XDG_SURFACE_REQUEST_DESTROY)
			w.xdg_surface = 0
		}
		if w.frac_scale != 0 {
			send_destroy(&w.conn, w.frac_scale, WP_FRACTIONAL_SCALE_V1_REQUEST_DESTROY)
			w.frac_scale = 0
		}
		if w.viewport != 0 {
			send_destroy(&w.conn, w.viewport, WP_VIEWPORT_REQUEST_DESTROY)
			w.viewport = 0
		}
		if w.surface != 0 {
			send_destroy(&w.conn, w.surface, WL_SURFACE_REQUEST_DESTROY)
			w.surface = 0
		}
	}
	for &buf in w.buffers {
		shm_destroy_buffer(w, &buf)
	}
	if w.conn.open {
		if w.keyboard != 0 {
			send_destroy(&w.conn, w.keyboard, WL_KEYBOARD_REQUEST_RELEASE)
			w.keyboard = 0
		}
		if w.pointer != 0 {
			send_destroy(&w.conn, w.pointer, WL_POINTER_REQUEST_RELEASE)
			w.pointer = 0
		}
		if w.data_device != 0 && w.data_device_mgr_ver >= 2 {
			send_destroy(&w.conn, w.data_device, wayland.WL_DATA_DEVICE_REQUEST_RELEASE)
			w.data_device = 0
		}
		_ = wayland.flush(&w.conn)
	}
	xkb.unload(&w.kbd)
	instance_release(&w.instance)
	w.configured = false
	w.ev_head = 0
	w.ev_count = 0
}

// Serves clipboard send requests until ownership is cancelled or disconnected.
serve_clipboard :: proc(w: ^Window) {
	if w.clip_source == 0 || w.clip_cancelled || !w.conn.open {
		return
	}
	_ = wayland.flush(&w.conn)
	for !w.clip_cancelled {
		for {
			ev, ok, err := wayland.next_event(&w.conn)
			if err != nil {
				return
			}
			if !ok {
				break
			}
			handle_clipboard_event(w, &ev)
		}
		if w.clip_cancelled {
			return
		}
		fds := [1]linux.Poll_Fd{{fd = w.conn.fd, events = {.IN}}}
		_, poll_err := linux.poll(fds[:], -1)
		if poll_err == .EINTR {
			continue
		}
		if poll_err != .NONE {
			return
		}
		if .IN not_in fds[0].revents {
			return
		}
		if _, read_err := wayland.read_events(&w.conn); read_err != nil {
			return
		}
	}
}

// Performs idempotent full teardown of window, clipboard, and Wayland socket.
destroy :: proc(w: ^Window) {
	close_window_keep_clipboard(w)
	if w.conn.open && w.clip_source != 0 {
		send_destroy(&w.conn, w.clip_source, wayland.WL_DATA_SOURCE_REQUEST_DESTROY)
		_ = wayland.flush(&w.conn)
	}
	if w.clip_bytes != nil {
		delete(w.clip_bytes)
	}
	wayland.close(&w.conn)
	w^ = {}
}

// Performs the initial registry roundtrip and binds required/optional globals.
@(private, require_results)
roundtrip_registry :: proc(w: ^Window) -> Error {
	sync_cb := wayland.sync(&w.conn) or_return
	wayland.flush(&w.conn) or_return
	for {
		wayland.wait_readable(&w.conn, 5000) or_return
		_ = wayland.read_events(&w.conn) or_return
		for {
			ev, ok, err := wayland.next_event(&w.conn)
			if err != nil {
				return err
			}
			if !ok {
				break
			}
			if ev.object == w.registry && ev.opcode == wayland.REGISTRY_GLOBAL {
				bind_global(w, &ev) or_return
			} else if ev.object == sync_cb && ev.opcode == wayland.CALLBACK_DONE {
				return nil
			}
		}
	}
}

// Binds a single registry global if needed by omoji.
@(private, require_results)
bind_global :: proc(w: ^Window, ev: ^wayland.Event) -> Error {
	g, g_err := wayland.read_global(ev)
	if g_err != .None {
		return wayland.Error(g_err)
	}
	switch g.interface {
	case WL_COMPOSITOR_INTERFACE:
		ver := min(g.version, 4)
		w.compositor = wayland.bind(&w.conn, w.registry, g.name, g.interface, ver) or_return
		w.compositor_version = ver
	case WL_SHM_INTERFACE:
		w.shm = wayland.bind(&w.conn, w.registry, g.name, g.interface, 1) or_return
	case WL_SEAT_INTERFACE:
		ver := min(g.version, 5)
		w.seat = wayland.bind(&w.conn, w.registry, g.name, g.interface, ver) or_return
		w.seat_version = ver
	case wayland.WL_DATA_DEVICE_MANAGER_INTERFACE:
		ver := min(g.version, 3)
		w.data_device_mgr = wayland.bind(&w.conn, w.registry, g.name, g.interface, ver) or_return
		w.data_device_mgr_ver = ver
	case XDG_WM_BASE_INTERFACE:
		ver := min(g.version, 2)
		w.xdg_wm_base = wayland.bind(&w.conn, w.registry, g.name, g.interface, ver) or_return
	case ZWLR_LAYER_SHELL_V1_INTERFACE:
		ver := min(g.version, 4)
		w.layer_shell = wayland.bind(&w.conn, w.registry, g.name, g.interface, ver) or_return
		w.layer_shell_ver = ver
	case WP_VIEWPORTER_INTERFACE:
		w.viewporter = wayland.bind(&w.conn, w.registry, g.name, g.interface, 1) or_return
	case WP_FRACTIONAL_SCALE_MANAGER_V1_INTERFACE:
		w.frac_scale_mgr = wayland.bind(&w.conn, w.registry, g.name, g.interface, 1) or_return
	}
	return nil
}

// Roundtrips after binding wl_seat to learn keyboard/pointer capabilities.
@(private, require_results)
wait_seat_capabilities :: proc(w: ^Window) -> (caps: u32, err: Error) {
	sync_cb := wayland.sync(&w.conn) or_return
	wayland.flush(&w.conn) or_return
	for {
		wayland.wait_readable(&w.conn, 5000) or_return
		_ = wayland.read_events(&w.conn) or_return
		for {
			ev, ok, ev_err := wayland.next_event(&w.conn)
			if ev_err != nil {
				return 0, ev_err
			}
			if !ok {
				break
			}
			if ev.object == w.seat && ev.opcode == WL_SEAT_EVENT_CAPABILITIES {
				c, read_err := wayland.read_uint(&ev.args)
				if read_err == .None {
					caps = c
				}
			} else if ev.object == sync_cb && ev.opcode == wayland.CALLBACK_DONE {
				return caps, nil
			}
		}
	}
}

// Processes all Wayland events already buffered in the connection.
@(private, require_results)
process_pending_wayland :: proc(w: ^Window) -> Error {
	for {
		ev, ok, err := wayland.next_event(&w.conn)
		if err != nil {
			return err
		}
		if !ok {
			return nil
		}
		dispatch_event(w, &ev)
	}
}

// Dispatches one decoded Wayland event to the appropriate handler.
@(private)
dispatch_event :: proc(w: ^Window, ev: ^wayland.Event) {
	switch ev.object {
	case w.xdg_wm_base:
		if ev.opcode == XDG_WM_BASE_EVENT_PING {
			if serial, err := wayland.read_uint(&ev.args); err == .None {
				msg: wayland.Message
				wayland.message_begin(&msg, w.xdg_wm_base, XDG_WM_BASE_REQUEST_PONG)
				wayland.put_uint(&msg, serial)
				_ = wayland.send(&w.conn, &msg)
			}
		}
	case w.xdg_surface:
		if ev.opcode == XDG_SURFACE_EVENT_CONFIGURE {
			if serial, err := wayland.read_uint(&ev.args); err == .None {
				msg: wayland.Message
				wayland.message_begin(&msg, w.xdg_surface, XDG_SURFACE_REQUEST_ACK_CONFIGURE)
				wayland.put_uint(&msg, serial)
				_ = wayland.send(&w.conn, &msg)
				if w.pending_logical_w > 0 {
					w.content_w = w.pending_logical_w
				}
				if w.pending_logical_h > 0 {
					w.content_h = w.pending_logical_h
				}
				w.pending_logical_w = 0
				w.pending_logical_h = 0
				w.logical_w, w.logical_h = surface_size_from_content(w.content_w, w.content_h, w.margins)
				set_xdg_window_geometry(w)
				_ = set_surface_input_region(w)
				apply_configure(w)
			}
		}
	case w.xdg_toplevel:
		if ev.opcode == XDG_TOPLEVEL_EVENT_CONFIGURE {
			pw, e1 := wayland.read_int(&ev.args)
			ph, e2 := wayland.read_int(&ev.args)
			if e1 == .None && e2 == .None {
				w.pending_logical_w = pw
				w.pending_logical_h = ph
			}
		} else if ev.opcode == XDG_TOPLEVEL_EVENT_CLOSE {
			push_event(w, Close_Event{})
		}
	case w.layer_surface:
		if ev.opcode == ZWLR_LAYER_SURFACE_V1_EVENT_CONFIGURE {
			serial, e1 := wayland.read_uint(&ev.args)
			lw, e2 := wayland.read_uint(&ev.args)
			lh, e3 := wayland.read_uint(&ev.args)
			if e1 == .None && e2 == .None && e3 == .None {
				msg: wayland.Message
				wayland.message_begin(&msg, w.layer_surface, ZWLR_LAYER_SURFACE_V1_REQUEST_ACK_CONFIGURE)
				wayland.put_uint(&msg, serial)
				_ = wayland.send(&w.conn, &msg)
				if lw > 0 {
					w.logical_w = i32(lw)
				}
				if lh > 0 {
					w.logical_h = i32(lh)
				}
				w.content_w, w.content_h = content_size_from_surface(w.logical_w, w.logical_h, w.margins)
				_ = set_surface_input_region(w)
				apply_configure(w)
			}
		} else if ev.opcode == ZWLR_LAYER_SURFACE_V1_EVENT_CLOSED {
			push_event(w, Close_Event{})
		}
	case w.frac_scale:
		if ev.opcode == WP_FRACTIONAL_SCALE_V1_EVENT_PREFERRED_SCALE {
			if raw, err := wayland.read_uint(&ev.args); err == .None && raw > 0 {
				new_scale := i32((i64(raw) * 1000 + 60) / 120)
				if new_scale > 0 && new_scale != w.scale_permille {
					w.scale_permille = new_scale
					if w.configured {
						apply_configure(w)
					} else {
						w.width = scale_dim(w.logical_w, w.scale_permille)
						w.height = scale_dim(w.logical_h, w.scale_permille)
					}
				}
			}
		}
	case w.keyboard:
		handle_keyboard_event(w, ev)
	case w.pointer:
		handle_pointer_event(w, ev)
	case w.data_device:
		if ev.opcode == wayland.WL_DATA_DEVICE_EVENT_DATA_OFFER {
			if offer, err := wayland.read_new_id(&ev.args); err == .None && offer != 0 {
				send_destroy(&w.conn, offer, wayland.WL_DATA_OFFER_REQUEST_DESTROY)
			}
		}
	case w.clip_source:
		handle_clipboard_event(w, ev)
	case:
		if ev.opcode == WL_BUFFER_EVENT_RELEASE {
			for &buf in w.buffers {
				if buf.id == ev.object {
					buf.busy = false
					break
				}
			}
		}
	}
}

// Handles wl_data_source send and cancelled events for our clipboard offer.
@(private)
handle_clipboard_event :: proc(w: ^Window, ev: ^wayland.Event) {
	if ev.object == w.data_device && ev.opcode == wayland.WL_DATA_DEVICE_EVENT_DATA_OFFER {
		if offer, err := wayland.read_new_id(&ev.args); err == .None && offer != 0 {
			send_destroy(&w.conn, offer, wayland.WL_DATA_OFFER_REQUEST_DESTROY)
		}
		return
	}
	if ev.object != w.clip_source {
		return
	}
	switch ev.opcode {
	case wayland.WL_DATA_SOURCE_EVENT_SEND:
		_, _ = wayland.read_string(&ev.args)
		fd, fd_err := wayland.take_fd(&w.conn)
		if fd_err != nil {
			return
		}
		write_all_fd(fd, w.clip_bytes[:])
		_ = linux.close(fd)
	case wayland.WL_DATA_SOURCE_EVENT_CANCELLED:
		w.clip_cancelled = true
	}
}

// Writes clipboard payload bytes to a receiver pipe with bounded poll wait.
@(private)
write_all_fd :: proc(fd: linux.Fd, data: []u8) {
	sent := 0
	for sent < len(data) {
		n, err := linux.write(fd, data[sent:])
		if err == .EINTR {
			continue
		}
		if err == .EAGAIN || err == .EWOULDBLOCK {
			fds := [1]linux.Poll_Fd{{fd = fd, events = {.OUT}}}
			ready, poll_err := linux.poll(fds[:], CLIPBOARD_WRITE_TIMEOUT_MS)
			if poll_err == .EINTR {
				continue
			}
			if poll_err != .NONE || ready <= 0 {
				return
			}
			continue
		}
		if err != .NONE || n <= 0 {
			return
		}
		sent += n
	}
}

// Updates physical dimensions, marks configured, and emits Configure_Event.
@(private)
apply_configure :: proc(w: ^Window) {
	w.width = scale_dim(w.logical_w, w.scale_permille)
	w.height = scale_dim(w.logical_h, w.scale_permille)
	w.configured = true
	push_event(
		w,
		Configure_Event {
			width          = w.width,
			height         = w.height,
			scale_permille = w.scale_permille,
		},
	)
}

// Restricts pointer input to the content rectangle inside the surface.
@(private, require_results)
set_surface_input_region :: proc(w: ^Window) -> Error {
	if w.compositor == 0 || w.surface == 0 {
		return nil
	}
	reg := wayland.new_id(&w.conn) or_return
	msg: wayland.Message
	wayland.message_begin(&msg, w.compositor, WL_COMPOSITOR_REQUEST_CREATE_REGION)
	wayland.put_new_id(&msg, reg)
	wayland.send(&w.conn, &msg) or_return

	wayland.message_begin(&msg, reg, WL_REGION_REQUEST_ADD)
	wayland.put_int(&msg, w.margins.left)
	wayland.put_int(&msg, w.margins.top)
	wayland.put_int(&msg, w.content_w)
	wayland.put_int(&msg, w.content_h)
	if send_err := wayland.send(&w.conn, &msg); send_err != nil {
		send_destroy(&w.conn, reg, WL_REGION_REQUEST_DESTROY)
		return send_err
	}

	wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_SET_INPUT_REGION)
	wayland.put_object(&msg, reg)
	if send_err := wayland.send(&w.conn, &msg); send_err != nil {
		send_destroy(&w.conn, reg, WL_REGION_REQUEST_DESTROY)
		return send_err
	}

	send_destroy(&w.conn, reg, WL_REGION_REQUEST_DESTROY)
	return nil
}

// Sets the xdg_surface content geometry excluding shadow margins.
@(private)
set_xdg_window_geometry :: proc(w: ^Window) {
	if w.xdg_surface == 0 {
		return
	}
	msg: wayland.Message
	wayland.message_begin(&msg, w.xdg_surface, XDG_SURFACE_REQUEST_SET_WINDOW_GEOMETRY)
	wayland.put_int(&msg, w.margins.left)
	wayland.put_int(&msg, w.margins.top)
	wayland.put_int(&msg, w.content_w)
	wayland.put_int(&msg, w.content_h)
	_ = wayland.send(&w.conn, &msg)
}

// Sends a zero-argument destructor or release request.
@(private)
send_destroy :: proc(conn: ^wayland.Connection, object: u32, opcode: u16) {
	msg: wayland.Message
	wayland.message_begin(&msg, object, opcode)
	_ = wayland.send(conn, &msg)
}

// Enqueues a decoded event into the fixed-size ring buffer.
@(private)
push_event :: proc(w: ^Window, ev: Gui_Event) {
	if w.ev_count == EVENT_QUEUE_CAP {
		w.ev_head = (w.ev_head + 1) % EVENT_QUEUE_CAP
		w.ev_count -= 1
	}
	idx := (w.ev_head + w.ev_count) % EVENT_QUEUE_CAP
	w.events[idx] = ev
	w.ev_count += 1
}

// Copies up to len(out) queued events into out and returns how many were drained.
@(private)
drain_events :: proc(w: ^Window, out: []Gui_Event) -> int {
	n := min(len(out), w.ev_count)
	for i in 0 ..< n {
		out[i] = w.events[(w.ev_head + i) % EVENT_QUEUE_CAP]
	}
	w.ev_head = (w.ev_head + n) % EVENT_QUEUE_CAP
	w.ev_count -= n
	return n
}
