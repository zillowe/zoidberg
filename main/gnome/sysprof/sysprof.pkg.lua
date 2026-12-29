local version = ZOI.VERSION or "51.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball (the one @core/libsysprof-capture builds); the
-- hash matches Alpine Linux's APKBUILD (sha512). GNOME publishes no
-- signature for it (Arch Linux builds the git tag).
local sha512 =
	"110840fa6a2f87a8eaa7424dc9d1fcd4cbc60345216dda856eeeeccec042e94d25e9c4587c083339a57d736f77f8e550d0a83eaceefbcac32750f98b4d19dc88"
local series = version:match("^(%d+)")

-- GNOME's system-wide profiler: the GTK 4 application, libsysprof, the
-- sysprofd privileged helper (D-Bus system service, systemd unit, polkit
-- policy), the live unwinder, the LD_PRELOAD collectors and the
-- sysprof-cli, sysprof-agent and sysprof-cat tools, with its
-- Yelp help, built as Arch Linux builds it (debuginfod symbolizing through
-- @core/elfutils, polkit agent, libunwind, libdex and libpanel); upstream's
-- tests run in test() as Arch runs them.
-- As Arch Linux's sysprof/libsysprof-capture split, the capture library
-- (static library, its headers and pkg-config file) is left out here:
-- @core/libsysprof-capture, built from the same release, installs it, and
-- this package depends on it, so the two never own the same file. The
-- version of both moves together.
-- Split into main (everything Arch's sysprof has but the development files)
-- and dev (libsysprof's headers, .so link and sysprof-6.pc; Mutter's
-- profiler reads the D-Bus interface directory from it).

metadata({
	name = "sysprof",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Kernel based performance profiler",
	long_description = [[
Sysprof shows developers where programs spend their time. It records the whole system or one program, without changes to them.

- Shows which functions took the most time, and what called them
- Draws flame graphs
- Records the use of the processor, memory and more over time
- Saves recordings to look at them later

`sysprof-cli` records on the command line.
]],
	website = "https://apps.gnome.org/Sysprof/",
	git = "https://gitlab.gnome.org/GNOME/sysprof",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the Sysprof contributors",
		website = "https://gitlab.gnome.org/GNOME/sysprof",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sysprof", "sysprof-agent", "sysprof-cat", "sysprof-cli" },
		dev = {},
	},
	sub_provides = {
		main = { "libsysprof-6.so" },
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
		main = {
			commands = { "sysprof", "sysprof-cli" },
			hints = { dnf = "sysprof", pacman = "sysprof", apt = "sysprof" },
		},
	},
	tags = { "c", "gtk", "gnome", "profiling", "devel", "app" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/sysprof/" .. series .. "/sysprof-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/sysprof/" .. series .. "/sysprof-" .. version .. ".tar.xz",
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
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libunwind",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libdex:dev",
					"zoi:@main/gnome/libpanel:dev",
					"zoi:@main/gnome/yelp-tools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libunwind",
					"zoi:@core/polkit",
					"zoi:@core/systemd:libs",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/libdex",
					"zoi:@main/gnome/libpanel",
					"zoi:@main/graphene",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libsysprof-capture",
					"zoi:@main/gnome/libdex:dev",
					"zoi:@main/gnome/sysprof",
				},
			},
		},
	},
})

local src = "sysprof-" .. version
-- The capture library's files, which @core/libsysprof-capture owns (the
-- list Arch Linux moves into its libsysprof-capture).
local capture_files = {
	"usr/lib/libsysprof-capture-*",
	"usr/lib/pkgconfig/sysprof-capture-*",
	"usr/include/sysprof-*/sysprof-address.h",
	"usr/include/sysprof-*/sysprof-capture.h",
	"usr/include/sysprof-*/sysprof-clock.h",
	"usr/include/sysprof-*/sysprof-collector.h",
	"usr/include/sysprof-*/sysprof-macros.h",
	"usr/include/sysprof-*/sysprof-platform.h",
	"usr/include/sysprof-*/sysprof-version.h",
	"usr/include/sysprof-*/sysprof-version-macros.h",
	"usr/include/sysprof-*/sysprof-capture-condition.h",
	"usr/include/sysprof-*/sysprof-capture-cursor.h",
	"usr/include/sysprof-*/sysprof-capture-reader.h",
	"usr/include/sysprof-*/sysprof-capture-types.h",
	"usr/include/sysprof-*/sysprof-capture-writer.h",
}
local dev_files = {
	"usr/include",
	"usr/lib/libsysprof-6.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	files.remove(capture_files)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/src/libsysprof-capture/COPYING", "COPYING.libsysprof-capture")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- programs, the helper's D-Bus and polkit files, and none of the
		-- capture library's files.
		main = [[
			meson test -C build --print-errorlogs
			for b in sysprof sysprof-agent sysprof-cat sysprof-cli; do
				test -x "$ROOT/usr/bin/$b"
			done
			"$ROOT/usr/bin/sysprof-cli" --help | grep -q 'sysprof-cli'
			test -x "$ROOT/usr/lib/sysprofd" || test -x "$ROOT/usr/libexec/sysprofd"
			lib="$(ls "$ROOT"/usr/lib/libsysprof-6.so.? | head -n1)"
			readelf -d "$lib" | grep -q 'libdex-1'
			readelf -d "$lib" | grep -q 'libdebuginfod'
			test -f "$ROOT/usr/share/dbus-1/interfaces/org.gnome.Sysprof3.Profiler.xml"
			test -f "$ROOT/usr/share/dbus-1/system-services/org.gnome.Sysprof3.service"
			test -f "$ROOT/usr/share/polkit-1/actions/org.gnome.sysprof3.policy"
			test -f "$ROOT/usr/share/applications/org.gnome.Sysprof.desktop"
			! ls "$ROOT"/usr/lib/libsysprof-capture-* >/dev/null 2>&1
		]],
		dev = [[
			test -f "$ROOT/usr/include/sysprof-6/sysprof.h"
			test ! -e "$ROOT/usr/include/sysprof-6/sysprof-capture.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sysprof-6)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
