package emoji

import "core:testing"
import "core:unicode/utf8"

@(test)
test_table_sanity :: proc(t: ^testing.T) {
	total := count()
	testing.expect(t, total > 3000, "expected > 3000 total emoji records")

	base_count := 0
	with_kw := 0
	for i in 0 ..< total {
		idx := u16(i)
		s := seq(idx)
		testing.expect(t, len(s) > 0, "empty emoji sequence")
		testing.expect(t, utf8.valid_string(s), "invalid UTF-8 emoji sequence")
		testing.expect(t, len(name(idx)) > 0, "empty emoji name")
		if is_base(idx) {
			base_count += 1
		}
		if len(keywords(idx)) > 0 {
			with_kw += 1
		}
	}
	testing.expect(t, base_count > 1500, "expected > 1500 base emojis")
	testing.expect(t, with_kw > 1500, "expected > 1500 emojis with CLDR keywords")

	names := GROUP_NAMES
	icons := GROUP_ICONS
	for g in Group {
		testing.expect(t, len(names[g]) > 0, "empty group name")
		testing.expect(t, len(icons[g]) > 0, "empty group icon")
		testing.expect(t, utf8.valid_string(icons[g]), "invalid UTF-8 group icon")
	}
}

@(test)
test_search_empty_and_ranking :: proc(t: ^testing.T) {
	out: [64]u16
	testing.expect_value(t, search("", nil, nil, 0, out[:]), 0)
	testing.expect_value(t, search("   \t ", nil, nil, 0, out[:]), 0)

	// Whole word ("cat") must rank ahead of word prefix ("catapult"/"caterpillar") or substring.
	n := search("cat", nil, nil, 0, out[:])
	testing.expect(t, n > 0, "expected results for 'cat'")
	first := out[0]
	testing.expect(t, is_base(first), "search must return base emojis when default_tone == 0")
	// Verify the top hit contains "cat" as a whole word in name or keywords.
	first_name := name(first)
	first_kw := keywords(first)
	testing.expect(t, contains_word(first_name, "cat") || contains_word(first_kw, "cat"))

	// Prefix match ("grinn") finds grinning face.
	n = search("grinn", nil, nil, 0, out[:])
	testing.expect(t, n > 0, "expected results for 'grinn'")
	testing.expect_value(t, seq(out[0]), "😀")

	// Multi-word AND matching (order-independent, case-insensitive).
	n = search("TEARS JOY", nil, nil, 0, out[:])
	testing.expect(t, n > 0, "expected results for 'TEARS JOY'")
	found_joy := false
	for i in 0 ..< n {
		if seq(out[i]) == "😂" {
			found_joy = true
			break
		}
	}
	testing.expect(t, found_joy, "expected 😂 for 'TEARS JOY'")
}

@(test)
test_search_usage_tiebreak :: proc(t: ^testing.T) {
	out: [16]u16
	n := search("grinning face", nil, nil, 0, out[:])
	testing.expect(t, n >= 2, "expected at least 2 grinning face results")
	second := out[1]

	usage := make([]u32, count())
	defer delete(usage)
	usage[second] = 100

	n2 := search("grinning face", usage, nil, 0, out[:])
	testing.expect(t, n2 >= 2)
	testing.expect_value(t, out[0], second)
}

@(test)
test_skin_tone_variants :: proc(t: ^testing.T) {
	wave_idx, ok := find_seq("👋")
	testing.expect(t, ok, "expected waving hand in table")
	testing.expect(t, has_skin_tones(wave_idx), "waving hand should have skin tones")

	variants: [6]u16
	n := tone_variants(wave_idx, &variants)
	testing.expect_value(t, n, 6)
	testing.expect_value(t, variants[0], wave_idx)
	testing.expect_value(t, seq(variants[1]), "👋🏻")
	testing.expect_value(t, seq(variants[5]), "👋🏿")

	// Calling tone_variants on a variant resolves back to the base.
	variants2: [6]u16
	n2 := tone_variants(variants[3], &variants2)
	testing.expect_value(t, n2, 6)
	testing.expect_value(t, variants2[0], wave_idx)

	testing.expect_value(t, apply_tone(wave_idx, 0), wave_idx)
	testing.expect_value(t, apply_tone(wave_idx, 2), variants[2])

	// Base emoji with VS16 whose toned variants drop VS16.
	splayed_idx, ok_splayed := find_seq("🖐️")
	testing.expect(t, ok_splayed, "expected hand with fingers splayed in table")
	testing.expect(t, has_skin_tones(splayed_idx), "splayed hand should resolve VS16 skin tones")
	testing.expect_value(t, seq(apply_tone(splayed_idx, 1)), "🖐🏻")

	// Emoji without skin tones returns itself.
	smile_idx, ok_smile := find_seq("😀")
	testing.expect(t, ok_smile)
	testing.expect(t, !has_skin_tones(smile_idx))
	testing.expect_value(t, apply_tone(smile_idx, 3), smile_idx)
}

@(test)
test_filter_group_and_coverage_mask :: proc(t: ^testing.T) {
	out: [512]u16
	n := filter_group(.Smileys, nil, nil, 0, out[:])
	testing.expect(t, n > 50, "expected > 50 smileys")
	for i in 0 ..< n {
		testing.expect_value(t, group_of(out[i]), Group.Smileys)
		testing.expect(t, is_base(out[i]))
	}

	wave_idx, ok := find_seq("👋")
	testing.expect(t, ok)
	smile_idx, ok2 := find_seq("😀")
	testing.expect(t, ok2)

	mask := make([]bool, count())
	defer delete(mask)
	build_coverage_mask(nil, mask)
	for v in mask {
		testing.expect(t, v, "nil engine should default coverage mask to true")
	}

	// Hide wave_idx and verify .Frequent skips it while applying default_tone where visible.
	mask[wave_idx] = false
	freq := [?]u16{wave_idx, smile_idx, u16(count() + 10)}
	fn := filter_group(.Frequent, freq[:], mask, 3, out[:])
	testing.expect_value(t, fn, 1)
	testing.expect_value(t, out[0], smile_idx)
}

@(private = "file")
find_seq :: proc(target: string) -> (u16, bool) {
	for i in 0 ..< count() {
		if seq(u16(i)) == target {
			return u16(i), true
		}
	}
	return 0, false
}

@(private = "file")
contains_word :: proc(haystack, word: string) -> bool {
	if len(word) == 0 || len(word) > len(haystack) {
		return false
	}
	for i := 0; i <= len(haystack) - len(word); i += 1 {
		if haystack[i : i + len(word)] != word {
			continue
		}
		left := i == 0 || !is_word_char(haystack[i - 1])
		right := i + len(word) == len(haystack) || !is_word_char(haystack[i + len(word)])
		if left && right {
			return true
		}
	}
	return false
}

@(private = "file")
is_word_char :: proc(b: u8) -> bool {
	return (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9')
}
