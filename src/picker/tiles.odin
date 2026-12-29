#+build linux
package picker

import "core:encoding/endian"
import "core:mem"
import "core:os"
import "core:strings"
import "core:sys/linux"
import "onaz:gfx/canvas"
import "onaz:gfx/text"

import "../emoji"

TILE_CACHE_MAGIC :: "OMJT"
TILE_CACHE_VERSION :: u16(2)
TILE_HEADER_SIZE :: 32
TILE_ENTRY_SIZE :: 12
MAX_CACHED_TILES :: 512

// Tile_Source identifies where a cached emoji bitmap lives.
Tile_Source :: enum u8 {
	None,
	Disk,
	Session,
}

// Tile_Slot indexes one tile inside either disk_pixels or session_pixels.
Tile_Slot :: struct {
	off:    u32,
	w, h:   u16,
	source: Tile_Source,
}

// Tile_Cache serves premultiplied ARGB tiles from an mmap'd disk cache and session buffer.
Tile_Cache :: struct {
	slots:          []Tile_Slot,
	disk_map:       []u8,
	disk_pixels:    []u32,
	session_pixels: [dynamic]u32,
	emoji_count:    int,
	emoji_px:       i32,
	tab_px:         i32,
	tile_px:        i32,
	tab_tile_px:    i32,
	font_fp:        Font_Fingerprint,
	cached_count:   int,
	dirty:          bool,
	heap_alloc:     mem.Allocator,
}

// tiles_init prepares slot metadata and mmaps an existing tile cache when fingerprint matches.
tiles_init :: proc(
	tc: ^Tile_Cache,
	emoji_count: int,
	cell_px, emoji_px, tab_px: i32,
	fp: Font_Fingerprint,
	cache_path: string,
	arena_alloc, heap_alloc: mem.Allocator,
) {
	tc^ = {}
	if emoji_count <= 0 || emoji_px <= 0 || arena_alloc.procedure == nil {
		return
	}
	total_slots := emoji_count + emoji.GROUP_COUNT
	slots, err := make([]Tile_Slot, total_slots, arena_alloc)
	if err != nil {
		return
	}
	tc.slots = slots
	tc.emoji_count = emoji_count
	tc.emoji_px = emoji_px
	tc.tab_px = tab_px
	tc.tile_px = max(1, cell_px - 4) if cell_px > 4 else max(1, cell_px)
	tc.tab_tile_px = max(tab_px + 8, 20)
	tc.font_fp = fp
	tc.heap_alloc = heap_alloc
	tc.session_pixels = make([dynamic]u32, 0, 0, heap_alloc)

	if len(cache_path) > 0 && fp.size > 0 {
		load_disk_tile_cache(tc, cache_path)
	}
}

// tiles_destroy unmaps the disk cache and releases session pixel storage (idempotent).
tiles_destroy :: proc(tc: ^Tile_Cache) {
	if len(tc.disk_map) > 0 {
		_ = linux.munmap(raw_data(tc.disk_map), len(tc.disk_map))
	}
	delete(tc.session_pixels)
	tc^ = {}
}

// tiles_reset_size releases current tile buffers and reinitializes for a new HiDPI scale.
tiles_reset_size :: proc(
	tc: ^Tile_Cache,
	emoji_count: int,
	cell_px, emoji_px, tab_px: i32,
	fp: Font_Fingerprint,
	cache_path: string,
	arena_alloc, heap_alloc: mem.Allocator,
) {
	tiles_destroy(tc)
	tiles_init(tc, emoji_count, cell_px, emoji_px, tab_px, fp, cache_path, arena_alloc, heap_alloc)
}

