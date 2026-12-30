package usage

import "core:encoding/endian"
import "core:mem"
import "core:os"
import "core:strings"

USAGE_MAGIC   :: "OMJU"
USAGE_VERSION :: u16(1)
HEADER_SIZE   :: 4 + 2 + 4
ENTRY_SIZE    :: 2 + 4 + 8

// Usage_Entry stores selection count and last-used Unix timestamp for one emoji index.
Usage_Entry :: struct {
	index:     u16,
	count:     u32,
	last_used: i64,
}

// Store holds emoji usage entries in a flat array; its zero value is valid and empty.
Store :: struct {
	entries:   [dynamic]Usage_Entry,
	allocator: mem.Allocator,
}

// Usage_Error reports format errors encountered while decoding a usage file.
Usage_Error :: enum u8 {
	None,
	Invalid_Format,
	Unsupported_Version,
}

// Error is the union of usage decoding, OS, and allocation errors.
Error :: union #shared_nil {
	Usage_Error,
	os.Error,
	mem.Allocator_Error,
}

// destroy frees the store's backing array and resets it to the zero state.
destroy :: proc(s: ^Store) {
	if s.entries != nil {
		delete(s.entries)
	}
	s^ = {}
}

// load reads a binary usage file into s; a missing file yields nil and an empty store.
@(require_results)
load :: proc(s: ^Store, path: string, allocator := context.allocator) -> Error {
	destroy(s)
	s.allocator = allocator

	data, read_err := os.read_entire_file(path, allocator)
	if read_err != nil {
		if read_err == .Not_Exist {
			return nil
		}
		return read_err
	}
	defer delete(data, allocator)

	if len(data) < HEADER_SIZE {
		return Usage_Error.Invalid_Format
	}
	if string(data[0:4]) != USAGE_MAGIC {
		return Usage_Error.Invalid_Format
	}
	version, v_ok := endian.get_u16(data[4:6], .Little)
	if !v_ok {
		return Usage_Error.Invalid_Format
	}
	if version != USAGE_VERSION {
		return Usage_Error.Unsupported_Version
	}
	count, c_ok := endian.get_u32(data[6:10], .Little)
	if !c_ok {
		return Usage_Error.Invalid_Format
	}

	payload_len := len(data) - HEADER_SIZE
	if payload_len % ENTRY_SIZE != 0 || u64(count) != u64(payload_len / ENTRY_SIZE) {
		return Usage_Error.Invalid_Format
	}
	if count == 0 {
		return nil
	}

	entries, alloc_err := make([dynamic]Usage_Entry, 0, int(count), allocator)
	if alloc_err != nil {
		return alloc_err
	}
	s.entries = entries

	off := HEADER_SIZE
	for _ in 0 ..< int(count) {
		idx := endian.unchecked_get_u16le(data[off : off + 2])
		cnt := endian.unchecked_get_u32le(data[off + 2 : off + 6])
		last := i64(endian.unchecked_get_u64le(data[off + 6 : off + 14]))
		append(&s.entries, Usage_Entry{index = idx, count = cnt, last_used = last})
		off += ENTRY_SIZE
	}
	return nil
}

// save_atomic creates parent dirs, writes <path>.tmp, and renames it over path.
@(require_results)
save_atomic :: proc(s: ^Store, path: string) -> Error {
	parent := os.dir(path)
	if parent != "" && parent != "." {
		if err := os.make_directory_all(parent); err != nil && err != .Exist {
			return err
		}
	}

	alloc := s.allocator
	if alloc.procedure == nil {
		alloc = context.allocator
	}

	total_size := HEADER_SIZE + len(s.entries) * ENTRY_SIZE
	buf, buf_err := make([]byte, total_size, alloc)
	if buf_err != nil {
		return buf_err
	}
	defer delete(buf, alloc)

	copy(buf[0:4], USAGE_MAGIC)
	endian.unchecked_put_u16le(buf[4:6], USAGE_VERSION)
	endian.unchecked_put_u32le(buf[6:10], u32(len(s.entries)))

	off := HEADER_SIZE
	for e in s.entries {
		endian.unchecked_put_u16le(buf[off : off + 2], e.index)
		endian.unchecked_put_u32le(buf[off + 2 : off + 6], e.count)
		endian.unchecked_put_u64le(buf[off + 6 : off + 14], u64(e.last_used))
		off += ENTRY_SIZE
	}

	tmp_path, tmp_err := strings.concatenate({path, ".tmp"}, alloc)
	if tmp_err != nil {
		return tmp_err
	}
	defer delete(tmp_path, alloc)

	if err := os.write_entire_file(tmp_path, buf); err != nil {
		_ = os.remove(tmp_path)
		return err
	}
	if err := os.rename(tmp_path, path); err != nil {
		_ = os.remove(tmp_path)
		return err
	}
	return nil
}

