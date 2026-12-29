package main

import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "core:unicode/utf8"

SKIN_TONE_MIN :: rune(0x1F3FB)
SKIN_TONE_MAX :: rune(0x1F3FF)
VS16 :: rune(0xFE0F)

Emoji_Entry :: struct {
	seq:        string,
	novs16:     string,
	stripped:   string,
	name:       string,
	keywords:   string,
	group:      string,
	tone:       u8,
	is_variant: bool,
	base_idx:   i16,
	has_tone:   bool,
	same_tone:  bool,
}

main :: proc() {
	if len(os.args) != 3 {
		fmt.eprintfln("usage: %s <data_dir> <out_file>", os.args[0])
		os.exit(2)
	}
	data_dir := os.args[1]
	out_file := os.args[2]

	emoji_path, cldr_path, find_err := find_data_files(data_dir)
	if find_err != "" {
		fmt.eprintfln("error: %s", find_err)
		os.exit(1)
	}
	defer delete(emoji_path)
	defer delete(cldr_path)

	emoji_bytes, err1 := os.read_entire_file(emoji_path, context.allocator)
	if err1 != nil {
		fmt.eprintfln("error: failed to read %s: %v", emoji_path, err1)
		os.exit(1)
	}
	defer delete(emoji_bytes)

	cldr_bytes, err2 := os.read_entire_file(cldr_path, context.allocator)
	if err2 != nil {
		fmt.eprintfln("error: failed to read %s: %v", cldr_path, err2)
		os.exit(1)
	}
	defer delete(cldr_bytes)

	entries := parse_emoji_test(string(emoji_bytes))
	defer free_entries(&entries)

	single_tone_count, multi_tone_count, unmatched_tone_count := resolve_variants(entries[:])

	kw_map := parse_cldr_annotations(string(cldr_bytes))
	defer free_kw_map(&kw_map)

	kw_matched := attach_keywords(entries[:], kw_map)

	content := generate_odin(entries[:])
	defer delete(content)

	if werr := os.write_entire_file(out_file, content); werr != nil {
		fmt.eprintfln("error: failed to write %s: %v", out_file, werr)
		os.exit(1)
	}

	base_count := 0
	variant_count := 0
	for e in entries {
		if e.is_variant {
			variant_count += 1
		} else {
			base_count += 1
		}
	}
	fmt.printfln(
		"generated %s: total=%d base=%d variants=%d (single_tone=%d multi_tone=%d unmatched_tone=%d) keywords=%d/%d",
		out_file,
		len(entries),
		base_count,
		variant_count,
		single_tone_count,
		multi_tone_count,
		unmatched_tone_count,
		kw_matched,
		len(entries),
	)
}

@(require_results)
find_data_files :: proc(data_dir: string) -> (emoji_path, cldr_path: string, err_msg: string) {
	infos, err := os.read_directory_by_path(data_dir, -1, context.allocator)
	if err != nil {
		return "", "", "failed to read data directory"
	}
	defer os.file_info_slice_delete(infos, context.allocator)

	for info in infos {
		if info.type == .Directory {
			continue
		}
		if strings.has_prefix(info.name, "emoji-test-") && strings.has_suffix(info.name, ".txt") {
			if emoji_path != "" {
				delete(emoji_path)
			}
			emoji_path = os.join_path({data_dir, info.name}, context.allocator) or_else ""
		} else if strings.has_prefix(info.name, "cldr-annotations-") && strings.has_suffix(info.name, ".xml") {
			if cldr_path != "" {
				delete(cldr_path)
			}
			cldr_path = os.join_path({data_dir, info.name}, context.allocator) or_else ""
		}
	}
	if emoji_path == "" {
		delete(cldr_path)
		return "", "", "emoji-test-*.txt not found in data directory"
	}
	if cldr_path == "" {
		delete(emoji_path)
		return "", "", "cldr-annotations-*.xml not found in data directory"
	}
	return emoji_path, cldr_path, ""
}

map_group :: proc(name: string) -> (string, bool) {
	switch name {
	case "Smileys & Emotion":
		return "Smileys", true
	case "People & Body":
		return "People", true
	case "Animals & Nature":
		return "Animals", true
	case "Food & Drink":
		return "Food", true
	case "Travel & Places":
		return "Travel", true
	case "Activities":
		return "Activities", true
	case "Objects":
		return "Objects", true
	case "Symbols":
		return "Symbols", true
	case "Flags":
		return "Flags", true
	case "Component":
		return "", false
	case:
		return "", false
	}
}