// tiles_get_or_decode returns a cached premultiplied tile or decodes seq once via text.Engine.
tiles_get_or_decode :: proc(
	tc: ^Tile_Cache,
	eng: ^text.Engine,
	slot_idx: int,
	seq: string,
	px, box_px: i32,
) -> (
	pixels: []u32,
	w, h: i32,
	ok: bool,
) {
	if slot_idx < 0 || slot_idx >= len(tc.slots) || box_px <= 0 {
		return nil, 0, 0, false
	}
	slot := &tc.slots[slot_idx]
	switch slot.source {
	case .Disk:
		count := int(slot.w) * int(slot.h)
		end := int(slot.off) + count
		if end <= len(tc.disk_pixels) {
			return tc.disk_pixels[slot.off:end], i32(slot.w), i32(slot.h), true
		}
		slot^ = {}
	case .Session:
		count := int(slot.w) * int(slot.h)
		end := int(slot.off) + count
		if end <= len(tc.session_pixels) {
			return tc.session_pixels[slot.off:end], i32(slot.w), i32(slot.h), true
		}
		slot^ = {}
	case .None:
	}

	if eng == nil || !eng.loaded || px <= 0 || len(seq) == 0 {
		return nil, 0, 0, false
	}
	if box_px > i32(max(u16)) {
		return nil, 0, 0, false
	}

	pixel_count := int(box_px) * int(box_px)
	scratch, s_err := make([]u32, pixel_count, context.temp_allocator)
	if s_err != nil {
		return nil, 0, 0, false
	}

	prev_px := eng.px
	if text.set_pixel_size(eng, px) != nil {
		return nil, 0, 0, false
	}
	defer if prev_px > 0 && prev_px != eng.px {
		_ = text.set_pixel_size(eng, prev_px)
	}

	tw, m_err := text.measure(eng, seq)
	draw_x: i32
	if m_err == nil && tw > 0 {
		draw_x = (box_px - tw) / 2
	}
	asc, desc, _ := text.metrics(eng)
	baseline: i32
	if asc + desc > 0 {
		baseline = (box_px + asc - desc) / 2
	} else {
		baseline = box_px / 2 + px / 3
	}

	tile_c := canvas.canvas_make(scratch, box_px, box_px, box_px)
	_, _ = text.draw(
		eng,
		&tile_c,
		draw_x,
		baseline,
		seq,
		canvas.rgba(255, 255, 255, 255),
		max(box_px * 4, 1024),
	)

	off := u32(len(tc.session_pixels))
	if _, a_err := append(&tc.session_pixels, ..scratch); a_err != nil {
		return nil, 0, 0, false
	}
	slot^ = Tile_Slot{
		off    = off,
		w      = u16(box_px),
		h      = u16(box_px),
		source = .Session,
	}
	if tc.cached_count < MAX_CACHED_TILES {
		tc.cached_count += 1
		tc.dirty = true
	}
	end := int(off) + pixel_count
	return tc.session_pixels[off:end], box_px, box_px, true
}

// tiles_save_atomic writes cached tiles (up to MAX_CACHED_TILES) atomically to cache_path.
tiles_save_atomic :: proc(tc: ^Tile_Cache, cache_path: string) {
	if !tc.dirty || len(cache_path) == 0 || tc.font_fp.size <= 0 || tc.emoji_count <= 0 {
		return
	}
	parent := os.dir(cache_path)
	if parent != "" && parent != "." {
		if err := os.make_directory_all(parent); err != nil && err != .Exist {
			return
		}
	}

	tile_count := 0
	total_pixels := 0
	for s in tc.slots {
		if s.source == .None || s.w == 0 || s.h == 0 {
			continue
		}
		if tile_count >= MAX_CACHED_TILES {
			break
		}
		tile_count += 1
		total_pixels += int(s.w) * int(s.h)
	}
	if tile_count == 0 {
		tc.dirty = false
		return
	}

	total_bytes := TILE_HEADER_SIZE + tile_count * TILE_ENTRY_SIZE + total_pixels * size_of(u32)
	buf, b_err := make([]u8, total_bytes, tc.heap_alloc)
	if b_err != nil {
		return
	}
	defer delete(buf, tc.heap_alloc)

	copy(buf[0:4], TILE_CACHE_MAGIC)
	endian.unchecked_put_u16le(buf[4:6], TILE_CACHE_VERSION)
	endian.unchecked_put_u16le(buf[6:8], u16(tc.emoji_px))
	endian.unchecked_put_u16le(buf[8:10], u16(tc.tab_px))
	endian.unchecked_put_u16le(buf[10:12], u16(tc.emoji_count))
	endian.unchecked_put_u32le(buf[12:16], u32(tile_count))
	endian.unchecked_put_u64le(buf[16:24], u64(tc.font_fp.size))
	endian.unchecked_put_u64le(buf[24:32], u64(tc.font_fp.mtime_ns))

	entry_off := TILE_HEADER_SIZE
	pix_byte_off := TILE_HEADER_SIZE + tile_count * TILE_ENTRY_SIZE
	pix_u32_off := u32(0)
	written := 0
	for s, slot_idx in tc.slots {
		if s.source == .None || s.w == 0 || s.h == 0 {
			continue
		}
		if written >= tile_count {
			break
		}
		count := int(s.w) * int(s.h)
		src_pixels: []u32
		if s.source == .Disk {
			if int(s.off) + count > len(tc.disk_pixels) {
				return
			}
			src_pixels = tc.disk_pixels[s.off : int(s.off) + count]
		} else {
			if int(s.off) + count > len(tc.session_pixels) {
				return
			}
			src_pixels = tc.session_pixels[s.off : int(s.off) + count]
		}

		endian.unchecked_put_u16le(buf[entry_off : entry_off + 2], u16(slot_idx))
		endian.unchecked_put_u16le(buf[entry_off + 2 : entry_off + 4], s.w)
		endian.unchecked_put_u16le(buf[entry_off + 4 : entry_off + 6], s.h)
		endian.unchecked_put_u16le(buf[entry_off + 6 : entry_off + 8], 0)
		endian.unchecked_put_u32le(buf[entry_off + 8 : entry_off + 12], pix_u32_off)
		entry_off += TILE_ENTRY_SIZE

		byte_len := count * size_of(u32)
		mem.copy(raw_data(buf[pix_byte_off:]), raw_data(src_pixels), byte_len)
		pix_byte_off += byte_len
		pix_u32_off += u32(count)
		written += 1
	}

	tmp_path, t_err := strings.concatenate({cache_path, ".tmp"}, context.temp_allocator)
	if t_err != nil {
		return
	}
	if os.write_entire_file(tmp_path, buf) != nil {
		_ = os.remove(tmp_path)
		return
	}
	if os.rename(tmp_path, cache_path) != nil {
		_ = os.remove(tmp_path)
		return
	}
	tc.dirty = false
}

