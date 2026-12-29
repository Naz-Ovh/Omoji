package setup

import "core:strings"

// Desktop identifies a supported Linux desktop environment or compositor.
Desktop :: enum u8 {
	Unknown,
	Gnome,
	Kde,
	Hyprland,
	Sway,
	Niri,
}

// Options holds parsed arguments for `omoji setup`.
Options :: struct {
	binding: string,
	command: string,
	de:      string,
	remove:  bool,
}

// detect_desktop infers the active Linux desktop or compositor from environment values.
detect_desktop :: proc(xdg_current, xdg_session, hypr_sig, sway_sock, niri_sock: string) -> Desktop {
	if len(hypr_sig) > 0 || contains_fold(xdg_current, "hyprland") || contains_fold(xdg_session, "hyprland") {
		return .Hyprland
	}
	if len(sway_sock) > 0 || contains_fold(xdg_current, "sway") || contains_fold(xdg_session, "sway") {
		return .Sway
	}
	if len(niri_sock) > 0 || contains_fold(xdg_current, "niri") || contains_fold(xdg_session, "niri") {
		return .Niri
	}
	if contains_fold(xdg_current, "gnome") ||
	   contains_fold(xdg_session, "gnome") ||
	   contains_fold(xdg_current, "ubuntu") ||
	   contains_fold(xdg_current, "cinnamon") {
		return .Gnome
	}
	if contains_fold(xdg_current, "kde") ||
	   contains_fold(xdg_session, "kde") ||
	   contains_fold(xdg_current, "plasma") ||
	   contains_fold(xdg_session, "plasma") {
		return .Kde
	}
	return .Unknown
}

// parse_desktop parses a desktop override string (empty or "auto" yields Unknown, true).
parse_desktop :: proc(s: string) -> (Desktop, bool) {
	if len(s) == 0 || eq_fold(s, "auto") {
		return .Unknown, true
	}
	if eq_fold(s, "gnome") {
		return .Gnome, true
	}
	if eq_fold(s, "kde") || eq_fold(s, "plasma") {
		return .Kde, true
	}
	if eq_fold(s, "hyprland") {
		return .Hyprland, true
	}
	if eq_fold(s, "sway") {
		return .Sway, true
	}
	if eq_fold(s, "niri") {
		return .Niri, true
	}
	return .Unknown, false
}

// gvariant_list_add appends target to a GVariant string array if absent, preserving all others.
@(require_results)
gvariant_list_add :: proc(raw, target: string, allocator := context.allocator) -> (string, bool) {
	items, ok := parse_gvariant_list(raw, context.temp_allocator)
	if !ok {
		return "", false
	}
	defer delete(items)

	found := false
	for item in items {
		if item == target {
			found = true
			break
		}
	}
	if !found {
		append(&items, target)
	}
	return format_gvariant_list(items[:], allocator)
}

// gvariant_list_remove removes target from a GVariant string array, returning "@as []" when empty.
@(require_results)
gvariant_list_remove :: proc(raw, target: string, allocator := context.allocator) -> (string, bool) {
	items, ok := parse_gvariant_list(raw, context.temp_allocator)
	if !ok {
		return "", false
	}
	defer delete(items)

	kept, k_err := make([dynamic]string, 0, len(items), context.temp_allocator)
	if k_err != nil {
		return "", false
	}
	defer delete(kept)

	for item in items {
		if item != target {
			append(&kept, item)
		}
	}
	return format_gvariant_list(kept[:], allocator)
}

// parse_passwd_user extracts uid and home directory slices for username from /etc/passwd text.
@(require_results)
parse_passwd_user :: proc(content, username: string) -> (uid, home: string, ok: bool) {
	if len(username) == 0 {
		return "", "", false
	}
	rest := content
	for len(rest) > 0 {
		nl := strings.index_byte(rest, '\n')
		line := rest if nl < 0 else rest[:nl]
		rest = "" if nl < 0 else rest[nl + 1:]
		if len(line) == 0 || line[0] == '#' {
			continue
		}
		fields: [7]string
		rem := line
		count := 0
		for count < 7 {
			colon := strings.index_byte(rem, ':')
			if colon < 0 {
				fields[count] = rem
				count += 1
				break
			}
			fields[count] = rem[:colon]
			rem = rem[colon + 1:]
			count += 1
		}
		if count >= 6 && fields[0] == username && len(fields[2]) > 0 && len(fields[5]) > 0 {
			return fields[2], fields[5], true
		}
	}
	return "", "", false
}

@(private, require_results)
parse_gvariant_list :: proc(raw: string, allocator := context.allocator) -> ([dynamic]string, bool) {
	out, err := make([dynamic]string, 0, 4, allocator)
	if err != nil {
		return nil, false
	}
	s := strings.trim_space(raw)
	if len(s) == 0 || s == "@as []" || s == "[]" {
		return out, true
	}
	if len(s) < 2 || s[0] != '[' || s[len(s) - 1] != ']' {
		delete(out)
		return nil, false
	}
	inner := strings.trim_space(s[1 : len(s) - 1])
	for len(inner) > 0 {
		inner = strings.trim_space(inner)
		if len(inner) == 0 {
			break
		}
		quote := inner[0]
		if quote != '\'' && quote != '"' {
			delete(out)
			return nil, false
		}
		end := strings.index_byte(inner[1:], quote)
		if end < 0 {
			delete(out)
			return nil, false
		}
		val := inner[1 : 1 + end]
		append(&out, val)
		inner = strings.trim_space(inner[2 + end:])
		if len(inner) > 0 {
			if inner[0] != ',' {
				delete(out)
				return nil, false
			}
			inner = inner[1:]
		}
	}
	return out, true
}

@(private, require_results)
format_gvariant_list :: proc(items: []string, allocator := context.allocator) -> (string, bool) {
	if len(items) == 0 {
		res, err := strings.clone("@as []", allocator)
		return res, err == nil
	}
	sb, err := strings.builder_make(allocator)
	if err != nil {
		return "", false
	}
	strings.write_byte(&sb, '[')
	for item, i in items {
		if i > 0 {
			strings.write_string(&sb, ", ")
		}
		strings.write_byte(&sb, '\'')
		strings.write_string(&sb, item)
		strings.write_byte(&sb, '\'')
	}
	strings.write_byte(&sb, ']')
	return strings.to_string(sb), true
}

@(private)
ascii_lower :: proc(b: u8) -> u8 {
	if b >= 'A' && b <= 'Z' {
		return b + ('a' - 'A')
	}
	return b
}

@(private)
eq_fold :: proc(a, b: string) -> bool {
	if len(a) != len(b) {
		return false
	}
	for i in 0 ..< len(a) {
		if ascii_lower(a[i]) != ascii_lower(b[i]) {
			return false
		}
	}
	return true
}

@(private)
contains_fold :: proc(haystack, needle: string) -> bool {
	if len(needle) == 0 {
		return true
	}
	if len(needle) > len(haystack) {
		return false
	}
	limit := len(haystack) - len(needle) + 1
	for i in 0 ..< limit {
		matched := true
		for j in 0 ..< len(needle) {
			if ascii_lower(haystack[i + j]) != ascii_lower(needle[j]) {
				matched = false
				break
			}
		}
		if matched {
			return true
		}
	}
	return false
}
