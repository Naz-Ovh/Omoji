package trace

import "core:os"
import "core:testing"

@(test)
test_zero_value_disabled :: proc(t: ^testing.T) {
	tr: Tracer
	testing.expect(t, !tr.enabled, "zero value tracer must be disabled")
	mark(&tr, "ignored")
	testing.expect_value(t, tr.count, 0)
	dump(&tr)
}

@(test)
test_init_enabled_records_monotonic_marks :: proc(t: ^testing.T) {
	tr: Tracer
	init_enabled(&tr, false)
	mark(&tr, "skip")
	testing.expect_value(t, tr.count, 0)

	init_enabled(&tr, true)
	testing.expect(t, tr.enabled, "tracer should be enabled")
	mark(&tr, "first")
	mark(&tr, "second")
	mark(&tr, "third")
	testing.expect_value(t, tr.count, 3)
	testing.expect_value(t, tr.marks[0].label, "first")
	testing.expect_value(t, tr.marks[1].label, "second")
	testing.expect_value(t, tr.marks[2].label, "third")
	testing.expect(t, tr.marks[0].ns >= 0, "first mark must be non-negative")
	testing.expect(t, tr.marks[1].ns >= tr.marks[0].ns, "marks must be monotonic")
	testing.expect(t, tr.marks[2].ns >= tr.marks[1].ns, "marks must be monotonic")
	dump(&tr)
}

@(test)
test_max_marks_cap :: proc(t: ^testing.T) {
	tr: Tracer
	init_enabled(&tr, true)
	for _ in 0 ..< MAX_MARKS + 10 {
		mark(&tr, "step")
	}
	testing.expect_value(t, tr.count, MAX_MARKS)
}

@(test)
test_init_reads_env :: proc(t: ^testing.T) {
	orig, had_orig := os.lookup_env("OMOJI_TRACE", context.allocator)
	defer {
		if had_orig {
			_ = os.set_env("OMOJI_TRACE", orig)
			delete(orig)
		} else {
			_ = os.unset_env("OMOJI_TRACE")
		}
	}

	_ = os.unset_env("OMOJI_TRACE")
	tr: Tracer
	init(&tr)
	testing.expect(t, !tr.enabled, "unset OMOJI_TRACE must disable")

	_ = os.set_env("OMOJI_TRACE", "0")
	init(&tr)
	testing.expect(t, !tr.enabled, "OMOJI_TRACE=0 must disable")

	_ = os.set_env("OMOJI_TRACE", "1")
	init(&tr)
	testing.expect(t, tr.enabled, "OMOJI_TRACE=1 must enable")
	free_all(context.temp_allocator)
}
