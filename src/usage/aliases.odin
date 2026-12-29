package usage

import "core:mem"
import "core:os"
import "core:strings"

// Raw_Alias holds one user-defined keyword-to-emoji mapping from the aliases file.
Raw_Alias :: struct {
	tag:   string,
	value: string,
}

// default_aliases_path returns $XDG_CONFIG_HOME/omoji/aliases or $HOME/.config/omoji/aliases.
@(require_results)
default_aliases_path :: proc(allocator := context.allocator) -> (string, bool) {
	return xdg_path("XDG_CONFIG_HOME", ".config", "aliases", allocator)
}

// load_aliases parses `tag = emoji` lines from path; a missing file returns nil immediately.
@(require_results)
load_aliases :: proc(path: string, allocator := context.allocator) -> []Raw_Alias {
	data, read_err := os.read_entire_file(path, allocator)
	if read_err != nil {
		return nil
	}
	defer delete(data, allocator)
	return parse_aliases(string(data), allocator)
}

// parse_aliases extracts `tag = emoji` entries ignoring blanks and `#` comments.
@(require_results)
parse_aliases :: proc(text: string, allocator := context.allocator) -> []Raw_Alias {
	if len(text) == 0 {
		return nil
	}
	list := make([dynamic]Raw_Alias, 0, 16, allocator)
	rest := text
	for len(rest) > 0 {
		line: string
		if nl := strings.index_byte(rest, '\n'); nl >= 0 {
			line = rest[:nl]
			rest = rest[nl + 1:]
		} else {
			line = rest
			rest = ""
		}
		line = strings.trim_space(line)
		if len(line) == 0 || line[0] == '#' {
			continue
		}
		eq := strings.index_byte(line, '=')
		if eq <= 0 || eq + 1 >= len(line) {
			continue
		}
		tag_raw := strings.trim_space(line[:eq])
		val_raw := strings.trim_space(line[eq + 1:])
		if len(tag_raw) == 0 || len(val_raw) == 0 {
			continue
		}
		// Strip optional wrapping colons so `:lgtm: = 👍` works too.
		tag_raw = strings.trim(tag_raw, ":")
		if len(tag_raw) == 0 {
			continue
		}
		tag, terr := clone_lower_ascii(tag_raw, allocator)
		if terr != nil {
			continue
		}
		val, verr := strings.clone(val_raw, allocator)
		if verr != nil {
			delete(tag, allocator)
			continue
		}
		append(&list, Raw_Alias{tag = tag, value = val})
	}
	if len(list) == 0 {
		delete(list)
		return nil
	}
	return list[:]
}

// destroy_aliases releases slices and cloned strings returned by load_aliases/parse_aliases.
destroy_aliases :: proc(aliases: []Raw_Alias, allocator := context.allocator) {
	for a in aliases {
		delete(a.tag, allocator)
		delete(a.value, allocator)
	}
	if len(aliases) > 0 {
		delete(aliases, allocator)
	}
}

@(private = "file")
clone_lower_ascii :: proc(s: string, allocator: mem.Allocator) -> (string, mem.Allocator_Error) {
	buf, err := make([]u8, len(s), allocator)
	if err != nil {
		return "", err
	}
	for i in 0 ..< len(s) {
		b := s[i]
		if b >= 'A' && b <= 'Z' {
			b += 'a' - 'A'
		}
		buf[i] = b
	}
	return string(buf), nil
}
