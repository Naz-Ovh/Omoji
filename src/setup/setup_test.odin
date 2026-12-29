package setup

import "core:os"
import "core:testing"

@(test)
test_detect_desktop :: proc(t: ^testing.T) {
	testing.expect_value(t, detect_desktop("ubuntu:GNOME", "ubuntu", "", "", ""), Desktop.Gnome)
	testing.expect_value(t, detect_desktop("GNOME", "", "", "", ""), Desktop.Gnome)
	testing.expect_value(t, detect_desktop("KDE", "plasma", "", "", ""), Desktop.Kde)
	testing.expect_value(t, detect_desktop("", "", "abc123", "", ""), Desktop.Hyprland)
	testing.expect_value(t, detect_desktop("Hyprland", "", "", "", ""), Desktop.Hyprland)
	testing.expect_value(t, detect_desktop("", "", "", "/run/user/1000/sway.sock", ""), Desktop.Sway)
	testing.expect_value(t, detect_desktop("", "", "", "", "/run/user/1000/niri.sock"), Desktop.Niri)
	testing.expect_value(t, detect_desktop("", "", "", "", ""), Desktop.Unknown)
}

@(test)
test_parse_desktop :: proc(t: ^testing.T) {
	d, ok := parse_desktop("auto")
	testing.expect(t, ok && d == .Unknown)
	d, ok = parse_desktop("GNOME")
	testing.expect(t, ok && d == .Gnome)
	d, ok = parse_desktop("plasma")
	testing.expect(t, ok && d == .Kde)
	d, ok = parse_desktop("hyprland")
	testing.expect(t, ok && d == .Hyprland)
	d, ok = parse_desktop("sway")
	testing.expect(t, ok && d == .Sway)
	d, ok = parse_desktop("niri")
	testing.expect(t, ok && d == .Niri)
	_, ok = parse_desktop("invalid-de")
	testing.expect(t, !ok)
}

@(test)
test_gvariant_list_add_and_remove :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	opaste := "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/opaste/"
	omoji := "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omoji/"

	s1, ok1 := gvariant_list_add("@as []", omoji, context.allocator)
	defer delete(s1)
	testing.expect(t, ok1)
	testing.expect_value(t, s1, "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omoji/']")

	existing := "['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/opaste/']"
	s2, ok2 := gvariant_list_add(existing, omoji, context.allocator)
	defer delete(s2)
	testing.expect(t, ok2)
	testing.expect_value(
		t,
		s2,
		"['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/opaste/', '/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/omoji/']",
	)

	// Adding twice is idempotent.
	s3, ok3 := gvariant_list_add(s2, omoji, context.allocator)
	defer delete(s3)
	testing.expect(t, ok3)
	testing.expect_value(t, s3, s2)

	// Removing omoji preserves opaste.
	s4, ok4 := gvariant_list_remove(s2, omoji, context.allocator)
	defer delete(s4)
	testing.expect(t, ok4)
	testing.expect_value(t, s4, existing)

	// Removing the last item yields "@as []".
	s5, ok5 := gvariant_list_remove(existing, opaste, context.allocator)
	defer delete(s5)
	testing.expect(t, ok5)
	testing.expect_value(t, s5, "@as []")
}

@(test)
test_parse_passwd_user :: proc(t: ^testing.T) {
	sample := "root:x:0:0:root:/root:/bin/bash\nbns:x:1000:1000:bns:/home/bns:/bin/bash\n"
	uid, home, ok := parse_passwd_user(sample, "bns")
	testing.expect(t, ok)
	testing.expect_value(t, uid, "1000")
	testing.expect_value(t, home, "/home/bns")

	_, _, missing := parse_passwd_user(sample, "nobody-here")
	testing.expect(t, !missing)
}

