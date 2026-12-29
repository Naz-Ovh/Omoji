package main

@(require) import "core:mem"
import "core:os"
import "core:strings"
import clio "onaz:clio"

import "picker"
import "setup"

@(private)
CONFIG_VERSION :: #config(OMOJI_VERSION, "")
@(private)
RAW_VERSION_FILE :: #load("../VERSION", string)

@(private)
app_version :: proc() -> string {
	if len(CONFIG_VERSION) > 0 {
		return strings.trim_space(CONFIG_VERSION)
	}
	return strings.trim_space(RAW_VERSION_FILE)
}

// run_app parses CLI flags with zero heap allocations and dispatches subcommands.
@(private)
run_app :: proc() -> int {
	de_choices := [?]string{"auto", "gnome", "kde", "hyprland", "sway", "niri"}
	setup_flags := [?]clio.Flag{
		{
			name          = "binding",
			short         = 'b',
			kind          = .String,
			value_name    = "ACCEL",
			default_value = setup.DEFAULT_BINDING,
			help          = "Shortcut binding (default: <Super>e)",
		},
		{
			name       = "command",
			short      = 'c',
			kind       = .String,
			value_name = "PATH",
			help       = "Path to omoji executable (default: current binary)",
		},
		{
			name          = "de",
			kind          = .String,
			value_name    = "NAME",
			default_value = "auto",
			choices       = de_choices[:],
			help          = "Desktop environment override",
		},
		{
			name  = "remove",
			short = 'r',
			kind  = .Bool,
			help  = "Remove omoji shortcut integration",
		},
	}
	uninstall_flags := [?]clio.Flag{
		{
			name  = "purge",
			short = 'p',
			kind  = .Bool,
			help  = "Also remove config, usage history, and caches",
		},
		{
			name          = "de",
			kind          = .String,
			value_name    = "NAME",
			default_value = "auto",
			choices       = de_choices[:],
			help          = "Desktop environment override",
		},
	}
	subcommands := [?]clio.Command{
		{
			name  = "setup",
			about = "Configure OS/desktop shortcut integration for omoji",
			flags = setup_flags[:],
		},
		{
			name  = "uninstall",
			about = "Remove omoji, its desktop shortcut, and GNOME extension",
			flags = uninstall_flags[:],
		},
	}
	cmd := clio.Command{
		name        = "omoji",
		version     = app_version(),
		about       = "Fast Wayland emoji picker",
		subcommands = subcommands[:],
	}
	slots: [16]clio.Match_Value
	pos_buf: [8]string
	args := os.args[1:] if len(os.args) > 1 else nil
	res, err := clio.parse_command_into(&cmd, args, slots[:], pos_buf[:])

	#partial switch err.kind {
	case .None:
		if sub, has_sub := clio.match_subcommand(&res); has_sub {
			if sub == "setup" {
				binding, _ := clio.match_string(&res, "binding")
				command, _ := clio.match_string(&res, "command")
				de, _ := clio.match_string(&res, "de")
				remove := clio.match_bool(&res, "remove")
				return setup.run(setup.Options{
					binding = binding,
					command = command,
					de      = de,
					remove  = remove,
				})
			}
			if sub == "uninstall" {
				de, _ := clio.match_string(&res, "de")
				purge := clio.match_bool(&res, "purge")
				return setup.uninstall(setup.Uninstall_Options{
					de    = de,
					purge = purge,
				})
			}
		}
		return picker.run()
	case .Help_Requested:
		sb := strings.builder_make()
		defer strings.builder_destroy(&sb)
		target := res.command if res.command != nil else &cmd
		clio.write_help(&sb, target)
		_, _ = os.write_string(os.stdout, strings.to_string(sb))
		return 0
	case .Version_Requested:
		_, _ = os.write_string(os.stdout, cmd.name)
		_, _ = os.write_string(os.stdout, " ")
		_, _ = os.write_string(os.stdout, cmd.version)
		_, _ = os.write_string(os.stdout, "\n")
		return 0
	case:
		_, _ = os.write_string(os.stderr, "omoji: ")
		_, _ = os.write_string(os.stderr, err.message)
		_, _ = os.write_string(os.stderr, "\n")
		if len(err.suggestion) > 0 {
			_, _ = os.write_string(os.stderr, "did you mean ")
			_, _ = os.write_string(os.stderr, err.suggestion)
			_, _ = os.write_string(os.stderr, "?\n")
		}
		return 2
	}
}

main :: proc() {
	code: int
	when ODIN_DEBUG {
		track: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track, context.allocator)
		context.allocator = mem.tracking_allocator(&track)
		code = run_app()
		for _, entry in track.allocation_map {
			_, _ = os.write_string(os.stderr, "omoji leak: ")
			write_i64_stderr(i64(entry.size))
			_, _ = os.write_string(os.stderr, " bytes at ")
			_, _ = os.write_string(os.stderr, entry.location.file_path)
			_, _ = os.write_string(os.stderr, ":")
			write_i64_stderr(i64(entry.location.line))
			_, _ = os.write_string(os.stderr, "\n")
		}
		if len(track.bad_free_array) > 0 {
			_, _ = os.write_string(os.stderr, "omoji bad free count: ")
			write_i64_stderr(i64(len(track.bad_free_array)))
			_, _ = os.write_string(os.stderr, "\n")
		}
		mem.tracking_allocator_destroy(&track)
	} else {
		code = run_app()
	}
	if code != 0 {
		os.exit(code)
	}
}

@(private)
write_i64_stderr :: proc(v: i64) {
	buf: [24]u8
	i := len(buf)
	n := v
	neg := n < 0
	if neg {
		n = -n
	}
	if n == 0 {
		i -= 1
		buf[i] = '0'
	} else {
		for n > 0 {
			i -= 1
			buf[i] = u8('0' + n % 10)
			n /= 10
		}
	}
	if neg {
		i -= 1
		buf[i] = '-'
	}
	_, _ = os.write(os.stderr, buf[i:])
}
