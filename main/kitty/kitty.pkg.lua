local version = ZOI.VERSION or "0.51.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, checked against its signature (Kovid Goyal's
-- key, as in Arch Linux's validpgpkeys; keys/pgp/, from
-- calibre-ebook.com/signatures/kovid.gpg, which the release notes name).
-- The hash matches Gentoo's Manifest (sha512).
local sha512 =
	"32c8d4a9bb6499449dca4d66d22a76fca1b47d62044ab146af83a403acd378377ac3d6afb7bf841a059e83ead38c31a707275d79f155ca7acf4340bf4f77fdcd"
local signing_keys = { "3CE1780F78DD88DF45194FD706BC317B515ACE7C" }

-- kitty, built as Arch Linux builds it with `setup.py linux-package` (no
-- update checks, no LTO): the C core with its GLFW backends for Wayland
-- and X11, the Python side and the kittens in Go (the modules go.sum pins,
-- fetched in prepare() so the build is offline, with Arch's GOFLAGS), its
-- shaders compiled with slangc (main/shader-slang), on the system SIMDe,
-- librsync, xxHash, Little CMS, libxkbcommon, Wayland, fontconfig,
-- FreeType, HarfBuzz, Cairo, libpng, OpenSSL and D-Bus; libcanberra (the
-- bell sound) and libGL are loaded at run time. Symbols Nerd Font Mono
-- (main/fonts/ttf-nerd-fonts-symbols:mono) is bundled at build time, as
-- Arch does. Its graphics and keyboard protocols are part of the core.
-- The documentation: the release tarball carries upstream's Sphinx build
-- (HTML and man pages), which is installed as it is, so Sphinx and its
-- theme are not needed. The completions come from `kitten __complete__`
-- and the default kitty.conf from the docs, as Arch does.
-- Upstream's tests run in test(), without the ones Gentoo skips for
-- needing a full session (cgroups, utmp, a login shell, SSH); the image
-- tests that compare with Pillow skip themselves (Pillow is not packaged).
-- Split as Arch Linux: main (kitty), terminfo (the xterm-kitty entry,
-- compiled with tic, for hosts reached over SSH too) and shell-integration
-- (the scripts kitty injects into bash, zsh and fish).

metadata({
	name = "kitty",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Modern, hackable, featureful, OpenGL-based terminal emulator",
	long_description = [[
kitty is a terminal that draws with the graphics card.

- Has tabs, and arranges several windows next to each other in different layouts
- Shows pictures in the terminal
- Supports ligatures, emoji and Unicode
- Can be controlled from scripts, also over SSH
- Comes with small programs, called kittens, for example to show pictures and to compare files

Its settings are in a text file, `kitty.conf`.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/kovidgoyal/kitty/v" .. version .. "/docs/screenshots/screenshot.png", caption = "Several windows in one tab" },
	},
	categories = { "utilities", "develop" },
	website = "https://sw.kovidgoyal.net/kitty/",
	git = "https://github.com/kovidgoyal/kitty",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kovid Goyal and the kitty contributors",
		website = "https://github.com/kovidgoyal/kitty",
	},
	bins = { "kitty", "kitten" },
	-- main: kitty, kitten, /usr/lib/kitty, the desktop files, icons,
	-- completions and documentation
	-- terminfo: /usr/share/terminfo/x/xterm-kitty
	-- shell-integration: /usr/lib/kitty/shell-integration
	sub_packages = { "main", "terminfo", "shell-integration" },
	main_subs = { "main" },
	sub_bins = {
		main = { "kitty", "kitten" },
		terminfo = {},
		["shell-integration"] = {},
	},
	scope = "system",
	-- System scope only: kitty finds its Python code, shaders and kittens
	-- under the /usr/lib/kitty it was packaged for.
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "kitty" },
			hints = { dnf = "kitty", pacman = "kitty", apt = "kitty" },
		},
		terminfo = {
			files = { "/usr/share/terminfo/x/xterm-kitty" },
			hints = { dnf = "kitty-terminfo", pacman = "kitty-terminfo", apt = "kitty-terminfo" },
		},
		["shell-integration"] = {
			hints = { dnf = "kitty-shell-integration", pacman = "kitty-shell-integration", apt = "kitty-shell-integration" },
		},
	},
	tags = { "c", "python", "go", "terminal", "terminal-emulator", "wayland", "x11", "gpu" },
	sources = {
		{
			url = "https://github.com/kovidgoyal/kitty/releases/download/v" .. version .. "/kitty-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/ncurses",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/fonts/ttf-nerd-fonts-symbols:mono",
					"zoi:@main/libglvnd",
					"zoi:@main/librsync:dev",
					"zoi:@main/shader-slang",
					"zoi:@main/simde",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/lcms2",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/openssl",
					"zoi:@core/python",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/kitty:shell-integration",
					"zoi:@main/kitty:terminfo",
					"zoi:@main/libglvnd",
					"zoi:@main/librsync",
				},
				optional = {
					"zoi:@main/imagemagick: viewing images with icat",
					"zoi:@core/python/pygments: syntax highlighting in kitten diff",
					"zoi:@core/libcanberra: playing a sound on the terminal bell",
					"zoi:@main/shader-slang: custom shaders",
				},
			},
			terminfo = {
				required = {
					"zoi:@core/ncurses",
				},
			},
			["shell-integration"] = {
				required = {
					"zoi:@core/python",
				},
				optional = {
					"zoi:@core/bash: bash integration",
					"zoi:@main/zsh: zsh integration",
					"zoi:@main/fish: fish integration",
				},
			},
		},
	},
})

