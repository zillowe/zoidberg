local version = ZOI.VERSION or "1.33.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512) for GitLab's archive of the release
-- tag. Arch Linux builds the signed tag from git, which needs a checkout;
-- the archive itself is not signed.
local sha512 =
	"4858f4c28f41f25e69bb616357d3a0aee9755b7a8faf689038d6d9e30eb38e6d959332ccf4c6ff94eadeb729a4bfe9106728169fe4c3994435c38e92fb3617f3"

-- As Arch Linux builds it (libwacom, mtdev, Lua plugins, the udev helpers and
-- the device quirks), split as Arch Linux splits it:
--   main:  libinput.so, its headers, the udev rules and helpers, the quirks
--   tools: the libinput command and its tools in /usr/lib/libinput (debug-
--          events, list-devices, record, replay, measure, analyze), their
--          manual pages and zsh completion
--   debug-gui: libinput debug-gui (GTK 4, on Wayland and X11), in Arch
--          Linux's libinput-tools; its own sub-package here so the other
--          tools need no GTK
-- Not built: the documentation, as Arch Linux.

metadata({
	name = "libinput",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Input device management and event handling library",
	website = "https://wayland.freedesktop.org/libinput/doc/latest/",
	git = "https://gitlab.freedesktop.org/libinput/libinput",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Hutterer and the libinput contributors",
		website = "https://wayland.freedesktop.org/libinput/doc/latest/",
	},
	sub_packages = { "main", "tools", "debug-gui" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		tools = { "libinput" },
		["debug-gui"] = {},
	},
	sub_provides = {
		main = { "libinput.so" },
		tools = {},
		["debug-gui"] = {},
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
			libs = { "libinput.so.10" },
			hints = { dnf = "libinput", pacman = "libinput" },
		},
		tools = {
			commands = { "libinput" },
			hints = { dnf = "libinput-utils", pacman = "libinput-tools" },
		},
	},
	tags = { "c", "library", "input", "wayland" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/libinput/libinput/-/archive/"
					.. version
					.. "/libinput-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/3e/libinput-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the unit tests
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/lua",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- libudev, and libsystemd for the tests
					"zoi:@core/systemd:libs",
					"zoi:@core/systemd",
					"zoi:@core/valgrind",
					-- the debug GUI
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/libevdev",
					"zoi:@main/libwacom",
					"zoi:@main/mtdev",
					-- the tests of the Python tools
					"zoi:@core/python/pytest",
					"zoi:@core/python/pyyaml",
					"zoi:@main/python/libevdev",
					"zoi:@main/python/pyudev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/lua",
					"zoi:@core/systemd:libs",
					"zoi:@main/libevdev",
					"zoi:@main/libwacom",
					"zoi:@main/mtdev",
				},
				optional = {
					"zoi:@main/libinput:tools:debug utilities",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/python/pyyaml",
					"zoi:@core/systemd:libs",
					"zoi:@main/libevdev",
					"zoi:@main/libinput",
					"zoi:@main/python/libevdev",
					"zoi:@main/python/pyudev",
				},
				optional = {
					"zoi:@main/libinput:debug-gui:libinput debug-gui",
				},
			},
			["debug-gui"] = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/libevdev",
					"zoi:@main/libinput",
					"zoi:@main/libinput:tools",
				},
			},
		},
	},
})

local src = "libinput-" .. version
-- What tools takes from the installation (Arch Linux's _pick list).
local tools_files = {
	"usr/bin",
	"usr/lib/libinput",
	"usr/share/man",
	"usr/share/zsh",
}
local debug_gui_files = {
	"usr/lib/libinput/libinput-debug-gui",
	"usr/share/man/man1/libinput-debug-gui.1*",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocumentation=false",
			"-Ddebug-gui=true",
			"-Dtests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(tools_files)
	elseif sub == "tools" then
		files.keep(tools_files)
		files.remove(debug_gui_files)
	elseif sub == "debug-gui" then
		files.keep(debug_gui_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(); the device tests need
		-- /dev/uinput and root, and skip without them), then the staged
		-- library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libinput.so.10"
			readelf -d "$ROOT/usr/lib/libinput.so.10" | grep -q 'libwacom'
			ls "$ROOT"/usr/share/libinput/*.quirks >/dev/null
			ls "$ROOT"/usr/lib/udev/rules.d/*libinput*.rules >/dev/null
			test ! -e "$ROOT/usr/bin/libinput"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libinput)" = "$VER"
		]],
		-- The staged command finds its tools in /usr/lib/libinput.
		tools = [[
			test "$(LD_LIBRARY_PATH="$PWD/build" "$ROOT/usr/bin/libinput" --version)" = "$VER"
			test -x "$ROOT/usr/lib/libinput/libinput-list-devices"
			test -f "$ROOT/usr/lib/libinput/libinput-record" -o -f "$ROOT/usr/lib/libinput/libinput-replay"
			ls "$ROOT"/usr/share/man/man1/libinput.1* >/dev/null
			test ! -e "$ROOT/usr/lib/libinput/libinput-debug-gui"
		]],
		-- The GUI needs a display: check that it links GTK 4.
		["debug-gui"] = [[
			g="$ROOT/usr/lib/libinput/libinput-debug-gui"
			test -x "$g"
			readelf -d "$g" | grep -qF '[libgtk-4.so.1]'
			ls "$ROOT"/usr/share/man/man1/libinput-debug-gui.1* >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
