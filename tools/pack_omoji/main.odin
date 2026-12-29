package main

import "core:fmt"
import "core:os"
import "core:strings"
import "onaz:pack"
import pcore "onaz:pack/core"

@(private)
RAW_VERSION_FILE :: #load("../../VERSION", string)

@(private)
resolve_version :: proc() -> string {
	if val, ok := os.lookup_env("OMOJI_VERSION", context.temp_allocator); ok {
		trimmed := strings.trim_space(val)
		if len(trimmed) > 0 {
			return trimmed
		}
	}
	return strings.trim_space(RAW_VERSION_FILE)
}

TARBALL_INSTALL_SH :: `#!/bin/sh
set -e
DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
mkdir -p "$HOME/.local/bin"
install -m 0755 "$DIR/omoji" "$HOME/.local/bin/omoji"
"$HOME/.local/bin/omoji" setup
`

DEB_POSTINST :: `#!/bin/sh
omoji setup || true
`

DEB_PRERM :: `#!/bin/sh
omoji setup --remove || true
`

PACMAN_INSTALL :: `post_install() {
  omoji setup || true
}

post_upgrade() {
  omoji setup || true
}

pre_remove() {
  omoji setup --remove || true
}
`

// run_pack builds Linux packages and installers with automatic post-install `omoji setup`.
@(private)
run_pack :: proc() -> int {
	binary_path := "build/omoji"
	out_dir := "build/pkg"
	if len(os.args) >= 2 {
		binary_path = os.args[1]
	}
	if len(os.args) >= 3 {
		out_dir = os.args[2]
	}

	formats := [?]pack.Linux_Format{.Deb, .Rpm, .Pacman, .Tar, .Run, .Bash_Script}
	categories := [?]string{"Utility", "Accessories"}
	keywords := [?]string{"emoji", "picker", "wayland", "unicode"}
	binaries := [?]pack.Source_File{
		{rel_path = "omoji", src_path = binary_path, part = "App", executable = true},
	}
	extra_files := [?]pack.Source_File{
		{
			rel_path   = "install.sh",
			data       = transmute([]u8)string(TARBALL_INSTALL_SH),
			part       = "App",
			executable = true,
		},
	}
	bin_links := [?]pack.Bin_Link{
		{name = "omoji", target_rel = "omoji"},
	}
	deb_depends := [?]string{
		"libxkbcommon0",
		"libfreetype6",
		"libharfbuzz0b",
		"libfontconfig1",
	}
	rpm_requires := [?]string{"libxkbcommon", "freetype", "harfbuzz", "fontconfig"}
	pacman_depends := [?]string{"libxkbcommon", "freetype2", "harfbuzz", "fontconfig"}

	app_ver := resolve_version()
	cfg := pack.Config{
		name         = "omoji",
		id           = "omoji",
		version      = app_ver,
		release      = 1,
		summary      = "Fast keyboard-driven Wayland emoji picker",
		description  = "Keyboard-first Wayland emoji picker written in Odin with no background daemon, <= 20 ms first frame, and 0% idle CPU.",
		license      = "MIT",
		section      = "utils",
		generic_name = "Emoji Picker",
		categories   = categories[:],
		keywords     = keywords[:],
		wm_class     = "omoji",
		out_dir      = out_dir,
		linux        = pack.Linux_Config{
			out_dir          = out_dir,
			arch             = pack.host_arch(),
			formats          = formats[:],
			binaries         = binaries[:],
			extra_files      = extra_files[:],
			bin_links        = bin_links[:],
			desktop_exec     = "omoji",
			deb_depends      = deb_depends[:],
			rpm_requires     = rpm_requires[:],
			pacman_depends   = pacman_depends[:],
			post_install_cmd = "omoji setup",
			manifest_file    = "linux-manifest.json",
		},
		script       = pack.Script_Config{
			bash = pack.Bash_Script_Config{
				out_dir              = out_dir,
				file_name            = "install.sh",
				download_base_url    = "https://github.com/Naz-Ovh/Omoji/releases/latest/download",
				version_url_template = "https://github.com/Naz-Ovh/Omoji/releases/download/v{version}",
				manifest_file        = "linux-manifest.json",
				post_install_cmd     = "omoji setup",
			},
		},
	}

	report, err := pack.run_linux(&cfg)
	if err != .None {
		fmt.eprintfln("pack_omoji: failed: %v", err)
		return 1
	}
	defer pack.run_report_destroy(&report)

	manifest_path := fmt.tprintf("%s/linux-manifest.json", strings.trim_right(out_dir, "/\\"))
	glibc := read_manifest_glibc(manifest_path)

	for art in report.artifacts {
		res := art.result
		top_ver := fmt.tprintf("%s-%s", app_ver, res.build_id)
		sha := res.sha256
		if art.label == "deb" {
			new_sha, new_size, ok := inject_deb_scripts(res.path)
			if !ok {
				fmt.eprintfln("pack_omoji: failed to inject deb postinst/prerm")
				return 1
			}
			meta := pcore.Artifact_Meta{
				file    = res.file_name,
				version = res.version,
				sha256  = new_sha,
				size    = new_size,
			}
			if pcore.manifest_upsert(out_dir, "linux-manifest.json", top_ver, glibc, pack.host_arch(), "deb", meta) != .None {
				fmt.eprintfln("pack_omoji: failed to update manifest for deb")
				return 1
			}
			sha = new_sha
		} else if art.label == "pacman" {
			new_sha, new_size, ok := inject_pacman_install(res.path)
			if !ok {
				fmt.eprintfln("pack_omoji: failed to inject pacman .INSTALL")
				return 1
			}
			meta := pcore.Artifact_Meta{
				file    = res.file_name,
				version = res.version,
				sha256  = new_sha,
				size    = new_size,
			}
			if pcore.manifest_upsert(out_dir, "linux-manifest.json", top_ver, glibc, pack.host_arch(), "pacman", meta) != .None {
				fmt.eprintfln("pack_omoji: failed to update manifest for pacman")
				return 1
			}
			sha = new_sha
		}
		if len(sha) > 12 {
			sha = sha[:12]
		}
		fmt.printfln("%-10s %s (sha256:%s...)", art.label, res.path, sha)
	}
	if len(report.script_path) > 0 {
		fmt.printfln("%-10s %s", "install.sh", report.script_path)
	}
	return 0
}

