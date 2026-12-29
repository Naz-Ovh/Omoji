#+build linux
package setup

import "core:os"
import "core:strings"
import "core:sys/linux"

DEFAULT_BINDING :: "<Super>e"
GNOME_SCHEMA :: "org.gnome.settings-daemon.plugins.media-keys"
GNOME_KEY :: "custom-keybindings"
GNOME_ENTRY_SCHEMA :: "org.gnome.settings-daemon.plugins.media-keys.custom-keybinding"
GNOME_ENTRY_PATH :: "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omoji/"

// run configures or removes desktop shortcut integration for the current OS and DE.
run :: proc(opts: Options) -> int {
	defer free_all(context.temp_allocator)

	binding := opts.binding if len(opts.binding) > 0 else DEFAULT_BINDING
	cmd := opts.command
	if len(cmd) == 0 {
		if exe, err := os.get_executable_path(context.temp_allocator); err == nil && len(exe) > 0 {
			cmd = exe
		} else {
			cmd = "omoji"
		}
	}

	if linux.geteuid() == 0 {
		return delegate_from_root(opts, binding, cmd)
	}

	de: Desktop
	if len(opts.de) > 0 && !eq_fold(opts.de, "auto") {
		parsed, ok := parse_desktop(opts.de)
		if !ok {
			write_err("omoji setup: unknown desktop environment\n")
			return 2
		}
		de = parsed
	} else {
		de = detect_desktop(
			env_temp("XDG_CURRENT_DESKTOP"),
			env_temp("XDG_SESSION_DESKTOP"),
			env_temp("HYPRLAND_INSTANCE_SIGNATURE"),
			env_temp("SWAYSOCK"),
			env_temp("NIRI_SOCKET"),
		)
		if de == .Unknown && probe_gnome() {
			de = .Gnome
		}
	}

	switch de {
	case .Gnome:
		return setup_gnome(binding, cmd, opts.remove)
	case .Kde:
		return setup_kde(binding, cmd, opts.remove)
	case .Hyprland:
		print_snippet("Hyprland (~/.config/hypr/hyprland.conf)", "bind = SUPER, E, exec, ", cmd, opts.remove)
		return 0
	case .Sway:
		print_snippet("Sway (~/.config/sway/config)", "bindsym $mod+e exec ", cmd, opts.remove)
		return 0
	case .Niri:
		print_niri_snippet(cmd, opts.remove)
		return 0
	case .Unknown:
		write_out("omoji setup: bind ")
		write_out(binding)
		write_out(" to ")
		write_out(cmd)
		write_out(" in your desktop shortcut settings.\n")
		return 0
	}
	return 0
}

@(private)
delegate_from_root :: proc(opts: Options, binding, cmd: string) -> int {
	sudo_user := env_temp("SUDO_USER")
	if len(sudo_user) == 0 || sudo_user == "root" {
		write_out("omoji setup: no active desktop session; run 'omoji setup' in your desktop session to bind ")
		write_out(binding)
		write_out("\n")
		return 0
	}
	passwd_raw, p_err := os.read_entire_file("/etc/passwd", context.temp_allocator)
	if p_err != nil {
		write_out("omoji setup: run 'omoji setup' as your desktop user to bind ")
		write_out(binding)
		write_out("\n")
		return 0
	}
	uid, home, ok := parse_passwd_user(string(passwd_raw), sudo_user)
	if !ok {
		write_out("omoji setup: run 'omoji setup' as your desktop user to bind ")
		write_out(binding)
		write_out("\n")
		return 0
	}
	runtime_dir := concat_temp({"/run/user/", uid})
	bus_path := concat_temp({runtime_dir, "/bus"})
	fi, s_err := os.stat(bus_path, context.temp_allocator)
	if s_err != nil {
		write_out("omoji setup: no active desktop session; run 'omoji setup' in your desktop session to bind ")
		write_out(binding)
		write_out("\n")
		return 0
	}
	os.file_info_delete(fi, context.temp_allocator)

	dbus_env := concat_temp({"DBUS_SESSION_BUS_ADDRESS=unix:path=", bus_path})
	xdg_env := concat_temp({"XDG_RUNTIME_DIR=", runtime_dir})
	home_env := concat_temp({"HOME=", home})
	args := make([dynamic]string, 0, 14, context.temp_allocator)
	append(&args, "runuser", "-u", sudo_user, "--", "env", dbus_env, xdg_env, home_env, cmd, "setup")
	if opts.remove {
		append(&args, "--remove")
	} else {
		append(&args, "--binding", binding, "--command", cmd)
	}
	if len(opts.de) > 0 && !eq_fold(opts.de, "auto") {
		append(&args, "--de", opts.de)
	}
	state, stdout, stderr, err := os.process_exec(os.Process_Desc{command = args[:]}, context.temp_allocator)
	defer {
		if len(stdout) > 0 {
			delete(stdout, context.temp_allocator)
		}
		if len(stderr) > 0 {
			delete(stderr, context.temp_allocator)
		}
	}
	if err == nil && state.exit_code == 0 {
		if len(stdout) > 0 {
			_, _ = os.write(os.stdout, stdout)
		}
		return 0
	}
	write_out("omoji setup: run 'omoji setup' in your desktop session to bind ")
	write_out(binding)
	write_out("\n")
	return 0
}