@(require_results)
parse_emoji_test :: proc(data: string) -> [dynamic]Emoji_Entry {
	entries := make([dynamic]Emoji_Entry, 0, 4096)
	current_group := ""
	in_valid_group := false

	rest := data
	for len(rest) > 0 {
		line := rest
		if nl := strings.index_byte(rest, '\n'); nl >= 0 {
			line = rest[:nl]
			rest = rest[nl + 1:]
		} else {
			rest = ""
		}
		line = strings.trim_right(line, "\r")
		if len(line) == 0 {
			continue
		}
		if strings.has_prefix(line, "# group:") {
			raw := strings.trim_space(line[len("# group:"):])
			current_group, in_valid_group = map_group(raw)
			continue
		}
		if !in_valid_group || line[0] == '#' {
			continue
		}
		semi := strings.index_byte(line, ';')
		if semi < 0 {
			continue
		}
		hash := strings.index_byte(line[semi:], '#')
		if hash < 0 {
			continue
		}
		hash += semi
		status := strings.trim_space(line[semi + 1 : hash])
		if status != "fully-qualified" {
			continue
		}
		cp_part := strings.trim_space(line[:semi])
		seq, novs16, stripped, tone, has_tone, same_tone, ok := parse_codepoints(cp_part)
		if !ok {
			continue
		}
		name := parse_short_name(line[hash + 1:])
		append(&entries, Emoji_Entry{
			seq       = seq,
			novs16    = novs16,
			stripped  = stripped,
			name      = name,
			group     = current_group,
			tone      = tone,
			has_tone  = has_tone,
			same_tone = same_tone,
			base_idx  = -1,
		})
	}
	return entries
}

@(require_results)
parse_codepoints :: proc(
	cp_part: string,
) -> (seq, novs16, stripped: string, tone: u8, has_tone, same_tone, ok: bool) {
	sb_seq := strings.builder_make()
	defer strings.builder_destroy(&sb_seq)
	sb_novs := strings.builder_make()
	defer strings.builder_destroy(&sb_novs)
	sb_strip := strings.builder_make()
	defer strings.builder_destroy(&sb_strip)

	same_tone = true
	first_tone: u8 = 0
	count := 0

	rest := cp_part
	for len(rest) > 0 {
		rest = strings.trim_left_space(rest)
		if len(rest) == 0 {
			break
		}
		sp := strings.index_byte(rest, ' ')
		tok := rest if sp < 0 else rest[:sp]
		rest = "" if sp < 0 else rest[sp + 1:]

		val, parsed := strconv.parse_uint(tok, 16)
		if !parsed {
			return "", "", "", 0, false, false, false
		}
		r := rune(val)
		enc, w := utf8.encode_rune(r)
		bytes := string(enc[:w])
		strings.write_string(&sb_seq, bytes)
		if r != VS16 {
			strings.write_string(&sb_novs, bytes)
		}
		if r >= SKIN_TONE_MIN && r <= SKIN_TONE_MAX {
			t := u8(r - SKIN_TONE_MIN + 1)
			if !has_tone {
				has_tone = true
				first_tone = t
			} else if t != first_tone {
				same_tone = false
			}
		} else if r != VS16 {
			strings.write_string(&sb_strip, bytes)
		}
		count += 1
	}
	if count == 0 {
		return "", "", "", 0, false, false, false
	}
	seq = strings.clone(strings.to_string(sb_seq))
	novs16 = strings.clone(strings.to_string(sb_novs))
	stripped = strings.clone(strings.to_string(sb_strip))
	if has_tone && same_tone {
		tone = first_tone
	}
	return seq, novs16, stripped, tone, has_tone, same_tone, true
}

// parse_short_name strips the leading emoji character and E<ver> token after '#'.
@(require_results)
parse_short_name :: proc(after_hash: string) -> string {
	s := strings.trim_left_space(after_hash)
	if sp := strings.index_byte(s, ' '); sp >= 0 {
		s = strings.trim_left_space(s[sp + 1:])
	}
	if sp := strings.index_byte(s, ' '); sp >= 0 && len(s) > 1 && s[0] == 'E' {
		s = strings.trim_left_space(s[sp + 1:])
	}
	return lowercase_ascii_clone(strings.trim_space(s))
}

resolve_variants :: proc(entries: []Emoji_Entry) -> (single_tone, multi_tone, unmatched: int) {
	base_map := make(map[string]int, len(entries))
	defer delete(base_map)

	for i in 0 ..< len(entries) {
		if !entries[i].has_tone {
			if entries[i].novs16 not_in base_map {
				base_map[entries[i].novs16] = i
			}
		}
	}

	for &e in entries {
		if !e.has_tone {
			continue
		}
		e.is_variant = true
		if !e.same_tone {
			e.tone = 0
			e.base_idx = -1
			multi_tone += 1
			continue
		}
		if bidx, found := base_map[e.stripped]; found {
			e.base_idx = i16(bidx)
			single_tone += 1
		} else {
			e.tone = 0
			e.base_idx = -1
			unmatched += 1
		}
	}
	return
}