@(private)
inject_deb_scripts :: proc(deb_path: string) -> (sha: string, size: u64, ok: bool) {
	tmp_dir, t_err := os.make_directory_temp("", "omoji-deb-*", context.allocator)
	if t_err != nil {
		return "", 0, false
	}
	defer {
		_ = os.remove_all(tmp_dir)
		delete(tmp_dir)
	}
	if !run_cmd_ok({"dpkg-deb", "-R", deb_path, tmp_dir}) {
		return "", 0, false
	}
	postinst_path := fmt.tprintf("%s/DEBIAN/postinst", tmp_dir)
	prerm_path := fmt.tprintf("%s/DEBIAN/prerm", tmp_dir)
	if pcore.write_file_atomic(postinst_path, transmute([]u8)string(DEB_POSTINST), true) != .None {
		return "", 0, false
	}
	if pcore.write_file_atomic(prerm_path, transmute([]u8)string(DEB_PRERM), true) != .None {
		return "", 0, false
	}
	if !run_cmd_ok({"dpkg-deb", "-b", tmp_dir, deb_path}) {
		return "", 0, false
	}
	return hash_file(deb_path)
}

@(private)
inject_pacman_install :: proc(pkg_path: string) -> (sha: string, size: u64, ok: bool) {
	tmp_dir, t_err := os.make_directory_temp("", "omoji-pac-*", context.allocator)
	if t_err != nil {
		return "", 0, false
	}
	defer {
		_ = os.remove_all(tmp_dir)
		delete(tmp_dir)
	}
	abs_pkg, a_err := os.get_absolute_path(pkg_path, context.temp_allocator)
	if a_err != nil {
		return "", 0, false
	}
	if !run_cmd_ok({"tar", "--zstd", "-xf", abs_pkg, "-C", tmp_dir}) {
		return "", 0, false
	}
	install_path := fmt.tprintf("%s/.INSTALL", tmp_dir)
	if pcore.write_file_atomic(install_path, transmute([]u8)string(PACMAN_INSTALL), false) != .None {
		return "", 0, false
	}
	if !run_cmd_ok({"sh", "-c", `cd "$1" && tar --zstd -cf "$2" $(ls -A)`, "_", tmp_dir, abs_pkg}) {
		return "", 0, false
	}
	return hash_file(pkg_path)
}

@(private)
hash_file :: proc(path: string) -> (sha: string, size: u64, ok: bool) {
	data, err := os.read_entire_file(path, context.temp_allocator)
	if err != nil {
		return "", 0, false
	}
	hex, h_err := pcore.sha256_hex(data, context.temp_allocator)
	if h_err != .None {
		return "", 0, false
	}
	return hex, u64(len(data)), true
}

@(private)
read_manifest_glibc :: proc(path: string) -> string {
	data, err := os.read_entire_file(path, context.temp_allocator)
	if err != nil {
		return "2.34"
	}
	key := `"glibc": "`
	s := string(data)
	idx := strings.index(s, key)
	if idx < 0 {
		return "2.34"
	}
	rest := s[idx + len(key):]
	end := strings.index_byte(rest, '"')
	if end <= 0 {
		return "2.34"
	}
	return rest[:end]
}

@(private)
run_cmd_ok :: proc(argv: []string) -> bool {
	state, stdout, stderr, err := os.process_exec(os.Process_Desc{command = argv}, context.temp_allocator)
	defer {
		if len(stdout) > 0 {
			delete(stdout, context.temp_allocator)
		}
		if len(stderr) > 0 {
			delete(stderr, context.temp_allocator)
		}
	}
	return err == nil && state.exit_code == 0
}

main :: proc() {
	code := run_pack()
	if code != 0 {
		os.exit(code)
	}
}