// record increments an existing entry's count or appends a new entry for emoji_index.
record :: proc(s: ^Store, emoji_index: u16, now_unix: i64, allocator := context.allocator) {
	for &e in s.entries {
		if e.index == emoji_index {
			if e.count < max(u32) {
				e.count += 1
			}
			e.last_used = now_unix
			return
		}
	}
	if s.entries.allocator.procedure == nil {
		alloc := s.allocator
		if alloc.procedure == nil {
			alloc = allocator
		}
		s.allocator = alloc
		s.entries = make([dynamic]Usage_Entry, 0, 8, alloc)
	}
	append(&s.entries, Usage_Entry{index = emoji_index, count = 1, last_used = now_unix})
}

// count_of returns the recorded selection count for emoji_index, or 0 if absent.
count_of :: proc(s: ^Store, emoji_index: u16) -> u32 {
	for e in s.entries {
		if e.index == emoji_index {
			return e.count
		}
	}
	return 0
}

// fill_counts writes e.count into counts[e.index] for every bounds-valid entry.
fill_counts :: proc(s: ^Store, counts: []u32) {
	for e in s.entries {
		idx := int(e.index)
		if idx < len(counts) {
			counts[idx] = e.count
		}
	}
}

// merge_with_mapper remaps entry indices through map_index and merges duplicates in-place.
merge_with_mapper :: proc(s: ^Store, map_index: proc(u16) -> u16) {
	if map_index == nil || len(s.entries) == 0 {
		return
	}
	out := 0
	for i in 0 ..< len(s.entries) {
		e := s.entries[i]
		e.index = map_index(e.index)
		merged := false
		for j in 0 ..< out {
			if s.entries[j].index == e.index {
				sum := u64(s.entries[j].count) + u64(e.count)
				s.entries[j].count = u32(min(sum, u64(max(u32))))
				s.entries[j].last_used = max(s.entries[j].last_used, e.last_used)
				merged = true
				break
			}
		}
		if !merged {
			s.entries[out] = e
			out += 1
		}
	}
	resize(&s.entries, out)
}

// top_frequent fills out with emoji indices sorted by count desc, then last_used desc.
top_frequent :: proc(s: ^Store, out: []u16) -> int {
	written := 0
	has_prev := false
	prev: Usage_Entry
	prev_pos := 0

	for written < len(out) {
		found := false
		best: Usage_Entry
		best_pos := 0
		for e, i in s.entries {
			if has_prev && !is_after(e, i, prev, prev_pos) {
				continue
			}
			if !found || is_after(best, best_pos, e, i) {
				best = e
				best_pos = i
				found = true
			}
		}
		if !found {
			break
		}
		out[written] = best.index
		prev = best
		prev_pos = best_pos
		has_prev = true
		written += 1
	}
	return written
}

// default_usage_path returns $XDG_STATE_HOME/omoji/usage or $HOME/.local/state/omoji/usage.
@(require_results)
default_usage_path :: proc(allocator := context.allocator) -> (string, bool) {
	return xdg_path("XDG_STATE_HOME", ".local/state", "usage", allocator)
}

@(private)
is_after :: proc(candidate: Usage_Entry, cand_pos: int, ref: Usage_Entry, ref_pos: int) -> bool {
	if candidate.count != ref.count {
		return candidate.count < ref.count
	}
	if candidate.last_used != ref.last_used {
		return candidate.last_used < ref.last_used
	}
	return cand_pos > ref_pos
}

@(private)
xdg_path :: proc(
	env_key: string,
	home_subpath: string,
	filename: string,
	allocator := context.allocator,
) -> (string, bool) {
	buf: [1024]u8
	if base, err := os.lookup_env(buf[:], env_key); err == nil && base != "" {
		joined, j_err := os.join_path({base, "omoji", filename}, allocator)
		return joined, j_err == nil
	}
	if home, err := os.lookup_env(buf[:], "HOME"); err == nil && home != "" {
		joined, j_err := os.join_path({home, home_subpath, "omoji", filename}, allocator)
		return joined, j_err == nil
	}
	return "", false
}
