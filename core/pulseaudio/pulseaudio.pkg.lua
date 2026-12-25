local version = ZOI.VERSION or "17.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest. Upstream publishes no signature.
local sha512 =
	"be0aec46204d9c9188a796fbe41b4cf6f0f5e6b16fa08ce359b8f0f51253f0ade364b89448bbf5faa2af7e59deb6c72194734c3233944250dcfd4f31968a5e97"

-- The PulseAudio client side only, as Rocky Linux 10 builds it (daemon=false:
-- the sound server is PipeWire's, as on Rocky and Arch Linux): libpulse,
-- libpulse-simple and the GLib main loop, the pactl, pacat and padsp tools,
-- split as Rocky's pulseaudio-libs, pulseaudio-libs-glib2, pulseaudio-libs-
-- devel and pulseaudio-utils. With X11 (the server's address on the root window,
-- through libxcb in libpulsecommon and pax11publish; libX11, libICE, libSM
-- and libXtst are for daemon modules only).
-- With asyncns (@main/libasyncns, as Arch Linux), so libpulsecommon's
-- socket client resolves server host names without blocking; padsp's
-- preload path is Arch Linux's.

metadata({
	name = "pulseaudio",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "PulseAudio client libraries and tools (libpulse, pactl, pacat, padsp)",
	website = "https://www.freedesktop.org/wiki/Software/PulseAudio/",
	git = "https://gitlab.freedesktop.org/pulseaudio/pulseaudio",
	-- As Rocky Linux: the libraries are LGPL, the tools GPL.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering, Pierre Ossman and the PulseAudio developers",
		website = "https://www.freedesktop.org/wiki/Software/PulseAudio/",
	},
	-- main: pacat (paplay, parec, parecord, pamon), pactl, padsp, pa-info and
	-- pax11publish, with shell completions
	-- libs: libpulse, libpulse-simple, libpulsecommon, libpulsedsp,
	-- client.conf and translations
	-- glib2: libpulse-mainloop-glib
	-- dev: the headers, .so links, pkg-config, CMake and Vala files, and the
	-- API documentation
	sub_packages = { "main", "libs", "glib2", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"pa-info",
			"pacat",
			"pactl",
			"padsp",
			"pamon",
			"paplay",
			"parec",
			"parecord",
			"pax11publish",
		},
		libs = {},
		glib2 = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libpulse.so", "libpulse-simple.so" },
		glib2 = { "libpulse-mainloop-glib.so" },
		dev = {},
	},
	sub_backup = {
		main = {},
		libs = { "${usrroot}/etc/pulse/client.conf" },
		glib2 = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		libs = {
			libs = { "libpulse.so.0", "libpulse-simple.so.0" },
			hints = { dnf = "pulseaudio-libs", pacman = "libpulse", apt = "libpulse0" },
		},
		main = {
			commands = { "pactl" },
			hints = { dnf = "pulseaudio-utils", pacman = "libpulse", apt = "pulseaudio-utils" },
		},
	},
	tags = {
		"c",
		"library",
		"cli",
		"audio",
		"sound",
	},
	sources = {
		{
			url = "https://www.freedesktop.org/software/pulseaudio/releases/pulseaudio-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/check",
					"zoi:@core/dbus",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libcap",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					-- the manual pages (the bundled xmltoman)
					"zoi:@core/perl/xml-parser",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/libasyncns:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/xorg/libxcb",
				},
			},
			libs = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/libasyncns",
				},
			},
			glib2 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/pulseaudio:glib2",
					"zoi:@core/pulseaudio:libs",
				},
			},
		},
	},
})

-- A service of the users, not of the system.
service({
	units = {
		systemd = { "pulseaudio.socket", "pulseaudio.service" },
	},
})

local src = "pulseaudio-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"--sysconfdir=/etc",
			"-Ddaemon=false",
			"-Dclient=true",
			"-Ddoxygen=true",
			"-Dman=true",
			"-Dtests=true",
			"-Dglib=enabled",
			"-Ddbus=enabled",
			"-Dsystemd=enabled",
			"-Doss-output=enabled",
			"-Dgtk=disabled",
			"-Dx11=enabled",
			"-Dasyncns=enabled",
			"-Dfftw=disabled",
			"-Dvalgrind=disabled",
			"-Dpulsedsp-location=/usr/$LIB/pulseaudio",
			"-Dudevrulesdir=/usr/lib/udev/rules.d",
		})
		meson.compile("build")
		-- The API documentation, as Rocky Linux builds it.
		sh.run([[meson compile -C build doxygen]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	meson.install("build")
	sh.run([[
		install -d "$ROOT/usr/share/doc/pulseaudio"
		cp -r build/doxygen/html "$ROOT/usr/share/doc/pulseaudio/html"
	]])
	if sub == "libs" then
		files.keep({ "etc/pulse", "usr/lib/libpulse.so.*", "usr/lib/libpulse-simple.so.*", "usr/lib/pulseaudio", "usr/share/locale" })
	elseif sub == "glib2" then
		files.keep({ "usr/lib/libpulse-mainloop-glib.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/libpulse*.so", "usr/lib/cmake", "usr/share/vala", "usr/share/doc/pulseaudio" })
	elseif sub == "main" then
		files.remove({ "etc/pulse", "usr/lib/libpulse.so.*", "usr/lib/libpulse-simple.so.*", "usr/lib/pulseaudio", "usr/share/locale", "usr/lib/libpulse-mainloop-glib.so.*", "usr/include", "usr/lib/pkgconfig", "usr/lib/libpulse*.so", "usr/lib/cmake", "usr/share/vala", "usr/share/doc/pulseaudio" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/GPL")
	zlicense(src .. "/LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's client tests, once.
	if sub == "libs" then
		sh.run([[meson test -C build --print-errorlogs]])
	end
	local checks = {
		main = [[
			LD_LIBRARY_PATH="$PWD/build/src/pulse:$PWD/build/src" "$ROOT/usr/bin/pactl" --version | grep -F "$VER"
			test -x "$ROOT/usr/bin/pax11publish"
		]],
		libs = [[
			readelf -d "$ROOT"/usr/lib/pulseaudio/libpulsecommon-*.so | grep -q 'NEEDED.*libxcb'
			readelf -d "$ROOT"/usr/lib/pulseaudio/libpulsecommon-*.so | grep -q 'NEEDED.*libasyncns'
		]],
		dev = [[
			test -f "$ROOT/usr/include/pulse/pulseaudio.h"
			test -f "$ROOT/usr/share/doc/pulseaudio/html/index.html"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libpulse libpulse-simple libpulse-mainloop-glib
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
