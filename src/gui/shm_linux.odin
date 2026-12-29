#+build linux
package gui

import "core:sys/linux"
import "onaz:gfx/canvas"
import "onaz:platform/linux/wayland"

// Double-buffered SHM slot count.
BUFFER_SLOTS :: 2

// Memory-mapped Wayland SHM buffer and its pool object ID.
Shm_Buffer :: struct {
	id:       u32,
	pool_id:  u32,
	fd:       linux.Fd,
	pixels:   []u32,
	byte_len: uint,
	busy:     bool,
	width:    i32,
	height:   i32,
}

// Allocates or recreates a memfd-backed ARGB8888 Wayland buffer in the slot.
@(private, require_results)
shm_ensure_buffer :: proc(
	w: ^Window,
	buf: ^Shm_Buffer,
	width, height: i32,
) -> (
	err: Error,
) {
	if width <= 0 || height <= 0 {
		return Gui_Error.Buffer_Failed
	}
	if buf.id != 0 && buf.width == width && buf.height == height {
		return nil
	}
	shm_destroy_buffer(w, buf)
	stride := i64(width) * 4
	byte_size := stride * i64(height)
	if byte_size <= 0 || byte_size > i64(max(i32)) {
		return Gui_Error.Buffer_Failed
	}
	fd, mem_err := linux.memfd_create("omoji-shm", {.CLOEXEC})
	if mem_err != .NONE {
		return mem_err
	}
	if trunc_err := linux.ftruncate(fd, byte_size); trunc_err != .NONE {
		_ = linux.close(fd)
		return trunc_err
	}
	ptr, map_err := linux.mmap(0, uint(byte_size), {.READ, .WRITE}, {.SHARED}, fd, 0)
	if map_err != .NONE {
		_ = linux.close(fd)
		return map_err
	}
	pool_id, pool_err := wayland.new_id(&w.conn)
	if pool_err != nil {
		_ = linux.munmap(ptr, uint(byte_size))
		_ = linux.close(fd)
		return pool_err
	}
	msg: wayland.Message
	wayland.message_begin(&msg, w.shm, WL_SHM_REQUEST_CREATE_POOL)
	wayland.put_new_id(&msg, pool_id)
	if !wayland.put_fd(&msg, i32(fd)) {
		_ = linux.munmap(ptr, uint(byte_size))
		_ = linux.close(fd)
		return wayland.Error(msg.err)
	}
	wayland.put_int(&msg, i32(byte_size))
	if send_err := wayland.send(&w.conn, &msg); send_err != nil {
		_ = linux.munmap(ptr, uint(byte_size))
		return send_err
	}
	buf_id, buf_err := wayland.new_id(&w.conn)
	if buf_err != nil {
		send_destroy(&w.conn, pool_id, WL_SHM_POOL_REQUEST_DESTROY)
		_ = linux.munmap(ptr, uint(byte_size))
		return buf_err
	}
	wayland.message_begin(&msg, pool_id, WL_SHM_POOL_REQUEST_CREATE_BUFFER)
	wayland.put_new_id(&msg, buf_id)
	wayland.put_int(&msg, 0)
	wayland.put_int(&msg, width)
	wayland.put_int(&msg, height)
	wayland.put_int(&msg, i32(stride))
	wayland.put_uint(&msg, WL_SHM_FORMAT_ARGB8888)
	if send_err := wayland.send(&w.conn, &msg); send_err != nil {
		send_destroy(&w.conn, pool_id, WL_SHM_POOL_REQUEST_DESTROY)
		_ = linux.munmap(ptr, uint(byte_size))
		return send_err
	}
	pixel_count := int(width) * int(height)
	buf^ = {
		id       = buf_id,
		pool_id  = pool_id,
		fd       = linux.Fd(-1),
		pixels   = ([^]u32)(ptr)[:pixel_count],
		byte_len = uint(byte_size),
		busy     = false,
		width    = width,
		height   = height,
	}
	return nil
}

