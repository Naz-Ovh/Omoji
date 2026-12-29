#+build linux
package setup

import "core:os"
import "core:sys/linux"

// Uninstall_Options configures `omoji uninstall`.
Uninstall_Options :: struct {
	de:    string,
	purge: bool,
}

// Pkg_Manager identifies a distro package manager that owns the installed binary.
Pkg_Manager :: enum u8 {
	None,
	Apt,
	Pacman,
	Rpm,
}

// uninstall removes desktop integration, installed binary/files, and optional user data.
uninstall :: proc(opts: Uninstall_Options) -> int {
	defer free_all(context.temp_allocator)

	_ = run(Options{de = opts.de, remove = true})

	exe_path := ""
	if exe, err := os.get_executable_path(context.temp_allocator); err == nil {
		exe_path = exe
	}

	pkg := detect_pkg_manager(exe_path)
	if pkg != .None {
		handle_pkg_manager_uninstall(pkg)
	} else {
		home := env_temp("HOME")
		data_home := resolve_xdg_dir("XDG_DATA_HOME", home, "/.local/share")
		if len(home) > 0 {
			if remove_user_install(home, data_home) {
				write_out("omoji uninstall: removed user installation files\n")
			}
		}
		handle_system_standalone_uninstall()
	}

	if opts.purge {
		home := env_temp("HOME")
		if len(home) > 0 {
			cfg_home := resolve_xdg_dir("XDG_CONFIG_HOME", home, "/.config")
			data_home := resolve_xdg_dir("XDG_DATA_HOME", home, "/.local/share")
			cache_home := resolve_xdg_dir("XDG_CACHE_HOME", home, "/.cache")
			if purge_user_dirs(cfg_home, data_home, cache_home) {
				write_out("omoji uninstall: purged config, usage history, and caches\n")
			}
		}
	}

	write_out("omoji uninstall: done\n")
	return 0
}

// detect_pkg_manager reports which system package manager owns exe_path, if any.
detect_pkg_manager :: proc(exe_path: string) -> Pkg_Manager {
	if len(exe_path) == 0 {
		return .None
	}
	if run_cmd_ok({"dpkg", "-S", exe_path}) {
		return .Apt
	}
	if run_cmd_ok({"pacman", "-Qo", exe_path}) {
		return .Pacman
	}
	if run_cmd_ok({"rpm", "-qf", exe_path}) {
		return .Rpm
	}
	return .None
}

// remove_user_install removes user-scoped binary, opt folder, desktop entry, and icon.
remove_user_install :: proc(home, data_home: string) -> bool {
	removed := false
	bin_path := concat_temp({home, "/.local/bin/omoji"})
	opt_dir := concat_temp({home, "/.local/opt/omoji"})
	desktop_path := concat_temp({data_home, "/applications/omoji.desktop"})
	icon_path := concat_temp({data_home, "/icons/hicolor/scalable/apps/omoji.svg"})

	if remove_file_if_present(bin_path) {
		removed = true
	}
	if remove_dir_if_present(opt_dir) {
		removed = true
	}
	if remove_file_if_present(desktop_path) {
		removed = true
	}
	if remove_file_if_present(icon_path) {
		removed = true
	}
	return removed
}

// purge_user_dirs removes XDG config, data, and cache directories owned by omoji.
purge_user_dirs :: proc(cfg_home, data_home, cache_home: string) -> bool {
	removed := false
	if len(cfg_home) > 0 && remove_dir_if_present(concat_temp({cfg_home, "/omoji"})) {
		removed = true
	}
	if len(data_home) > 0 && remove_dir_if_present(concat_temp({data_home, "/omoji"})) {
		removed = true
	}
	if len(cache_home) > 0 && remove_dir_if_present(concat_temp({cache_home, "/omoji"})) {
		removed = true
	}
	return removed
}

@(private)
handle_pkg_manager_uninstall :: proc(pkg: Pkg_Manager) {
	is_root := linux.geteuid() == 0
	switch pkg {
	case .None:
	case .Apt:
		if is_root {
			_ = run_cmd_ok({"apt-get", "remove", "-y", "omoji"})
		} else {
			write_out("omoji uninstall: installed via apt; run: sudo apt remove omoji\n")
		}
	case .Pacman:
		if is_root {
			_ = run_cmd_ok({"pacman", "-R", "--noconfirm", "omoji"})
		} else {
			write_out("omoji uninstall: installed via pacman; run: sudo pacman -R omoji\n")
		}
	case .Rpm:
		if is_root {
			if !run_cmd_ok({"dnf", "remove", "-y", "omoji"}) {
				_ = run_cmd_ok({"rpm", "-e", "omoji"})
			}
		} else {
			write_out("omoji uninstall: installed via rpm; run: sudo dnf remove omoji\n")
		}
	}
}

@(private)
handle_system_standalone_uninstall :: proc() {
	paths := [4]string{
		"/usr/local/bin/omoji",
		"/opt/omoji",
		"/usr/share/applications/omoji.desktop",
		"/usr/share/icons/hicolor/scalable/apps/omoji.svg",
	}
	any_exists := false
	for p in paths {
		if os.exists(p) {
			any_exists = true
			break
		}
	}
	if !any_exists {
		return
	}
	if linux.geteuid() != 0 {
		write_out("omoji uninstall: system files found under /opt/omoji or /usr/local/bin/omoji; run: sudo omoji uninstall\n")
		return
	}
	removed := false
	if remove_file_if_present("/usr/local/bin/omoji") {
		removed = true
	}
	if remove_dir_if_present("/opt/omoji") {
		removed = true
	}
	if remove_file_if_present("/usr/share/applications/omoji.desktop") {
		removed = true
	}
	if remove_file_if_present("/usr/share/icons/hicolor/scalable/apps/omoji.svg") {
		removed = true
	}
	if removed {
		write_out("omoji uninstall: removed system standalone files\n")
	}
}

@(private)
resolve_xdg_dir :: proc(env_name, home, suffix: string) -> string {
	val := env_temp(env_name)
	if len(val) > 0 {
		return val
	}
	if len(home) == 0 {
		return ""
	}
	return concat_temp({home, suffix})
}

@(private)
remove_file_if_present :: proc(path: string) -> bool {
	if !os.exists(path) {
		return false
	}
	return os.remove(path) == nil
}

@(private)
remove_dir_if_present :: proc(path: string) -> bool {
	if !os.exists(path) {
		return false
	}
	return os.remove_all(path) == nil
}
