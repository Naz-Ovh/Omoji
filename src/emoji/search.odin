package emoji

import "core:slice"

MAX_SEARCH_HITS :: 4096
MAX_QUERY_TOKENS :: 16
MAX_QUERY_BYTES :: 128

// Alias maps a lowercased user-defined tag to a resolved emoji record index.
Alias :: struct {
	tag:       string,
	emoji_idx: u16,
}

@(private = "file")
Search_Hit :: struct {
	idx:   u16,
	score: u16,
	usage: u32,
}

// search ranks visible base emojis matching every query token with zero heap allocation.
search :: proc(
	query: string,
	usage_counts: []u32,
	visible_mask: []bool,
	default_tone: u8,
	out: []u16,
	aliases: []Alias = nil,
) -> int {
	if len(out) == 0 {
		return 0
	}
	qbuf: [MAX_QUERY_BYTES]u8
	tokens: [MAX_QUERY_TOKENS]string
	token_count := tokenize_query(query, &qbuf, &tokens)
	if token_count == 0 {
		return 0
	}

	stems_buf: [MAX_QUERY_TOKENS][MAX_QUERY_BYTES]u8
	stems: [MAX_QUERY_TOKENS]string
	has_stem: [MAX_QUERY_TOKENS]bool
	for t in 0 ..< token_count {
		stems[t], has_stem[t] = stem_singular(tokens[t], &stems_buf[t])
	}

	hits: [MAX_SEARCH_HITS]Search_Hit
	hit_count := 0
	text_blob := TEXT_BLOB

	for r, i in RECORDS {
		if r.is_variant {
			continue
		}
		idx := u16(i)
		if len(visible_mask) > 0 && (i >= len(visible_mask) || !visible_mask[i]) {
			continue
		}
		ename := text_blob[r.name_off : r.name_off + u32(r.name_len)]
		ekw := ""
		if r.kw_len > 0 {
			ekw = text_blob[r.kw_off : r.kw_off + u32(r.kw_len)]
		}
		total: u16 = 0
		matched_all := true
		for t in 0 ..< token_count {
			tok := tokens[t]
			s := alias_score(aliases, idx, tok)
			if s == 0 && has_stem[t] {
				s = alias_score(aliases, idx, stems[t])
			}
			ms := max(match_score(ename, tok), match_score(ekw, tok))
			if ms == 0 && has_stem[t] {
				st_s := max(match_score(ename, stems[t]), match_score(ekw, stems[t]))
				if st_s >= 2 {
					ms = 2
				} else if st_s == 1 {
					ms = 1
				}
			}
			if ms == 0 && len(tok) >= 4 {
				if word_fuzzy_match(ename, tok) || word_fuzzy_match(ekw, tok) {
					ms = 1
				}
			}
			best_tok := max(s, ms)
			if best_tok == 0 {
				matched_all = false
				break
			}
			total += best_tok
		}
		if !matched_all {
			continue
		}
		if hit_count >= len(hits) {
			break
		}
		usage: u32 = 0
		if i < len(usage_counts) {
			usage = usage_counts[i]
		}
		hits[hit_count] = Search_Hit{
			idx   = idx,
			score = total,
			usage = usage,
		}
		hit_count += 1
	}

	slice.sort_by(hits[:hit_count], hit_less)

	n := min(hit_count, len(out))
	for i in 0 ..< n {
		idx := hits[i].idx
		toned := apply_tone(idx, default_tone)
		if len(visible_mask) == 0 || (int(toned) < len(visible_mask) && visible_mask[toned]) {
			out[i] = toned
		} else {
			out[i] = idx
		}
	}
	return n
}

@(private = "file")
hit_less :: proc(a, b: Search_Hit) -> bool {
	if a.score != b.score {
		return a.score > b.score
	}
	if a.usage != b.usage {
		return a.usage > b.usage
	}
	return a.idx < b.idx
}

// tokenize_query lowercases ASCII bytes into qbuf and splits on whitespace, ':', '_', and '-'.
@(private = "file")
tokenize_query :: proc(
	query: string,
	qbuf: ^[MAX_QUERY_BYTES]u8,
	tokens: ^[MAX_QUERY_TOKENS]string,
) -> int {
	qlen := min(len(query), MAX_QUERY_BYTES)
	for i in 0 ..< qlen {
		b := query[i]
		if b >= 'A' && b <= 'Z' {
			b += 'a' - 'A'
		}
		qbuf[i] = b
	}
	s := string(qbuf[:qlen])
	count := 0
	i := 0
	for i < len(s) && count < MAX_QUERY_TOKENS {
		for i < len(s) && is_delim(s[i]) {
			i += 1
		}
		if i >= len(s) {
			break
		}
		start := i
		for i < len(s) && !is_delim(s[i]) {
			i += 1
		}
		tokens[count] = s[start:i]
		count += 1
	}
	return count
}

