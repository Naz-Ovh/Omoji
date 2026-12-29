package trace

import "core:os"
import "core:strconv"
import "core:time"

MAX_MARKS :: 32

// Mark records one labeled timestamp offset from tracer start in nanoseconds.
Mark :: struct {
	label: string,
	ns:    i64,
}

// Tracer collects monotonic phase timings when enabled; its zero value is valid and disabled.
Tracer :: struct {
	enabled:  bool,
	start_ns: i64,
	count:    int,
	marks:    [MAX_MARKS]Mark,
}

// init enables tracing when OMOJI_TRACE is "1" and captures the monotonic start tick.
init :: proc(t: ^Tracer) {
	val, found := os.lookup_env("OMOJI_TRACE", context.temp_allocator)
	init_enabled(t, found && val == "1")
}

// init_enabled resets the tracer and sets whether marks are recorded.
init_enabled :: proc(t: ^Tracer, enabled: bool) {
	t^ = {}
	t.enabled = enabled
	if enabled {
		t.start_ns = time.tick_now()._nsec
	}
}

// mark records elapsed nanoseconds since start under label when enabled and space remains.
mark :: proc(t: ^Tracer, label: string) {
	if !t.enabled || t.count >= MAX_MARKS {
		return
	}
	now := time.tick_now()._nsec
	t.marks[t.count] = Mark{
		label = label,
		ns    = now - t.start_ns,
	}
	t.count += 1
}

// dump prints per-step delta and cumulative milliseconds to stderr when enabled.
dump :: proc(t: ^Tracer) {
	if !t.enabled {
		return
	}
	prev_ns: i64 = 0
	buf: [160]u8
	num_buf: [24]u8
	for i in 0 ..< t.count {
		m := t.marks[i]
		delta_ns := max(m.ns - prev_ns, 0)
		total_ns := max(m.ns, 0)
		d_ms, d_us := split_ms(delta_ns)
		t_ms, t_us := split_ms(total_ns)
		n := 0
		n = append_bytes(buf[:], n, "omoji trace: ")
		n = append_bytes(buf[:], n, m.label)
		for pad := len(m.label); pad < 20; pad += 1 {
			n = append_byte(buf[:], n, ' ')
		}
		n = append_bytes(buf[:], n, " +")
		n = append_bytes(buf[:], n, strconv.write_int(num_buf[:], d_ms, 10))
		n = append_byte(buf[:], n, '.')
		n = append_pad3(buf[:], n, d_us)
		n = append_bytes(buf[:], n, " ms (")
		n = append_bytes(buf[:], n, strconv.write_int(num_buf[:], t_ms, 10))
		n = append_byte(buf[:], n, '.')
		n = append_pad3(buf[:], n, t_us)
		n = append_bytes(buf[:], n, " ms)\n")
		_, _ = os.write(os.stderr, buf[:n])
		prev_ns = m.ns
	}
}

@(private)
append_byte :: proc(dst: []u8, pos: int, b: u8) -> int {
	if pos >= len(dst) {
		return pos
	}
	dst[pos] = b
	return pos + 1
}

@(private)
append_bytes :: proc(dst: []u8, pos: int, s: string) -> int {
	n := min(len(s), len(dst) - pos)
	if n <= 0 {
		return pos
	}
	copy(dst[pos:], s[:n])
	return pos + n
}

@(private)
append_pad3 :: proc(dst: []u8, pos: int, v: i64) -> int {
	p := append_byte(dst, pos, u8('0' + (v / 100) % 10))
	p = append_byte(dst, p, u8('0' + (v / 10) % 10))
	return append_byte(dst, p, u8('0' + v % 10))
}

@(private)
split_ms :: proc(ns: i64) -> (ms: i64, us: i64) {
	if ns <= 0 {
		return 0, 0
	}
	return ns / 1_000_000, (ns % 1_000_000) / 1_000
}
