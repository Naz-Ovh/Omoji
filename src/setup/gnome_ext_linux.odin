#+build linux
package setup

import "core:mem"
import "core:os"
import "core:strings"

GNOME_EXT_UUID :: "omoji@omoji"
GNOME_SHELL_SCHEMA :: "org.gnome.shell"
GNOME_EXT_METADATA :: #load("../../build/gnome-extension/metadata.json", string)
GNOME_EXT_JS :: #load("../../build/gnome-extension/extension.js", string)

// Gnome_Ext_State reports what installing the embedded GNOME extension files changed.
Gnome_Ext_State :: enum u8 {
	Unchanged,
	Installed,
	Updated,
}

// gnome_ext_dir returns ~/.local/share/gnome-shell/extensions/omoji@omoji (honoring XDG_DATA_HOME).
gnome_ext_dir :: proc(allocator: mem.Allocator) -> (string, bool) {
	data_home := env_temp("XDG_DATA_HOME")
	if len(data_home) == 0 {
		home := env_temp("HOME")
		if len(home) == 0 {
			return "", false
		}
		data_home = concat_temp({home, "/.local/share"})
	}
	dir, err := os.join_path({data_home, "gnome-shell", "extensions", GNOME_EXT_UUID}, allocator)
	if err != nil {
		return "", false
	}
	return dir, true
}

// install_gnome_extension_files writes embedded metadata.json and extension.js when missing or changed.
install_gnome_extension_files :: proc(ext_dir: string) -> (state: Gnome_Ext_State, ok: bool) {
	if err := os.make_directory_all(ext_dir); err != nil && err != .Exist {
		return .Unchanged, false
	}
	names := [2]string{"metadata.json", "extension.js"}
	contents := [2]string{GNOME_EXT_METADATA, GNOME_EXT_JS}
	for name, i in names {
		path, jerr := os.join_path({ext_dir, name}, context.temp_allocator)
		if jerr != nil {
			return .Unchanged, false
		}
		existed := os.exists(path)
		changed, wok := write_file_if_changed(path, contents[i])
		if !wok {
			return .Unchanged, false
		}
		if !changed {
			continue
		}
		if !existed {
			state = .Installed
		} else if state != .Installed {
			state = .Updated
		}
	}
	return state, true
}

// remove_gnome_extension_files deletes ext_dir, treating a missing directory as success.
remove_gnome_extension_files :: proc(ext_dir: string) -> bool {
	err := os.remove_all(ext_dir)
	return err == nil || err == .Not_Exist
}

// install_gnome_extension installs and enables omoji@omoji in GNOME Shell.
install_gnome_extension :: proc() -> (state: Gnome_Ext_State, ok: bool) {
	ext_dir, has_dir := gnome_ext_dir(context.temp_allocator)
	if !has_dir {
		return .Unchanged, false
	}
	state, ok = install_gnome_extension_files(ext_dir)
	if !ok {
		return .Unchanged, false
	}
	if !update_gsettings_list(GNOME_SHELL_SCHEMA, "enabled-extensions", GNOME_EXT_UUID, true) {
		return state, false
	}
	_ = update_gsettings_list(GNOME_SHELL_SCHEMA, "disabled-extensions", GNOME_EXT_UUID, false)
	if val, vok := read_gsettings(GNOME_SHELL_SCHEMA, "disable-user-extensions"); vok {
		if strings.trim_space(val) == "true" {
			_ = run_cmd_ok({"gsettings", "set", GNOME_SHELL_SCHEMA, "disable-user-extensions", "false"})
		}
	}
	_ = run_cmd_ok({"gnome-extensions", "enable", GNOME_EXT_UUID})
	return state, true
}

// remove_gnome_extension disables and removes omoji@omoji from GNOME Shell.
remove_gnome_extension :: proc() -> bool {
	_ = run_cmd_ok({"gnome-extensions", "disable", GNOME_EXT_UUID})
	_ = update_gsettings_list(GNOME_SHELL_SCHEMA, "enabled-extensions", GNOME_EXT_UUID, false)
	ext_dir, has_dir := gnome_ext_dir(context.temp_allocator)
	if !has_dir {
		return false
	}
	return remove_gnome_extension_files(ext_dir)
}

@(private)
write_file_if_changed :: proc(path, content: string) -> (changed: bool, ok: bool) {
	if existing, err := os.read_entire_file(path, context.temp_allocator); err == nil {
		same := string(existing) == content
		delete_temp(existing)
		if same {
			return false, true
		}
	}
	if os.write_entire_file(path, transmute([]byte)content) != nil {
		return false, false
	}
	return true, true
}

@(private)
read_gsettings :: proc(schema, key: string) -> (val: string, ok: bool) {
	state, stdout, stderr, err := run_cmd({"gsettings", "get", schema, key})
	defer delete_temp(stderr)
	if err != nil || state.exit_code != 0 {
		delete_temp(stdout)
		return "", false
	}
	return string(stdout), true
}

@(private)
update_gsettings_list :: proc(schema, key, item: string, add: bool) -> bool {
	raw, ok := read_gsettings(schema, key)
	if !ok {
		return false
	}
	updated: string
	parsed: bool
	if add {
		updated, parsed = gvariant_list_add(raw, item, context.temp_allocator)
	} else {
		updated, parsed = gvariant_list_remove(raw, item, context.temp_allocator)
	}
	if !parsed {
		return false
	}
	if updated == strings.trim_space(raw) {
		return true
	}
	return run_cmd_ok({"gsettings", "set", schema, key, updated})
}