// Releases a buffer's Wayland objects and unmaps its backing memory.
@(private)
shm_destroy_buffer :: proc(w: ^Window, buf: ^Shm_Buffer) {
	if w.conn.open {
		if buf.id != 0 {
			send_destroy(&w.conn, buf.id, WL_BUFFER_REQUEST_DESTROY)
		}
		if buf.pool_id != 0 {
			send_destroy(&w.conn, buf.pool_id, WL_SHM_POOL_REQUEST_DESTROY)
		}
	}
	if len(buf.pixels) > 0 && buf.byte_len > 0 {
		_ = linux.munmap(raw_data(buf.pixels), buf.byte_len)
	}
	if buf.fd >= 0 {
		_ = linux.close(buf.fd)
	}
	buf^ = {
		fd = linux.Fd(-1),
	}
}

// Acquires a free SHM buffer matching the window size and wraps it in a Canvas.
@(require_results)
begin_frame :: proc(w: ^Window) -> (c: canvas.Canvas, slot: int, ok: bool) {
	if w.width <= 0 || w.height <= 0 || w.shm == 0 {
		return {}, -1, false
	}
	chosen := -1
	for i in 0 ..< BUFFER_SLOTS {
		if !w.buffers[i].busy {
			chosen = i
			break
		}
	}
	if chosen < 0 {
		return {}, -1, false
	}
	if err := shm_ensure_buffer(w, &w.buffers[chosen], w.width, w.height); err != nil {
		return {}, -1, false
	}
	buf := &w.buffers[chosen]
	c = canvas.canvas_make(buf.pixels, buf.width, buf.height, buf.width)
	return c, chosen, true
}

// Attaches the rendered buffer, submits damage rects, commits, and flushes.
@(require_results)
commit_frame :: proc(w: ^Window, slot: int, damage: []canvas.Rect) -> Error {
	if slot < 0 || slot >= BUFFER_SLOTS || w.surface == 0 {
		return Gui_Error.Buffer_Failed
	}
	buf := &w.buffers[slot]
	if buf.id == 0 {
		return Gui_Error.Buffer_Failed
	}
	msg: wayland.Message
	wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_ATTACH)
	wayland.put_object(&msg, buf.id)
	wayland.put_int(&msg, 0)
	wayland.put_int(&msg, 0)
	wayland.send(&w.conn, &msg) or_return

	if w.viewport != 0 && w.logical_w > 0 && w.logical_h > 0 {
		wayland.message_begin(&msg, w.viewport, WP_VIEWPORT_REQUEST_SET_DESTINATION)
		wayland.put_int(&msg, w.logical_w)
		wayland.put_int(&msg, w.logical_h)
		wayland.send(&w.conn, &msg) or_return
	}

	if len(damage) == 0 {
		send_damage(w, 0, 0, buf.width, buf.height) or_return
	} else {
		for r in damage {
			if r.w <= 0 || r.h <= 0 {
				continue
			}
			send_damage(w, r.x, r.y, r.w, r.h) or_return
		}
	}

	wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_COMMIT)
	wayland.send(&w.conn, &msg) or_return
	buf.busy = true
	return wayland.flush(&w.conn)
}

// Sends physical damage_buffer on compositor v4+, falling back to logical damage.
@(private, require_results)
send_damage :: proc(w: ^Window, x, y, width, height: i32) -> Error {
	msg: wayland.Message
	if w.compositor_version >= 4 {
		wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_DAMAGE_BUFFER)
		wayland.put_int(&msg, x)
		wayland.put_int(&msg, y)
		wayland.put_int(&msg, width)
		wayland.put_int(&msg, height)
	} else {
		wayland.message_begin(&msg, w.surface, WL_SURFACE_REQUEST_DAMAGE)
		wayland.put_int(&msg, x)
		wayland.put_int(&msg, y)
		wayland.put_int(&msg, width)
		wayland.put_int(&msg, height)
	}
	return wayland.send(&w.conn, &msg)
}
