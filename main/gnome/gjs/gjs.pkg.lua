local version = ZOI.VERSION or "1.90.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball (with the gobject-introspection-tests
-- subproject the tests build), pinned by Alpine Linux's APKBUILD (sha512);
-- GNOME's .sha256sum file for it has f52c8e3d.... GNOME publishes no
-- signature for tarballs (Arch Linux builds the signed git tag).
local sha512 =
	"3387dd747d2360597b195e7e39a090eaa5a374550e8d6a04e1ee0e25a631a947b1ec1eeef48ae5125ce9e98c9fc55b51512968c8f507d255509c9aa3f12b0e05"
local series = version:match("^(%d+%.%d+)")

-- GJS, GNOME's JavaScript bindings (GNOME Shell, GNOME Maps, Weather,
-- Sound Recorder, Polari...), on SpiderMonkey 140 (@main/gnome/js140), as
-- Arch Linux builds it: readline in the interactive shell, the sysprof
-- profiler, cairo with Xlib surfaces, no installed tests.
-- Upstream's tests run in test() under a private D-Bus session bus, the
-- GTK 3 and GTK 4 ones on an Xvfb display, as Arch Linux runs them.
-- Sub-packages:
--   main: gjs, gjs-console, libgjs.so.0 and its JavaScript modules
--   dev:  the headers, libgjs.so and gjs-1.0.pc

metadata({
	name = "gjs",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "JavaScript bindings for GNOME",
	website = "https://gjs.guide/",
	git = "https://gitlab.gnome.org/GNOME/gjs",
	license = "MIT OR LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philip Chimento and the GJS contributors",
		website = "https://gitlab.gnome.org/GNOME/gjs",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gjs", "gjs-console" },
		dev = {},
	},
	sub_provides = {
		main = { "libgjs.so" },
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
			commands = { "gjs" },
			libs = { "libgjs.so.0" },
			hints = { dnf = "gjs", pacman = "gjs", apt = "gjs" },
		},
	},
	tags = { "c++", "javascript", "gobject", "bindings", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gjs/" .. series .. "/gjs-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gjs/" .. series .. "/gjs-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libffi",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/js140:dev",
					-- the GTK tests (configure looks for both GTKs)
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- dbus-run-session, the tests' session bus, and the GTK tests'
			-- display
			"zoi:@core/dbus",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/xorg/xvfb",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/libffi",
					"zoi:@core/readline",
					"zoi:@core/xorg/libx11",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gnome/js140",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/js140:dev",
				},
			},
		},
	},
})

local src = "gjs-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgjs.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinstalled_tests=false",
			"-Dskip_gtk_tests=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests on a private session bus and an Xvfb display
		-- (Arch Linux's check()), then the staged gjs running a module that
		-- uses GObject introspection, cairo and the system module.
		main = [[
			dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			cat > gjs-test.js <<'EOF'
import GLib from 'gi://GLib';
import cairo from 'cairo';
import System from 'system';
const surface = new cairo.ImageSurface(cairo.Format.ARGB32, 4, 4);
print(`${GLib.base64_encode([0x7a, 0x6f, 0x69])} ${surface.getWidth()} ${typeof System.gc}`);
EOF
			test "$("$ROOT/usr/bin/gjs" -m gjs-test.js)" = "em9p 4 function"
			rm gjs-test.js
			"$ROOT/usr/bin/gjs" --version | grep -qF "$VER"
			readelf -d "$ROOT/usr/lib/libgjs.so.0" | grep -q 'libmozjs-140.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gjs-1.0/gjs/gjs.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gjs-1.0)" = "$VER"
			test -L "$ROOT/usr/lib/libgjs.so"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
