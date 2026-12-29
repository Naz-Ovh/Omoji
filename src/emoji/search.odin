package emoji

import "core:slice"

MAX_SEARCH_HITS :: 4096
MAX_QUERY_TOKENS :: 16
MAX_QUERY_BYTES :: 128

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
			s := max(match_score(ename, tok), match_score(ekw, tok))
			if s == 0 {
				matched_all = false
				break
			}
			total += s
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

// tokenize_query lowercases ASCII bytes into qbuf and splits whitespace-delimited tokens.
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
		for i < len(s) && is_space(s[i]) {
			i += 1
		}
		if i >= len(s) {
			break
		}
		start := i
		for i < len(s) && !is_space(s[i]) {
			i += 1
		}
		tokens[count] = s[start:i]
		count += 1
	}
	return count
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
is_space :: proc(b: u8) -> bool {
	return b == ' ' || b == '\t' || b == '\n' || b == '\r'
}

@(private = "file")
is_alnum :: proc(b: u8) -> bool {
	return (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9')
}
