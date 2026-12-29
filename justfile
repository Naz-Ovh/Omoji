# omoji — Task Runner

src := "src"
bin := "omoji"
# odinfmt ships with ols; set ODINFMT to its path when it is not on PATH.
odinfmt := env("ODINFMT", "odinfmt")
# patchelf drops libm, which the Odin linker always adds; set PATCHELF when it is not on PATH.
patchelf := env("PATCHELF", "patchelf")
vet_flags := "-vet -vet-style -vet-semicolon -vet-tabs -vet-using-param -vet-nil-deref -vet-uninitialized -vet-atomic-access -disallow-do -warnings-as-errors"
collections := "-collection:onaz=vendors/onaz/lib"

# List available recipes.
default:
	@just --list

# Regenerate src/emoji/table_gen.odin from data/unicode/.
gen:
	mkdir -p build/tmp
	odin run tools/gen_emoji -out:build/tmp/gen_emoji {{collections}} -- data/unicode src/emoji/table_gen.odin

# Build the GNOME Shell module that Odin embeds in the executable.
gnome-extension:
	#!/usr/bin/env bash
	set -euo pipefail
	if [[ ! -x platforms/gnome/node_modules/.bin/rolldown || ! -x platforms/gnome/node_modules/.bin/tsc ]] ||
	   ! cmp -s platforms/gnome/package-lock.json platforms/gnome/node_modules/.omoji-package-lock; then
		npm --prefix platforms/gnome ci --ignore-scripts --no-audit --no-fund
		cp platforms/gnome/package-lock.json platforms/gnome/node_modules/.omoji-package-lock
	fi
	npm --prefix platforms/gnome run build

# Run the strict vet gate on the main package and every package below it.
check: gnome-extension
	#!/usr/bin/env bash
	set -euo pipefail
	odin check {{src}} {{collections}} {{vet_flags}}
	for pkg in $( { find {{src}} -mindepth 2 -name '*.odin' -printf '%h\n'; find tools -name '*.odin' -printf '%h\n' 2>/dev/null || true; } | sort -u); do
		odin check "$pkg" -no-entry-point {{collections}} {{vet_flags}}
	done

# Run every package's @(test) procedures; a leak or bad free fails the test.
test: gnome-extension
	#!/usr/bin/env bash
	set -euo pipefail
	mkdir -p build/tmp
	for pkg in $(find {{src}} -name '*_test.odin' -printf '%h\n' | sort -u); do
		name="${pkg//\//_}"
		odin test "$pkg" -out:"build/tmp/test_${name}" -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true {{collections}} {{vet_flags}}
	done

# Format all Odin sources in place using odinfmt.json.
fmt:
	{{odinfmt}} -w -config:odinfmt.json {{src}}

# Build a debug binary with tracking allocator support.
build: gnome-extension
	mkdir -p build
	odin build {{src}} -out:build/{{bin}} -debug {{collections}} {{vet_flags}}

# Build a minimal-footprint release binary.
release: gnome-extension
	mkdir -p build
	odin build {{src}} -out:build/{{bin}} -o:speed -lto:thin -min-link-libs -extra-linker-flags:"-Wl,--gc-sections,-s" {{collections}} {{vet_flags}}
	{{just_executable()}} unlink-libm build/{{bin}}

# Remove libm from a binary's library list; refuse when the binary calls libm.
unlink-libm path:
	#!/usr/bin/env bash
	set -euo pipefail
	if readelf --version-info --wide "{{path}}" | grep -q 'File: libm\.so'; then
		echo "error: {{path}} calls libm functions; remove those calls or keep libm linked" >&2
		exit 1
	fi
	{{patchelf}} --remove-needed libm.so.6 "{{path}}"

# Build and run the debug binary.
run *args: build
	./build/{{bin}} {{args}}

# Print release binary size to track footprint.
size: release
	ls -lh build/{{bin}}

# Build the release binary, install it to ~/.local/bin, and run `omoji setup`.
install: release
	mkdir -p ~/.local/bin
	install -m 0755 build/{{bin}} ~/.local/bin/{{bin}}
	~/.local/bin/{{bin}} setup
	@echo "installed ~/.local/bin/{{bin}}"

# Register or update the desktop shortcut via `omoji setup` (default: Super+E).
shortcut binding="<Super>e":
	if [ -x ~/.local/bin/{{bin}} ]; then ~/.local/bin/{{bin}} setup --binding "{{binding}}"; else ./build/{{bin}} setup --binding "{{binding}}"; fi

# Remove the desktop shortcut via `omoji setup --remove`.
shortcut-remove:
	if [ -x ~/.local/bin/{{bin}} ]; then ~/.local/bin/{{bin}} setup --remove; else ./build/{{bin}} setup --remove; fi

# Build Linux packages and installers into build/pkg/ using onaz:pack.
package: release
	rm -rf build/pkg
	mkdir -p build/tmp build/pkg
	odin run tools/pack_omoji -out:build/tmp/pack_omoji {{collections}} -- build/{{bin}} build/pkg

# Verify VERSION is valid SemVer, has a changelog, and is >= highest git tag.
check-version:
	./scripts/check-version.sh

# Remove build and packaging artifacts.
clean:
	rm -rf build dist

# Install the landing page's packages when the lockfile changed.
[private]
site-deps:
	#!/usr/bin/env bash
	set -euo pipefail
	if ! cmp -s docs/website/package-lock.json docs/website/node_modules/.omoji-package-lock; then
		npm --prefix docs/website ci --no-audit --no-fund
		cp docs/website/package-lock.json docs/website/node_modules/.omoji-package-lock
	fi

# Run the landing page locally and open it in the browser.
site: site-deps
	npm --prefix docs/website run dev -- --open

# Check the landing page and build it into docs/website/build/.
site-build: site-deps
	npm --prefix docs/website run check
	npm --prefix docs/website run build
