#+build linux
package gui

import "core:os"
import "core:sys/linux"

@(private)
LOCK_FILE_NAME :: "/omoji.lock"
@(private)
SOCK_FILE_NAME :: "/omoji.sock"
@(private)
CLOSE_MSG :: "close\n"

// Holds the single-instance lock file and toggle control socket.
Instance_Lock :: struct {
	lock_fd:       linux.Fd,
	sock_fd:       linux.Fd,
	open:          bool,
	sock_path:     [108]u8,
	sock_path_len: int,
}

// Acquires the single-instance lock, or sends "close" to an existing instance.
@(require_results)
instance_acquire_or_toggle :: proc(
	inst: ^Instance_Lock,
	dir_override := "",
) -> (
	toggled_existing: bool,
	err: Error,
) {
	dir := dir_override
	if len(dir) == 0 {
		found: bool
		dir, found = os.lookup_env("XDG_RUNTIME_DIR", context.temp_allocator)
		if !found || len(dir) == 0 {
			return false, Gui_Error.No_Runtime_Dir
		}
	}
	lock_buf: [256]u8
	lock_len, lock_ok := join_cstr(lock_buf[:], dir, LOCK_FILE_NAME)
	if !lock_ok {
		return false, Gui_Error.Lock_Failed
	}
	_ = lock_len
	sock_buf: [108]u8
	sock_len, sock_ok := join_cstr(sock_buf[:], dir, SOCK_FILE_NAME)
	if !sock_ok {
		return false, Gui_Error.Socket_Failed
	}
	lock_cstr := cstring(raw_data(lock_buf[:]))
	sock_cstr := cstring(raw_data(sock_buf[:]))
	lock_fd, open_err := linux.open(lock_cstr, {.CREAT, .RDWR, .CLOEXEC}, {.IRUSR, .IWUSR})
	if open_err != .NONE {
		return false, open_err
	}
	flock_err := linux.flock(lock_fd, {.EX, .NB})
	if flock_err == .EWOULDBLOCK || flock_err == .EAGAIN {
		_ = linux.close(lock_fd)
		if send_err := send_close_to_existing(sock_buf[:sock_len]); send_err != nil {
			return false, send_err
		}
		return true, nil
	}
	if flock_err != .NONE {
		_ = linux.close(lock_fd)
		return false, flock_err
	}
	_ = linux.unlink(sock_cstr)
	sock_fd, sock_err := linux.socket(.UNIX, .STREAM, {.NONBLOCK, .CLOEXEC}, .HOPOPT)
	if sock_err != .NONE {
		_ = linux.close(lock_fd)
		return false, sock_err
	}
	addr: linux.Sock_Addr_Un
	addr.sun_family = .UNIX
	copy(addr.sun_path[:], sock_buf[:sock_len])
	if bind_err := linux.bind(sock_fd, &addr); bind_err != .NONE {
		_ = linux.close(sock_fd)
		_ = linux.close(lock_fd)
		return false, bind_err
	}
	if listen_err := linux.listen(sock_fd, 4); listen_err != .NONE {
		_ = linux.close(sock_fd)
		_ = linux.unlink(sock_cstr)
		_ = linux.close(lock_fd)
		return false, listen_err
	}
	inst^ = {
		lock_fd       = lock_fd,
		sock_fd       = sock_fd,
		open          = true,
		sock_path_len = sock_len,
	}
	copy(inst.sock_path[:], sock_buf[:sock_len])
	inst.sock_path[sock_len] = 0
	return false, nil
}

// Releases the control socket, unlinks its path, and unlocks the lock file.
instance_release :: proc(inst: ^Instance_Lock) {
	if !inst.open {
		return
	}
	_ = linux.close(inst.sock_fd)
	if inst.sock_path_len > 0 {
		_ = linux.unlink(cstring(raw_data(inst.sock_path[:])))
	}
	_ = linux.close(inst.lock_fd)
	inst^ = {}
}

// Non-blockingly accepts pending clients and returns true if "close" was sent.
instance_poll_close :: proc(inst: ^Instance_Lock) -> bool {
	if !inst.open {
		return false
	}
	close_requested := false
	for {
		peer_addr: linux.Sock_Addr_Un
		client_fd, err := linux.accept(inst.sock_fd, &peer_addr, {.NONBLOCK, .CLOEXEC})
		if err == .EAGAIN || err == .EWOULDBLOCK {
			break
		}
		if err == .EINTR {
			continue
		}
		if err != .NONE {
			break
		}
		if read_close_cmd(client_fd) {
			close_requested = true
		}
		_ = linux.close(client_fd)
	}
	return close_requested
}

// Connects to the existing instance socket and sends the close command.
@(private, require_results)
send_close_to_existing :: proc(sock_path: []u8) -> Error {
	fd, sock_err := linux.socket(.UNIX, .STREAM, {.CLOEXEC}, .HOPOPT)
	if sock_err != .NONE {
		return sock_err
	}
	defer _ = linux.close(fd)
	addr: linux.Sock_Addr_Un
	addr.sun_family = .UNIX
	copy(addr.sun_path[:], sock_path)
	if conn_err := linux.connect(fd, &addr); conn_err != .NONE {
		return conn_err
	}
	data := transmute([]u8)string(CLOSE_MSG)
	sent := 0
	for sent < len(data) {
		n, write_err := linux.write(fd, data[sent:])
		if write_err == .EINTR {
			continue
		}
		if write_err != .NONE {
			return write_err
		}
		if n <= 0 {
			return Gui_Error.Socket_Failed
		}
		sent += n
	}
	return nil
}

// Reads a command from a newly accepted peer socket and checks for "close".
@(private)
read_close_cmd :: proc(fd: linux.Fd) -> bool {
	buf: [32]u8
	total := 0
	for total < len(buf) {
		n, err := linux.read(fd, buf[total:])
		if err == .EINTR {
			continue
		}
		if err == .EAGAIN || err == .EWOULDBLOCK || err != .NONE || n <= 0 {
			break
		}
		total += n
		if total >= 5 {
			break
		}
	}
	cmd := string(buf[:total])
	return len(cmd) >= 5 && cmd[:5] == "close"
}

// Joins dir and suffix into dst with a trailing NUL byte.
@(private)
join_cstr :: proc(dst: []u8, dir, suffix: string) -> (int, bool) {
	need := len(dir) + len(suffix)
	if need + 1 > len(dst) {
		return 0, false
	}
	copy(dst[:len(dir)], transmute([]u8)dir)
	copy(dst[len(dir):need], transmute([]u8)suffix)
	dst[need] = 0
	return need, true
}
