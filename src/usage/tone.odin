package usage

import "core:os"
import "core:strings"

// default_tone_path returns $XDG_STATE_HOME/omoji/tone or $HOME/.local/state/omoji/tone.
@(require_results)
default_tone_path :: proc(allocator := context.allocator) -> (string, bool) {
	return xdg_path("XDG_STATE_HOME", ".local/state", "tone", allocator)
}

// load_tone reads a persisted skin tone ('0'..'5' with optional LF/CRLF) from path.
load_tone :: proc(path: string) -> (tone: u8, ok: bool) {
	f, open_err := os.open(path)
	if open_err != nil {
		return 0, false
	}
	defer os.close(f)

	buf: [4]u8
	total := 0
	for total < len(buf) {
		n, read_err := os.read(f, buf[total:])
		total += n
		if read_err != nil {
			if read_err == .EOF {
				break
			}
			return 0, false
		}
		if n == 0 {
			break
		}
	}

	if total == 0 || total > 3 {
		return 0, false
	}
	d := buf[0]
	if d < '0' || d > '5' {
		return 0, false
	}
	switch total {
	case 1:
		return d - '0', true
	case 2:
		if buf[1] == '\n' {
			return d - '0', true
		}
	case 3:
		if buf[1] == '\r' && buf[2] == '\n' {
			return d - '0', true
		}
	}
	return 0, false
}

// save_tone_atomic creates parent dirs, writes "<d>\n" to <path>.tmp, and renames over path.
@(require_results)
save_tone_atomic :: proc(path: string, tone: u8) -> Error {
	parent := os.dir(path)
	if parent != "" && parent != "." {
		if err := os.make_directory_all(parent); err != nil && err != .Exist {
			return err
		}
	}

	buf := [2]u8{'0' + min(tone, 5), '\n'}
	tmp_path, tmp_err := strings.concatenate({path, ".tmp"}, context.allocator)
	if tmp_err != nil {
		return tmp_err
	}
	defer delete(tmp_path, context.allocator)

	if err := os.write_entire_file(tmp_path, buf[:]); err != nil {
		_ = os.remove(tmp_path)
		return err
	}
	if err := os.rename(tmp_path, path); err != nil {
		_ = os.remove(tmp_path)
		return err
	}
	return nil
}