@(require_results)
parse_cldr_annotations :: proc(data: string) -> map[string]string {
	kw_map := make(map[string]string, 4096)
	pos := 0
	for {
		rel := strings.index(data[pos:], "<annotation ")
		if rel < 0 {
			break
		}
		tag_start := pos + rel
		gt_rel := strings.index_byte(data[tag_start:], '>')
		if gt_rel < 0 {
			break
		}
		tag_end := tag_start + gt_rel
		attrs := data[tag_start + len("<annotation ") : tag_end]
		close_rel := strings.index(data[tag_end + 1:], "</annotation>")
		if close_rel < 0 {
			break
		}
		body := data[tag_end + 1 : tag_end + 1 + close_rel]
		pos = tag_end + 1 + close_rel + len("</annotation>")

		if strings.contains(attrs, `type="tts"`) || strings.contains(attrs, `type='tts'`) {
			continue
		}
		raw_cp, ok := extract_attr(attrs, "cp")
		if !ok {
			continue
		}
		cp := unescape_xml(raw_cp)
		defer delete(cp)
		if len(cp) == 0 {
			continue
		}
		norm := normalize_keywords(body)
		if len(norm) == 0 {
			delete(norm)
			continue
		}
		if cp not_in kw_map {
			kw_map[strings.clone(cp)] = norm
		} else {
			delete(norm)
		}
	}
	return kw_map
}

extract_attr :: proc(attrs, name: string) -> (string, bool) {
	key_buf := strings.builder_make()
	defer strings.builder_destroy(&key_buf)
	strings.write_string(&key_buf, name)
	strings.write_byte(&key_buf, '=')
	key := strings.to_string(key_buf)

	idx := 0
	for idx < len(attrs) {
		rel := strings.index(attrs[idx:], key)
		if rel < 0 {
			return "", false
		}
		at := idx + rel
		if at > 0 && attrs[at - 1] != ' ' && attrs[at - 1] != '\t' && attrs[at - 1] != '\n' {
			idx = at + len(key)
			continue
		}
		val_start := at + len(key)
		if val_start >= len(attrs) {
			return "", false
		}
		quote := attrs[val_start]
		if quote != '"' && quote != '\'' {
			idx = val_start
			continue
		}
		val_end_rel := strings.index_byte(attrs[val_start + 1:], quote)
		if val_end_rel < 0 {
			return "", false
		}
		return attrs[val_start + 1 : val_start + 1 + val_end_rel], true
	}
	return "", false
}

@(require_results)
unescape_xml :: proc(s: string) -> string {
	sb := strings.builder_make_len_cap(0, len(s))
	i := 0
	for i < len(s) {
		if s[i] == '&' {
			if strings.has_prefix(s[i:], "&amp;") {
				strings.write_byte(&sb, '&')
				i += 5
				continue
			} else if strings.has_prefix(s[i:], "&lt;") {
				strings.write_byte(&sb, '<')
				i += 4
				continue
			} else if strings.has_prefix(s[i:], "&gt;") {
				strings.write_byte(&sb, '>')
				i += 4
				continue
			} else if strings.has_prefix(s[i:], "&quot;") {
				strings.write_byte(&sb, '"')
				i += 6
				continue
			} else if strings.has_prefix(s[i:], "&apos;") {
				strings.write_byte(&sb, '\'')
				i += 6
				continue
			}
		}
		strings.write_byte(&sb, s[i])
		i += 1
	}
	return strings.to_string(sb)
}

@(require_results)
normalize_keywords :: proc(raw: string) -> string {
	unesc := unescape_xml(raw)
	defer delete(unesc)

	sb := strings.builder_make_len_cap(0, len(unesc))
	prev_space := true
	for i in 0 ..< len(unesc) {
		b := unesc[i]
		if b == '|' || b == ' ' || b == '\t' || b == '\n' || b == '\r' {
			if !prev_space {
				strings.write_byte(&sb, ' ')
				prev_space = true
			}
			continue
		}
		if b >= 'A' && b <= 'Z' {
			b += 'a' - 'A'
		}
		strings.write_byte(&sb, b)
		prev_space = false
	}
	res := strings.trim_right(strings.to_string(sb), " ")
	out := strings.clone(res)
	strings.builder_destroy(&sb)
	return out
}