@(private)
probe_gnome :: proc() -> bool {
	_, stdout, stderr, err := run_cmd({"gsettings", "get", GNOME_SCHEMA, GNOME_KEY})
	defer {
		delete_temp(stdout)
		delete_temp(stderr)
	}
	return err == nil && len(stdout) > 0
}

@(private)
setup_gnome :: proc(binding, cmd: string, remove: bool) -> int {
	state, stdout, stderr, err := run_cmd({"gsettings", "get", GNOME_SCHEMA, GNOME_KEY})
	defer {
		delete_temp(stdout)
		delete_temp(stderr)
	}
	if err != nil || state.exit_code != 0 {
		write_err("omoji setup: failed to read GNOME custom-keybindings via gsettings\n")
		return 1
	}

	raw := string(stdout)
	entry_spec := concat_temp({GNOME_ENTRY_SCHEMA, ":", GNOME_ENTRY_PATH})

	if remove {
		updated, ok := gvariant_list_remove(raw, GNOME_ENTRY_PATH, context.temp_allocator)
		if !ok {
			write_err("omoji setup: could not parse GNOME custom-keybindings\n")
			return 1
		}
		if !run_cmd_ok({"gsettings", "set", GNOME_SCHEMA, GNOME_KEY, updated}) {
			write_err("omoji setup: failed to update GNOME custom-keybindings\n")
			return 1
		}
		_ = run_cmd_ok({"gsettings", "reset-recursively", entry_spec})
		if remove_gnome_extension() {
			write_out("omoji setup: removed GNOME extension ")
			write_out(GNOME_EXT_UUID)
			write_out("\n")
		}
		write_out("omoji setup: removed GNOME shortcut\n")
		return 0
	}

	updated, ok := gvariant_list_add(raw, GNOME_ENTRY_PATH, context.temp_allocator)
	if !ok {
		write_err("omoji setup: could not parse GNOME custom-keybindings\n")
		return 1
	}
	if !run_cmd_ok({"gsettings", "set", GNOME_SCHEMA, GNOME_KEY, updated}) ||
	   !run_cmd_ok({"gsettings", "set", entry_spec, "name", "omoji"}) ||
	   !run_cmd_ok({"gsettings", "set", entry_spec, "command", cmd}) ||
	   !run_cmd_ok({"gsettings", "set", entry_spec, "binding", binding}) {
		write_err("omoji setup: failed to write GNOME shortcut via gsettings\n")
		return 1
	}
	write_out("omoji setup: GNOME shortcut ")
	write_out(binding)
	write_out(" -> ")
	write_out(cmd)
	write_out("\n")
	if ext_state, ext_ok := install_gnome_extension(); ext_ok {
		write_out("omoji setup: GNOME extension ")
		write_out(GNOME_EXT_UUID)
		switch ext_state {
		case .Unchanged:
			write_out(" already up to date\n")
		case .Installed:
			write_out(" installed (log out and back in to load)\n")
		case .Updated:
			write_out(" updated (log out and back in to reload)\n")
		}
	} else {
		write_err("omoji setup: failed to install GNOME extension omoji@omoji\n")
	}
	return 0
}

