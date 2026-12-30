package emoji

import "core:c"
import "core:unicode/utf8"
import "onaz:gfx/text"

// Group identifies an emoji picker category tab.
Group :: enum u8 {
	Frequent,
	Smileys,
	People,
	Animals,
	Food,
	Travel,
	Activities,
	Objects,
	Symbols,
	Flags,
}

GROUP_COUNT :: len(Group)

GROUP_NAMES :: [Group]string{
	.Frequent   = "Frequent",
	.Smileys    = "Smileys",
	.People     = "People",
	.Animals    = "Animals",
	.Food       = "Food",
	.Travel     = "Travel",
	.Activities = "Activities",
	.Objects    = "Objects",
	.Symbols    = "Symbols",
	.Flags      = "Flags",
}

GROUP_ICONS :: [Group]string{
	.Frequent   = "🕒",
	.Smileys    = "😀",
	.People     = "👋",
	.Animals    = "🐻",
	.Food       = "🍔",
	.Travel     = "✈️",
	.Activities = "⚽",
	.Objects    = "💡",
	.Symbols    = "❤️",
	.Flags      = "🏁",
}

// Record stores compact offsets into SEQ_BLOB and TEXT_BLOB plus variant metadata.
Record :: struct {
	seq_off:    u32,
	name_off:   u32,
	kw_off:     u32,
	kw_len:     u16,
	base_idx:   i16,
	seq_len:    u8,
	name_len:   u8,
	group:      Group,
	tone:       u8,
	is_variant: bool,
}

// count returns the total number of generated emoji records.
count :: proc() -> int {
	return len(RECORDS)
}

// seq returns the UTF-8 sequence for record idx.
seq :: proc(idx: u16) -> string {
	r := RECORDS[idx]
	blob := SEQ_BLOB
	return blob[r.seq_off : r.seq_off + u32(r.seq_len)]
}

// name returns the lowercased CLDR short name for record idx.
name :: proc(idx: u16) -> string {
	r := RECORDS[idx]
	blob := TEXT_BLOB
	return blob[r.name_off : r.name_off + u32(r.name_len)]
}

// keywords returns the lowercased space-separated CLDR keywords for record idx.
keywords :: proc(idx: u16) -> string {
	r := RECORDS[idx]
	if r.kw_len == 0 {
		return ""
	}
	blob := TEXT_BLOB
	return blob[r.kw_off : r.kw_off + u32(r.kw_len)]
}

// group_of returns the category group for record idx.
group_of :: proc(idx: u16) -> Group {
	return RECORDS[idx].group
}

// is_base reports whether record idx is a base emoji rather than a skin-tone variant.
is_base :: proc(idx: u16) -> bool {
	return !RECORDS[idx].is_variant
}

// base_index returns the base record index for a toned variant, or idx unchanged.
base_index :: proc(idx: u16) -> u16 {
	if int(idx) < len(RECORDS) && RECORDS[idx].is_variant && RECORDS[idx].base_idx >= 0 {
		return u16(RECORDS[idx].base_idx)
	}
	return idx
}

// find_by_seq resolves a UTF-8 emoji sequence to its record index, ignoring VS16 differences.
find_by_seq :: proc(target: string) -> (u16, bool) {
	if len(target) == 0 {
		return 0, false
	}
	for _, i in RECORDS {
		if seq(u16(i)) == target {
			return u16(i), true
		}
	}
	tbuf: [64]u8
	tlen := strip_vs16(target, &tbuf)
	if tlen == 0 {
		return 0, false
	}
	tnorm := string(tbuf[:tlen])
	rbuf: [64]u8
	for _, i in RECORDS {
		rlen := strip_vs16(seq(u16(i)), &rbuf)
		if rlen == tlen && string(rbuf[:rlen]) == tnorm {
			return u16(i), true
		}
	}
	return 0, false
}

@(private = "file")
strip_vs16 :: proc(s: string, out: ^[64]u8) -> int {
	n := 0
	i := 0
	for i < len(s) {
		// U+FE0F in UTF-8 is EF B8 8F.
		if i + 2 < len(s) && s[i] == 0xEF && s[i + 1] == 0xB8 && s[i + 2] == 0x8F {
			i += 3
			continue
		}
		if n >= len(out^) {
			return 0
		}
		out[n] = s[i]
		n += 1
		i += 1
	}
	return n
}