attach_keywords :: proc(entries: []Emoji_Entry, kw_map: map[string]string) -> int {
	matched := 0
	for &e in entries {
		if kw, ok := kw_map[e.seq]; ok {
			e.keywords = kw
			matched += 1
		} else if kw2, ok2 := kw_map[e.novs16]; ok2 {
			e.keywords = kw2
			matched += 1
		}
	}
	return matched
}

@(require_results)
generate_odin :: proc(entries: []Emoji_Entry) -> string {
	seq_blob := strings.builder_make_len_cap(0, len(entries) * 12)
	defer strings.builder_destroy(&seq_blob)
	text_blob := strings.builder_make_len_cap(0, len(entries) * 48)
	defer strings.builder_destroy(&text_blob)

	out := strings.builder_make_len_cap(0, len(entries) * 128 + 4096)
	strings.write_string(&out, "// Code generated by tools/gen_emoji; DO NOT EDIT.\n")
	strings.write_string(&out, "package emoji\n\n")

	recs := strings.builder_make_len_cap(0, len(entries) * 100)
	defer strings.builder_destroy(&recs)

	fmt.sbprintf(&recs, "@(rodata)\nRECORDS := [%d]Record{{\n", len(entries))
	for e in entries {
		seq_off := u32(strings.builder_len(seq_blob))
		strings.write_string(&seq_blob, e.seq)
		assert(len(e.seq) <= 255, "emoji UTF-8 sequence exceeds u8 length")
		seq_len := u8(len(e.seq))

		name_off := u32(strings.builder_len(text_blob))
		strings.write_string(&text_blob, e.name)
		assert(len(e.name) <= 255, "emoji name exceeds u8 length")
		name_len := u8(len(e.name))

		kw_off: u32 = 0
		kw_len: u16 = 0
		if len(e.keywords) > 0 {
			kw_off = u32(strings.builder_len(text_blob))
			strings.write_string(&text_blob, e.keywords)
			assert(len(e.keywords) <= 65535, "emoji keywords exceed u16 length")
			kw_len = u16(len(e.keywords))
		}
		fmt.sbprintf(
			&recs,
			"\t{{%d, %d, %d, %d, %d, %d, %d, .%s, %d, %v}},\n",
			seq_off,
			name_off,
			kw_off,
			kw_len,
			e.base_idx,
			seq_len,
			name_len,
			e.group,
			e.tone,
			e.is_variant,
		)
	}
	strings.write_string(&recs, "}\n")

	strings.write_string(&out, `SEQ_BLOB :: "`)
	write_hex_escaped(&out, strings.to_string(seq_blob))
	strings.write_string(&out, "\"\n\n")

	strings.write_string(&out, `TEXT_BLOB :: "`)
	write_odin_escaped(&out, strings.to_string(text_blob))
	strings.write_string(&out, "\"\n\n")

	strings.write_string(&out, strings.to_string(recs))
	return strings.to_string(out)
}

write_hex_escaped :: proc(sb: ^strings.Builder, s: string) {
	hex := "0123456789abcdef"
	for i in 0 ..< len(s) {
		b := s[i]
		strings.write_string(sb, `\x`)
		strings.write_byte(sb, hex[b >> 4])
		strings.write_byte(sb, hex[b & 0x0F])
	}
}

write_odin_escaped :: proc(sb: ^strings.Builder, s: string) {
	hex := "0123456789abcdef"
	for i in 0 ..< len(s) {
		b := s[i]
		switch b {
		case '\\':
			strings.write_string(sb, `\\`)
		case '"':
			strings.write_string(sb, `\"`)
		case '\n':
			strings.write_string(sb, `\n`)
		case '\r':
			strings.write_string(sb, `\r`)
		case '\t':
			strings.write_string(sb, `\t`)
		case:
			if b < 0x20 || b == 0x7F {
				strings.write_string(sb, `\x`)
				strings.write_byte(sb, hex[b >> 4])
				strings.write_byte(sb, hex[b & 0x0F])
			} else {
				strings.write_byte(sb, b)
			}
		}
	}
}

@(require_results)
lowercase_ascii_clone :: proc(s: string) -> string {
	out := make([]u8, len(s))
	for i in 0 ..< len(s) {
		b := s[i]
		if b >= 'A' && b <= 'Z' {
			b += 'a' - 'A'
		}
		out[i] = b
	}
	return string(out)
}

free_entries :: proc(entries: ^[dynamic]Emoji_Entry) {
	for e in entries^ {
		delete(e.seq)
		delete(e.novs16)
		delete(e.stripped)
		delete(e.name)
	}
	delete(entries^)
}

free_kw_map :: proc(kw_map: ^map[string]string) {
	for k, v in kw_map^ {
		delete(k)
		delete(v)
	}
	delete(kw_map^)
}