@(test)
test_gnome_extension_files_lifecycle :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	tmp_dir, err := os.make_directory_temp("", "omoji-ext-test-*", context.allocator)
	testing.expect_value(t, err, nil)
	defer {
		_ = os.remove_all(tmp_dir)
		delete(tmp_dir)
	}

	st1, ok1 := install_gnome_extension_files(tmp_dir)
	testing.expect(t, ok1)
	testing.expect_value(t, st1, Gnome_Ext_State.Installed)

	st2, ok2 := install_gnome_extension_files(tmp_dir)
	testing.expect(t, ok2)
	testing.expect_value(t, st2, Gnome_Ext_State.Unchanged)

	js_path, jerr := os.join_path({tmp_dir, "extension.js"}, context.temp_allocator)
	testing.expect_value(t, jerr, nil)
	testing.expect_value(t, os.write_entire_file(js_path, transmute([]byte)string("stale")), nil)

	st3, ok3 := install_gnome_extension_files(tmp_dir)
	testing.expect(t, ok3)
	testing.expect_value(t, st3, Gnome_Ext_State.Updated)

	testing.expect(t, remove_gnome_extension_files(tmp_dir))
	testing.expect(t, !os.exists(tmp_dir))
	testing.expect(t, remove_gnome_extension_files(tmp_dir))
}

@(test)
test_uninstall_user_files_and_purge :: proc(t: ^testing.T) {
	defer free_all(context.temp_allocator)
	root, err := os.make_directory_temp("", "omoji-uninst-test-*", context.allocator)
	testing.expect_value(t, err, nil)
	defer {
		_ = os.remove_all(root)
		delete(root)
	}

	home := concat_temp({root, "/home"})
	cfg_home := concat_temp({root, "/cfg"})
	data_home := concat_temp({root, "/data"})
	cache_home := concat_temp({root, "/cache"})

	dirs := [?]string{
		concat_temp({home, "/.local/bin"}),
		concat_temp({home, "/.local/opt/omoji"}),
		concat_temp({data_home, "/applications"}),
		concat_temp({data_home, "/icons/hicolor/scalable/apps"}),
		concat_temp({cfg_home, "/omoji"}),
		concat_temp({data_home, "/omoji"}),
		concat_temp({cache_home, "/omoji"}),
	}
	for d in dirs {
		derr := os.make_directory_all(d)
		testing.expect(t, derr == nil || derr == .Exist)
	}

	files := [?]string{
		concat_temp({home, "/.local/bin/omoji"}),
		concat_temp({home, "/.local/opt/omoji/omoji"}),
		concat_temp({data_home, "/applications/omoji.desktop"}),
		concat_temp({data_home, "/icons/hicolor/scalable/apps/omoji.svg"}),
		concat_temp({cfg_home, "/omoji/config.toml"}),
		concat_temp({data_home, "/omoji/usage.bin"}),
		concat_temp({cache_home, "/omoji/tiles.bin"}),
	}
	for f in files {
		testing.expect_value(t, os.write_entire_file(f, transmute([]byte)string("x")), nil)
	}

	testing.expect(t, remove_user_install(home, data_home))
	testing.expect(t, !os.exists(files[0]))
	testing.expect(t, !os.exists(concat_temp({home, "/.local/opt/omoji"})))
	testing.expect(t, !os.exists(files[2]))
	testing.expect(t, !os.exists(files[3]))

	// User config/data/cache stay intact until purge is called.
	testing.expect(t, os.exists(files[4]))
	testing.expect(t, os.exists(files[5]))
	testing.expect(t, os.exists(files[6]))

	testing.expect(t, purge_user_dirs(cfg_home, data_home, cache_home))
	testing.expect(t, !os.exists(concat_temp({cfg_home, "/omoji"})))
	testing.expect(t, !os.exists(concat_temp({data_home, "/omoji"})))
	testing.expect(t, !os.exists(concat_temp({cache_home, "/omoji"})))

	// Calling again is idempotent.
	testing.expect(t, !remove_user_install(home, data_home))
	testing.expect(t, !purge_user_dirs(cfg_home, data_home, cache_home))
}
