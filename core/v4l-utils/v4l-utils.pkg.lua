local version = ZOI.VERSION or "1.32.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for linuxtv.org's
-- release tarball (Arch Linux checks its signature by Gregor Jasny).
local sha512 =
	"5bf24c28ec66a7ac1a0c9ee976521d825d4c2f8abbbeb59c7ac55e89db10dde6ebb643d238d217d636d79fda363244558fee1effe8c5e8c573c1a3e957fe391f"

-- As Arch Linux builds it (Meson, no gconv modules, v4l2-dbg in bin, the IR
-- BPF decoders built with Clang against libbpf, JPEG support in
-- libv4lconvert, libdvbv5, v4l2-tracer with json-c, the udev keymaps, and
-- qv4l2 and qvidcap with Qt 6 and ALSA). The Doxygen documentation is not
-- built. Split (Arch Linux ships one package, with Qt optional):
--   main:  libv4l1, libv4l2, libv4lconvert, libv4l2rds, libdvbv5 and the
--          libv4l plugins and preload wrappers
--   dev:   the headers, .so links and pkg-config files
--   utils: v4l2-ctl, ir-keytable, cec-ctl, dvbv5-* and the other tools,
--          their manual pages, the IR keymaps and udev rules
--   qt:    qv4l2 and qvidcap (Qt 6 and OpenGL), with their desktop
--          entries, icons and manual pages
-- core/ffmpeg links libv4l2 (--enable-libv4l2).

metadata({
	name = "v4l-utils",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Userspace tools and conversion libraries for Video 4 Linux",
	long_description = "Shows and changes the settings of webcams, TV cards and other video devices. The Qt V4L2 test utility does so in a window with the live picture.",
	categories = { "media", "system" },
	website = "https://linuxtv.org/",
	git = "https://git.linuxtv.org/v4l-utils.git",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LinuxTV developers",
		website = "https://linuxtv.org/",
	},
	sub_packages = { "main", "dev", "utils", "qt" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = {
			"cec-compliance",
			"cec-ctl",
			"cec-follower",
			"cx18-ctl",
			"decode_tm6000",
			"dvb-fe-tool",
			"dvb-format-convert",
			"dvbv5-daemon",
			"dvbv5-scan",
			"dvbv5-zap",
			"edid-decode",
			"ir-ctl",
			"ir-keytable",
			"ivtv-ctl",
			"media-ctl",
			"rds-ctl",
			"v4l2-compliance",
			"v4l2-ctl",
			"v4l2-dbg",
			"v4l2-sysfs-path",
			"v4l2-tracer",
		},
		qt = { "qv4l2", "qvidcap" },
	},
	sub_provides = {
		main = { "libdvbv5.so", "libv4l1.so", "libv4l2.so", "libv4l2rds.so", "libv4lconvert.so" },
		dev = {},
		utils = {},
		qt = {},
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
			libs = { "libv4l2.so.0", "libv4lconvert.so.0" },
			hints = { dnf = "libv4l", pacman = "v4l-utils", apt = "libv4l-0t64" },
		},
		utils = {
			commands = { "v4l2-ctl", "ir-keytable" },
			hints = { dnf = "v4l-utils", pacman = "v4l-utils", apt = "v4l-utils" },
		},
		qt = {
			commands = { "qv4l2", "qvidcap" },
			hints = { dnf = "qv4l2", pacman = "v4l-utils", apt = "qv4l2" },
		},
	},
	tags = { "c++", "library", "cli", "gui", "video", "hardware", "linux" },
	sources = {
		{
			url = "https://linuxtv.org/downloads/v4l-utils/v4l-utils-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/elfutils",
					"zoi:@core/gcc",
					"zoi:@core/json-c",
					"zoi:@core/libbpf",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/llvm:clang",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					-- qv4l2 and qvidcap
					"zoi:@core/alsa/lib:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/libglvnd",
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/v4l-utils",
				},
			},
			utils = {
				required = {
					"zoi:@core/elfutils",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/libbpf",
					"zoi:@core/systemd:libs",
					"zoi:@core/v4l-utils",
				},
			},
			qt = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/v4l-utils",
					"zoi:@main/kde/qt6/5compat",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
})

