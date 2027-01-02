local version = ZOI.VERSION or "1.13.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as upstream publishes no tarball of
-- its own; hashed from a download (Arch Linux builds the git tag).
local sha512 =
	"e7b17bf1ad7d1ad89df8dc29266c880ea4ae2aa129210c841a137827134547e2cea7034435bfcd8334f102c8042293928a191e91944e0327665b8388bc9556bd"

-- As Arch Linux builds it, split as Arch Linux splits it:
--   main: libxkbcommon, libxkbregistry, xkbcli and its tools (with the
--         evdev and Wayland ones), their manual pages and bash completion
--   x11:  libxkbcommon-x11 (keymaps from the X server, over XCB) and the
--         X11 tools, so Wayland-only systems do not need libxcb
--   docs: the API documentation (Doxygen, with its Graphviz diagrams;
--         Arch's libxkbcommon-doc)
-- Upstream's tests run as Arch Linux's check(), the X11 ones on the Xvfb
-- servers they start themselves (@main/xorg/xvfb, with setxkbmap
-- and xkbcomp).

metadata({
	name = "libxkbcommon",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Keyboard handling library using XKB data",
	website = "https://xkbcommon.org/",
	git = "https://github.com/xkbcommon/libxkbcommon",
	-- As the LICENSE file lists them for the sources.
	license = "HPND AND HPND-sell-variant AND ISC AND MIT AND MIT-open-group",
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
					"zoi:@main/graphviz",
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
			"zoi:@main/xorg/setxkbmap",
			"zoi:@main/xorg/xkbcomp",
			"zoi:@main/xorg/xvfb",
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
		main = [[
			meson test -C build --print-errorlogs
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
			# The diagrams Graphviz draws from doc/diagrams/*.dot.
			find "$ROOT/usr/share/doc/libxkbcommon/html" -name '*.svg' -o -name '*.png' | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