@(private = "file")
alias_score :: proc(aliases: []Alias, idx: u16, tok: string) -> u16 {
	if len(aliases) == 0 || len(tok) == 0 {
		return 0
	}
	best: u16 = 0
	for a in aliases {
		target := a.emoji_idx
		if int(target) < len(RECORDS) && RECORDS[target].is_variant && RECORDS[target].base_idx >= 0 {
			target = u16(RECORDS[target].base_idx)
		}
		if target != idx {
			continue
		}
		if a.tag == tok {
			return 5
		}
		if len(tok) < len(a.tag) && a.tag[:len(tok)] == tok {
			best = max(best, 4)
		}
	}
	return best
}

// stem_singular strips common English plural endings into buf with zero allocation.
@(private = "file")
stem_singular :: proc(tok: string, buf: ^[MAX_QUERY_BYTES]u8) -> (string, bool) {
	n := len(tok)
	if n >= 4 && tok[n - 3:] == "ies" {
		out_len := n - 2
		if out_len <= len(buf^) {
			copy(buf[:n - 3], tok[:n - 3])
			buf[n - 3] = 'y'
			return string(buf[:out_len]), true
		}
	}
	if n >= 4 && (
		tok[n - 4:] == "ches" ||
		tok[n - 4:] == "shes" ||
		tok[n - 4:] == "sses" ||
		tok[n - 3:] == "xes" ||
		tok[n - 3:] == "zes"
	) {
		return tok[:n - 2], true
	}
	if n >= 3 && tok[n - 1] == 's' && tok[n - 2] != 's' {
		return tok[:n - 1], true
	}
	return "", false
}

// word_fuzzy_match reports whether any alphanumeric word in haystack is within Damerau-Levenshtein <= 1.
@(private = "file")
word_fuzzy_match :: proc(haystack, needle: string) -> bool {
	nlen := len(needle)
	hlen := len(haystack)
	i := 0
	for i < hlen {
		for i < hlen && !is_alnum(haystack[i]) {
			i += 1
		}
		if i >= hlen {
			break
		}
		start := i
		for i < hlen && is_alnum(haystack[i]) {
			i += 1
		}
		word := haystack[start:i]
		wlen := len(word)
		diff := wlen - nlen if wlen >= nlen else nlen - wlen
		if diff > 1 || wlen < 3 {
			continue
		}
		if edit_distance_le_1(word, needle) {
			return true
		}
	}
	return false
}

// edit_distance_le_1 checks Damerau-Levenshtein distance <= 1 (sub, ins, del, or adjacent swap).
@(private = "file")
edit_distance_le_1 :: proc(a, b: string) -> bool {
	la := len(a)
	lb := len(b)
	if la == lb {
		mismatches := 0
		first := -1
		for k in 0 ..< la {
			if a[k] != b[k] {
				if mismatches == 0 {
					first = k
				} else if mismatches == 1 {
					// Allow a single adjacent transposition.
					if !(k == first + 1 && a[first] == b[k] && a[k] == b[first]) {
						return false
					}
				} else {
					return false
				}
				mismatches += 1
			}
		}
		return mismatches <= 2
	}
	// Length differs by 1: ensure shorter is obtained by deleting one byte from longer.
	longer := a if la > lb else b
	shorter := b if la > lb else a
	li := 0
	si := 0
	skipped := false
	for si < len(shorter) && li < len(longer) {
		if longer[li] == shorter[si] {
			li += 1
			si += 1
			continue
		}
		if skipped {
			return false
		}
		skipped = true
		li += 1
	}
	return true
}

// match_score returns 3 for whole word, 2 for word prefix, 1 for substring, or 0 for no match.
@(private = "file")
match_score :: proc(haystack, needle: string) -> u16 {
	nlen := len(needle)
	hlen := len(haystack)
	if nlen == 0 || nlen > hlen {
		return 0
	}
	best: u16 = 0
	last := hlen - nlen
	for i := 0; i <= last; i += 1 {
		if haystack[i] != needle[0] {
			continue
		}
		if haystack[i : i + nlen] != needle {
			continue
		}
		left_bound := i == 0 || !is_alnum(haystack[i - 1])
		right_bound := i + nlen == hlen || !is_alnum(haystack[i + nlen])
		if left_bound && right_bound {
			return 3
		}
		if left_bound {
			best = max(best, 2)
		} else {
			best = max(best, 1)
		}
	}
	return best
}

@(private = "file")
is_delim :: proc(b: u8) -> bool {
	return b == ' ' || b == '\t' || b == '\n' || b == '\r' || b == ':' || b == '_' || b == '-'
}

@(private = "file")
is_alnum :: proc(b: u8) -> bool {
	return (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9')
}