@(private)
load_disk_tile_cache :: proc(tc: ^Tile_Cache, cache_path: string) {
	cpath, c_err := strings.clone_to_cstring(cache_path, context.temp_allocator)
	if c_err != nil {
		return
	}
	fd, o_err := linux.open(cpath, {.CLOEXEC})
	if o_err != nil {
		return
	}
	defer _ = linux.close(fd)

	st: linux.Stat
	if linux.fstat(fd, &st) != nil || st.size < TILE_HEADER_SIZE {
		return
	}
	ptr, m_err := linux.mmap(0, st.size, {.READ}, {.PRIVATE}, fd, 0)
	if m_err != nil || ptr == nil {
		return
	}
	data := ([^]u8)(ptr)[:st.size]

	if !parse_and_bind_disk_cache(tc, data) {
		_ = linux.munmap(ptr, st.size)
		return
	}
	tc.disk_map = data
}

@(private, require_results)
parse_and_bind_disk_cache :: proc(tc: ^Tile_Cache, data: []u8) -> bool {
	if len(data) < TILE_HEADER_SIZE {
		return false
	}
	if string(data[0:4]) != TILE_CACHE_MAGIC {
		return false
	}
	version := endian.unchecked_get_u16le(data[4:6])
	emoji_px := endian.unchecked_get_u16le(data[6:8])
	tab_px := endian.unchecked_get_u16le(data[8:10])
	rec_count := endian.unchecked_get_u16le(data[10:12])
	tile_count := endian.unchecked_get_u32le(data[12:16])
	font_size := i64(endian.unchecked_get_u64le(data[16:24]))
	font_mtime := i64(endian.unchecked_get_u64le(data[24:32]))

	if version != TILE_CACHE_VERSION ||
	   i32(emoji_px) != tc.emoji_px ||
	   i32(tab_px) != tc.tab_px ||
	   int(rec_count) != tc.emoji_count ||
	   font_size != tc.font_fp.size ||
	   font_mtime != tc.font_fp.mtime_ns ||
	   tile_count > MAX_CACHED_TILES {
		return false
	}

	entries_bytes := int(tile_count) * TILE_ENTRY_SIZE
	pix_byte_off := TILE_HEADER_SIZE + entries_bytes
	if pix_byte_off > len(data) {
		return false
	}
	pix_bytes := len(data) - pix_byte_off
	if pix_bytes % size_of(u32) != 0 {
		return false
	}
	pix_count := pix_bytes / size_of(u32)
	disk_pixels: []u32
	if pix_count > 0 {
		disk_pixels = ([^]u32)(raw_data(data[pix_byte_off:]))[:pix_count]
	}

	off := TILE_HEADER_SIZE
	for _ in 0 ..< int(tile_count) {
		slot_idx := int(endian.unchecked_get_u16le(data[off : off + 2]))
		w := endian.unchecked_get_u16le(data[off + 2 : off + 4])
		h := endian.unchecked_get_u16le(data[off + 4 : off + 6])
		pix_off := endian.unchecked_get_u32le(data[off + 8 : off + 12])
		off += TILE_ENTRY_SIZE

		if slot_idx < 0 || slot_idx >= len(tc.slots) || w == 0 || h == 0 {
			return false
		}
		if u64(pix_off) + u64(w) * u64(h) > u64(pix_count) {
			return false
		}
	}

	off = TILE_HEADER_SIZE
	for _ in 0 ..< int(tile_count) {
		slot_idx := int(endian.unchecked_get_u16le(data[off : off + 2]))
		w := endian.unchecked_get_u16le(data[off + 2 : off + 4])
		h := endian.unchecked_get_u16le(data[off + 4 : off + 6])
		pix_off := endian.unchecked_get_u32le(data[off + 8 : off + 12])
		off += TILE_ENTRY_SIZE

		tc.slots[slot_idx] = Tile_Slot{
			off    = pix_off,
			w      = w,
			h      = h,
			source = .Disk,
		}
	}
	tc.disk_pixels = disk_pixels
	tc.cached_count = int(tile_count)
	return true
}