@(private)
setup_kde :: proc(binding, cmd: string, remove: bool) -> int {
	data_home := env_temp("XDG_DATA_HOME")
	if len(data_home) == 0 {
		home := env_temp("HOME")
		if len(home) == 0 {
			write_err("omoji setup: HOME is not set\n")
			return 1
		}
		data_home = concat_temp({home, "/.local/share"})
	}
	apps_dir := concat_temp({data_home, "/applications"})
	desktop_path := concat_temp({apps_dir, "/omoji.desktop"})

	if remove {
		_ = os.remove(desktop_path)
		write_out("omoji setup: removed KDE desktop entry\n")
		return 0
	}

	if err := os.make_directory_all(apps_dir); err != nil && err != .Exist {
		write_err("omoji setup: failed to create applications directory\n")
		return 1
	}
	entry := concat_temp({
		"[Desktop Entry]\nType=Application\nName=omoji\nExec=",
		cmd,
		"\nNoDisplay=true\n",
	})
	if os.write_entire_file(desktop_path, transmute([]byte)entry) != nil {
		write_err("omoji setup: failed to write omoji.desktop\n")
		return 1
	}

	kwrite := "kwriteconfig6"
	if !run_cmd_ok({kwrite, "--version"}) {
		kwrite = "kwriteconfig5"
	}
	if run_cmd_ok({kwrite, "--version"}) {
		_ = run_cmd_ok({kwrite, "--file", "kglobalshortcutsrc", "--group", "omoji.desktop", "--key", "_launch", concat_temp({binding, ",none,omoji"})})
		write_out("omoji setup: KDE desktop entry and shortcut configured for ")
		write_out(binding)
		write_out("\n")
		return 0
	}

	write_out("omoji setup: wrote ")
	write_out(desktop_path)
	write_out("; bind ")
	write_out(binding)
	write_out(" in KDE System Settings -> Shortcuts\n")
	return 0
}

@(private)
print_snippet :: proc(label, prefix, cmd: string, remove: bool) {
	if remove {
		write_out("omoji setup: remove the omoji binding line from ")
		write_out(label)
		write_out("\n")
		return
	}
	write_out("omoji setup: add this line to ")
	write_out(label)
	write_out(":\n  ")
	write_out(prefix)
	write_out(cmd)
	write_out("\n")
}

@(private)
print_niri_snippet :: proc(cmd: string, remove: bool) {
	if remove {
		write_out("omoji setup: remove the omoji Mod+E bind from Niri (~/.config/niri/config.kdl)\n")
		return
	}
	write_out("omoji setup: add this line to Niri (~/.config/niri/config.kdl):\n  Mod+E { spawn \"")
	write_out(cmd)
	write_out("\"; }\n")
}

@(private)
run_cmd :: proc(argv: []string) -> (state: os.Process_State, stdout, stderr: []byte, err: os.Error) {
	return os.process_exec(os.Process_Desc{command = argv}, context.temp_allocator)
}

@(private)
run_cmd_ok :: proc(argv: []string) -> bool {
	state, stdout, stderr, err := run_cmd(argv)
	defer {
		delete_temp(stdout)
		delete_temp(stderr)
	}
	return err == nil && state.exit_code == 0
}

@(private)
env_temp :: proc(name: string) -> string {
	val, ok := os.lookup_env(name, context.temp_allocator)
	return val if ok else ""
}

@(private)
concat_temp :: proc(parts: []string) -> string {
	s, err := strings.concatenate(parts, context.temp_allocator)
	return s if err == nil else ""
}

@(private)
delete_temp :: proc(b: []byte) {
	if len(b) > 0 {
		delete(b, context.temp_allocator)
	}
}

@(private)
write_out :: proc(s: string) {
	_, _ = os.write_string(os.stdout, s)
}

@(private)
write_err :: proc(s: string) {
	_, _ = os.write_string(os.stderr, s)
}
