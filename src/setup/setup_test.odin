package setup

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