local src = "kitty-" .. version

-- The variables every step needs: the Go modules in the build directory,
-- and Arch Linux's GOFLAGS and cgo flags.
local go_env = [[
	export GOPATH="$PWD/gopath"
	export GOMODCACHE="$GOPATH/pkg/mod"
	export GOFLAGS="-buildmode=pie -trimpath -ldflags=-linkmode=external -mod=readonly -modcacherw"
	export CGO_CPPFLAGS="${CPPFLAGS:-}"
	export CGO_CFLAGS="${CFLAGS:-}"
	export CGO_CXXFLAGS="${CXXFLAGS:-}"
	export CGO_LDFLAGS="${LDFLAGS:-}"
]]

function prepare()
	-- The Go modules go.sum pins, fetched and verified once for every
	-- sub-package's run.
	once.run("prepared", function()
		sh.run(go_env .. [[
			cd "$SRC"
			go mod download
			go mod verify
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(go_env .. [[
			export GOPROXY=off
			cd "$SRC"
			# As Fedora: no -Werror, which fails on a GCC format-truncation
			# warning that _FORTIFY_SOURCE brings up.
			python3 setup.py linux-package \
				--update-check-interval=0 \
				--ignore-compiler-warnings \
				--disable-link-time-optimization \
				--verbose
			# The launcher in the source tree, for upstream's tests.
			python3 setup.py build-launcher \
				--update-check-interval=0 \
				--ignore-compiler-warnings \
				--disable-link-time-optimization
			# As Arch Linux: completions from kitten (the ones in
			# shell-integration/ are older and miss some).
			mkdir -p ../kitty-completions
			linux-package/bin/kitten __complete__ setup bash > ../kitty-completions/kitty
			linux-package/bin/kitten __complete__ setup fish > ../kitty-completions/kitty.fish
			linux-package/bin/kitten __complete__ setup zsh > ../kitty-completions/_kitty
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local scripts = {
		main = [[
			mkdir -p "$ROOT/usr"
			cp -r "$SRC/linux-package/." "$ROOT/usr/"
			install -Dm644 kitty-completions/kitty "$ROOT/usr/share/bash-completion/completions/kitty"
			install -Dm644 kitty-completions/kitty.fish "$ROOT/usr/share/fish/vendor_completions.d/kitty.fish"
			install -Dm644 kitty-completions/_kitty "$ROOT/usr/share/zsh/site-functions/_kitty"
			install -Dm644 "$ROOT/usr/share/icons/hicolor/256x256/apps/kitty.png" "$ROOT/usr/share/pixmaps/kitty.png"
			# In the terminfo and shell-integration sub-packages.
			rm -r "$ROOT/usr/share/terminfo" "$ROOT/usr/lib/kitty/shell-integration"
			install -Dm644 "$SRC"/docs/_build/html/_downloads/*/kitty.conf "$ROOT/usr/share/doc/kitty/kitty.conf"
		]],
		terminfo = [[
			mkdir -p "$ROOT/usr/share/terminfo"
			tic -x -o "$ROOT/usr/share/terminfo" "$SRC/terminfo/kitty.terminfo"
		]],
		["shell-integration"] = [[
			mkdir -p "$ROOT/usr/lib/kitty"
			cp -r "$SRC/shell-integration" "$ROOT/usr/lib/kitty/"
		]],
	}
	sh.run(scripts[sub], { SRC = src })

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Python and Go), without those Gentoo skips for
		-- needing a full session; then the staged kitty: its version, a
		-- kitten, the bundled font, the man page and the GLFW modules for
		-- both window systems.
		main = go_env .. [[
			export GOPROXY=off
			export HOME="$(mktemp -d "$PWD/kitty-home.XXXXXX")"
			export KITTY_CONFIG_DIRECTORY="$HOME"
			(
				cd "$SRC"
				rm -f kitty_tests/child.py kitty_tests/crypto.py kitty_tests/remote_control.py \
					kitty_tests/file_transmission.py kitty_tests/sessions.py kitty_tests/utmp.py \
					kitty_tests/shell_integration.py kitty_tests/ssh.py \
					tools/utils/tpmfile_test.go tools/watch/api_test.go \
					tools/utils/machine_id/api_test.go
				./kitty/launcher/kitty +launch test.py
			)

			K="$ROOT/usr/bin/kitty"
			"$K" --version | grep -qF "kitty $VER"
			"$ROOT/usr/bin/kitten" --version | grep -qF "$VER"
			test "$("$K" +runpy 'print(40 + 2)')" = 42
			test -s "$ROOT/usr/lib/kitty/fonts/SymbolsNerdFontMono-Regular.ttf"
			ls "$ROOT"/usr/lib/kitty/kitty/glfw-wayland.so "$ROOT"/usr/lib/kitty/kitty/glfw-x11.so >/dev/null
			ls "$ROOT"/usr/lib/kitty/shaders/* >/dev/null
			test -s "$ROOT/usr/share/man/man1/kitty.1"
			test -s "$ROOT/usr/share/doc/kitty/kitty.conf"
			test -s "$ROOT/usr/share/applications/kitty.desktop"
			rm -rf "$HOME"
		]],
		terminfo = [[
			infocmp -A "$ROOT/usr/share/terminfo" xterm-kitty | grep -q 'xterm-kitty'
		]],
		["shell-integration"] = [[
			for f in bash/kitty.bash zsh/kitty-integration fish/vendor_conf.d/kitty-shell-integration.fish; do
				test -s "$ROOT/usr/lib/kitty/shell-integration/$f"
			done
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
