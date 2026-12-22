local version = ZOI.VERSION or "1.13.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums: GitHub's archive of the release tag,
-- as upstream publishes no tarball of its own. Arch Linux has 1.13.3, from
-- git; no hash of a 1.13.3 tarball is published yet.
local sha512 =
	"261af9e02ad533bb6560e2711171812c7d92094db8b54eaa19b477ab68270e6d62b315e18d42527ca9c944e87f36f063d003d74aeb4829b21ecb96ab1b0c1ce7"

-- As Arch Linux builds it, split as Arch Linux splits it:
--   main: libxkbcommon, libxkbregistry, xkbcli and its tools (with the
--         evdev and Wayland ones), their manual pages and bash completion
--   x11:  libxkbcommon-x11 (keymaps from the X server, over XCB) and the
--         X11 tools, so Wayland-only systems do not need libxcb
--   docs: the API documentation (Doxygen, with its Graphviz diagrams;
--         Arch's libxkbcommon-doc)
-- Upstream's tests run as Arch Linux's check(), the X11 ones on the Xvfb
-- servers they start themselves (@main/xorg/xvfb, with xkbcomp).

-- First build: while true, the build goes without @main/graphviz and
-- @main/xorg/xvfb (both need this package, through GTK and Mesa and
-- through the X server, cycles among packages never published before): the
-- API documentation has no diagrams (HAVE_DOT = NO in the configured
-- Doxyfile) and the X11 tests are not run (meson test --no-suite x11).
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "libxkbcommon",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Keyboard handling library using XKB data",
	website = "https://xkbcommon.org/",
	git = "https://github.com/xkbcommon/libxkbcommon",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The xkbcommon contributors",
		website = "https://xkbcommon.org/",
	},
	sub_packages = { "main", "x11", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "xkbcli" },
		x11 = {},
		docs = {},
	},
	sub_provides = {
		main = { "libxkbcommon.so", "libxkbregistry.so" },
		x11 = { "libxkbcommon-x11.so" },
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libxkbcommon.so.0", "libxkbregistry.so.0" },
			hints = { dnf = "libxkbcommon", pacman = "libxkbcommon" },
		},
		x11 = {
			libs = { "libxkbcommon-x11.so.0" },
			hints = { dnf = "libxkbcommon-x11", pacman = "libxkbcommon-x11" },
		},
	},
	tags = { "c", "library", "keyboard", "xkb", "wayland", "x11" },
	sources = {
		{
			url = "https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/bison",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xorgproto",
					full_build_only("zoi:@main/graphviz"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					-- xkbcli's interactive-wayland and dump-keymap-wayland
					-- (an optional dependency in Arch Linux)
					"zoi:@core/wayland",
					"zoi:@core/xkeyboard-config",
				},
			},
			x11 = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/xorg/libxcb",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- the X11 tests' servers (Arch Linux's checkdepends)
			"zoi:@main/xorg/xkbcomp",
			full_build_only("zoi:@main/xorg/xvfb"),
		},
	},
})

local src = "libxkbcommon-xkbcommon-" .. version
-- What x11 takes from the installation (Arch Linux's _pick x11 list).
local x11_files = {
	"usr/lib/libxkbcommon-x11.so*",
	"usr/lib/pkgconfig/xkbcommon-x11.pc",
	"usr/lib/xkbcommon/xkbcli-*-x11",
	"usr/include/xkbcommon/xkbcommon-x11.h",
	"usr/share/man/man1/xkbcli-*-x11.1*",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable-docs=true",
			"-Denable-x11=true",
			"-Denable-wayland=true",
			"-Denable-bash-completion=true",
		})
		-- No diagrams without dot (the first build).
		if first_build then
			sh.run([[sed -i 's/^HAVE_DOT .*/HAVE_DOT = NO/' build/Doxyfile]])
		end
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(x11_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "x11" then
		files.keep(x11_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the X11 ones on Xvfb), then the staged xkbcli
		-- compiles a US keymap from the installed xkeyboard-config.
		-- (The first build has no Xvfb, so no X11 tests.)
		main = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				meson test -C build --print-errorlogs
			else
				meson test -C build --print-errorlogs --no-suite x11
			fi
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/lib/xkbcommon/xkbcli-compile-keymap" --layout us > keymap.txt
			grep -q 'xkb_keymap' keymap.txt
			rm keymap.txt
			test ! -e "$ROOT/usr/lib/libxkbcommon-x11.so.0"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xkbcommon xkbregistry
		]],
		x11 = [[
			test -e "$ROOT/usr/lib/libxkbcommon-x11.so.0"
			test -x "$ROOT/usr/lib/xkbcommon/xkbcli-interactive-x11"
			test -f "$ROOT/usr/include/xkbcommon/xkbcommon-x11.h"
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/libxkbcommon/html/index.html"
			# The diagrams Graphviz draws from doc/diagrams/*.dot (none on
			# the first build).
			if [ "$FIRST_BUILD" = 0 ]; then
				find "$ROOT/usr/share/doc/libxkbcommon/html" -name '*.svg' -o -name '*.png' | grep -q .
			fi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, FIRST_BUILD = first_build and "1" or "0" })
	end
	return true
end