local src = "v4l-utils-" .. version
local lib_files = {
	"usr/lib/libv4l*.so.*",
	"usr/lib/libdvbv5.so.*",
	"usr/lib/libv4l",
}
local dev_files = {
	"usr/include",
	"usr/lib/libv4l1.so",
	"usr/lib/libv4l2.so",
	"usr/lib/libv4lconvert.so",
	"usr/lib/libv4l2rds.so",
	"usr/lib/libdvbv5.so",
	"usr/lib/pkgconfig",
}
local qt_files = {
	"usr/bin/qv4l2",
	"usr/bin/qvidcap",
	"usr/share/applications/qv4l2.desktop",
	"usr/share/applications/qvidcap.desktop",
	"usr/share/icons/hicolor/*/apps/qv4l2.*",
	"usr/share/icons/hicolor/*/apps/qvidcap.*",
	"usr/share/man/man1/qv4l2.1*",
	"usr/share/man/man1/qvidcap.1*",
}

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: v4l2-dbg in bin, not sbin.
		sh.run([[sed -i 's/sbin/bin/' "$SRC/utils/v4l2-dbg/meson.build"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgconv=disabled",
			"-Dqv4l2=enabled",
			"-Dqvidcap=enabled",
			"-Ddoxygen-doc=disabled",
			"-Dbpf=enabled",
			"-Djpeg=enabled",
			"-Dlibdvbv5=enabled",
			"-Dv4l2-tracer=enabled",
			"-Dudevdir=/usr/lib/udev",
			"-Dsystemdsystemunitdir=/usr/lib/systemd/system",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep(lib_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "utils" then
		files.remove(lib_files)
		files.remove(dev_files)
		files.remove(qt_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.libv4l")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libv4l2.so.0"
			test -e "$ROOT/usr/lib/libv4l/v4l2convert.so"
			readelf -d "$ROOT/usr/lib/libv4lconvert.so.0" | grep -q 'libjpeg'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libv4l2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libv4l2)" = "$VER"
		]],
		-- The staged tools run (no video device is needed for these), and
		-- the BPF decoders and keymaps are there.
		utils = [[
			export LD_LIBRARY_PATH="$PWD/build/lib/libv4l2:$PWD/build/lib/libv4lconvert:$PWD/build/lib/libv4l2rds:$PWD/build/lib/libdvbv5"
			"$ROOT/usr/bin/v4l2-ctl" --version | grep -qF "$VER"
			"$ROOT/usr/bin/ir-keytable" --version | grep -qF "$VER"
			ls "$ROOT"/usr/lib/udev/rc_keymaps/protocols/*.o >/dev/null
			ls "$ROOT"/usr/lib/udev/rc_keymaps/*.toml >/dev/null
			test ! -e "$ROOT/usr/bin/qv4l2"
		]],
		-- Built against Qt 6 (with Core5Compat for qv4l2 and OpenGL for
		-- qvidcap) and ALSA; the programs need a display, so only their
		-- libraries and data files are checked.
		qt = [[
			for p in qv4l2 qvidcap; do
				readelf -d "$ROOT/usr/bin/$p" | grep -qF '[libQt6Widgets.so.6]'
				readelf -d "$ROOT/usr/bin/$p" | grep -qF '[libv4l2.so.0]'
				test -f "$ROOT/usr/share/applications/$p.desktop"
				test -f "$ROOT/usr/share/icons/hicolor/scalable/apps/$p.svg"
			done
			readelf -d "$ROOT/usr/bin/qv4l2" | grep -qF '[libQt6Core5Compat.so.6]'
			readelf -d "$ROOT/usr/bin/qv4l2" | grep -qF '[libasound.so.2]'
			readelf -d "$ROOT/usr/bin/qvidcap" | grep -qF '[libQt6OpenGLWidgets.so.6]'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