// has_skin_tones reports whether base record idx has at least one single-tone variant.
has_skin_tones :: proc(idx: u16) -> bool {
	if int(idx) >= len(RECORDS) || RECORDS[idx].is_variant {
		return false
	}
	target := i16(idx)
	for r in RECORDS {
		if r.is_variant && r.base_idx == target && r.tone >= 1 && r.tone <= 5 {
			return true
		}
	}
	return false
}

// tone_variants fills out[0] with the base index and out[1..5] with light..dark variants.
tone_variants :: proc(base_idx: u16, out: ^[6]u16) -> int {
	out^ = {}
	if int(base_idx) >= len(RECORDS) {
		return 0
	}
	base := base_idx
	if RECORDS[base].is_variant {
		if RECORDS[base].base_idx < 0 {
			out[0] = base_idx
			return 1
		}
		base = u16(RECORDS[base].base_idx)
	}
	out[0] = base
	populated := 1
	target := i16(base)
	for r, i in RECORDS {
		if r.is_variant && r.base_idx == target && r.tone >= 1 && r.tone <= 5 {
			slot := int(r.tone)
			if out[slot] == 0 {
				out[slot] = u16(i)
				populated += 1
			}
		}
	}
	return populated
}

// apply_tone returns the toned variant matching tone (1..5) when available, else base_idx.
apply_tone :: proc(base_idx: u16, tone: u8) -> u16 {
	if tone < 1 || tone > 5 || int(base_idx) >= len(RECORDS) {
		return base_idx
	}
	base := base_idx
	if RECORDS[base].is_variant {
		if RECORDS[base].base_idx < 0 {
			return base_idx
		}
		base = u16(RECORDS[base].base_idx)
	}
	target := i16(base)
	for r, i in RECORDS {
		if r.is_variant && r.base_idx == target && r.tone == tone {
			return u16(i)
		}
	}
	return base_idx
}

// filter_group writes visible base emojis for group (or frequent) into out with default_tone applied.
filter_group :: proc(
	group: Group,
	frequent: []u16,
	visible_mask: []bool,
	default_tone: u8,
	out: []u16,
) -> int {
	if len(out) == 0 {
		return 0
	}
	n := 0
	if group == .Frequent {
		for idx in frequent {
			if n >= len(out) {
				break
			}
			if int(idx) >= len(RECORDS) || !is_visible(idx, visible_mask) {
				continue
			}
			chosen := idx
			if !RECORDS[idx].is_variant {
				toned := apply_tone(idx, default_tone)
				if is_visible(toned, visible_mask) {
					chosen = toned
				}
			}
			out[n] = chosen
			n += 1
		}
		return n
	}

	for r, i in RECORDS {
		if n >= len(out) {
			break
		}
		if r.is_variant || r.group != group {
			continue
		}
		idx := u16(i)
		if !is_visible(idx, visible_mask) {
			continue
		}
		toned := apply_tone(idx, default_tone)
		out[n] = toned if is_visible(toned, visible_mask) else idx
		n += 1
	}
	return n
}

// build_coverage_mask marks each emoji visible when the loaded emoji font covers its first non-VS16 rune.
build_coverage_mask :: proc(eng: ^text.Engine, mask: []bool) {
	n := min(len(mask), len(RECORDS))
	charset: rawptr
	has_char: proc "c" (_: rawptr, _: u32) -> c.int
	if eng != nil && eng.loaded && eng.fc.FcCharSetHasChar != nil {
		has_char = eng.fc.FcCharSetHasChar
		for &font in eng.fonts {
			if font.emoji && font.charset != nil {
				charset = font.charset
				break
			}
		}
	}
	if charset == nil || has_char == nil {
		for i in 0 ..< n {
			mask[i] = true
		}
		return
	}
	for i in 0 ..< n {
		r := first_non_vs16_rune(seq(u16(i)))
		mask[i] = r != 0 && has_char(charset, u32(r)) != 0
	}
}

@(private = "file")
is_visible :: proc(idx: u16, visible_mask: []bool) -> bool {
	if len(visible_mask) == 0 {
		return true
	}
	return int(idx) < len(visible_mask) && visible_mask[idx]
}

@(private = "file")
first_non_vs16_rune :: proc(s: string) -> rune {
	rest := s
	for len(rest) > 0 {
		r, w := utf8.decode_rune_in_string(rest)
		if w <= 0 {
			return 0
		}
		if r != 0xFE0F {
			return r
		}
		rest = rest[w:]
	}
	return 0
}
