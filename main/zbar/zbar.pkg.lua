local version = ZOI.VERSION or "0.23.95"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums (and
-- Fedora's sources file). Upstream publishes no signature.
local sha512 =
	"cc6e1f39f0f709743e4fe4a375fa3295ad90941f59f37e75d4f862a9826a547645d7a856a159911ed44324e747d6e33dcd793d63dcdef51ec6847da4b98b0049"

-- As Arch Linux builds it (Meson, shared libraries, D-Bus, X11 and XVideo
-- output, Video4Linux scanning, JPEG, image scanning in zbarimg through
-- GraphicsMagick (@main/graphicsmagick, Arch Linux's choice over
-- ImageMagick), the Python bindings, the manual pages, upstream's tests,
-- the GTK 3 widget with its introspection data and the Qt 5 widget),
-- without the Java binding. Split (Arch Linux ships one package, with
-- GTK 3 and Qt 5 optional):
--   main:   libzbar, zbarimg, zbarcam and the D-Bus policy
--   python: the zbar Python module
--   dev:    libzbar's headers, .so link and pkg-config file
--   gtk:    libzbargtk with its typelib, GIR, header, .so link and
--           pkg-config file, and zbarcam-gtk
--   qt:     libzbarqt with its headers, .so link and pkg-config file, and
--           zbarcam-qt

metadata({
	name = "zbar",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Barcode and QR code reading library and tools",
	website = "https://github.com/mchehab/zbar",
	git = "https://github.com/mchehab/zbar",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeff Brown, Mauro Carvalho Chehab and the ZBar contributors",
		website = "https://github.com/mchehab/zbar",
	},
	sub_packages = { "main", "python", "dev", "gtk", "qt" },
	main_subs = { "main" },
	sub_bins = {
		main = { "zbarcam", "zbarimg" },
		python = {},
		dev = {},
		gtk = { "zbarcam-gtk" },
		qt = { "zbarcam-qt" },
	},
	sub_provides = {
		main = { "libzbar.so" },
		python = {},
		dev = {},
		gtk = { "libzbargtk.so" },
		qt = { "libzbarqt.so" },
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
			libs = { "libzbar.so.0" },
			commands = { "zbarimg" },
			hints = { dnf = "zbar", pacman = "zbar", apt = "zbar-tools" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"barcode",
		"qrcode",
		"gui",
	},
	sources = {
		{
			url = "https://github.com/mchehab/zbar/archive/refs/tags/" .. version .. ".tar.gz",
			name = "zbar-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/v4l-utils:dev",
					"zoi:@core/xmlto",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/graphicsmagick:dev",
					"zoi:@main/kde/qt5-base:dev",
					"zoi:@main/kde/qt5-x11extras:dev",
					-- the test of the typelib
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/v4l-utils",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxv",
					"zoi:@main/graphicsmagick",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/zbar",
				},
			},
			dev = {
				required = {
					"zoi:@main/zbar",
				},
			},
			gtk = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/zbar",
				},
			},
			qt = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@main/kde/qt5-base",
					"zoi:@main/kde/qt5-x11extras",
					"zoi:@main/zbar",
				},
			},
		},
	},
})

local src = "zbar-" .. version
local python_files = { "usr/lib/python3*" }
local dev_files = { "usr/include", "usr/lib/libzbar.so", "usr/lib/pkgconfig" }
local gtk_files = {
	"usr/bin/zbarcam-gtk",
	"usr/include/zbar/zbargtk.h",
	"usr/lib/girepository-1.0/ZBar-1.0.typelib",
	"usr/lib/libzbargtk.so*",
	"usr/lib/pkgconfig/zbar-gtk.pc",
	"usr/share/gir-1.0/ZBar-1.0.gir",
	"usr/share/man/man1/zbarcam-gtk.1*",
}
local qt_files = {
	"usr/bin/zbarcam-qt",
	"usr/include/zbar/QZBar.h",
	"usr/include/zbar/QZBarImage.h",
	"usr/lib/libzbarqt.so*",
	"usr/lib/pkgconfig/zbar-qt.pc",
	"usr/share/man/man1/zbarcam-qt.1*",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dlibrary_type=shared",
			"-Ddoc=true",
			"-Dbuild_tests=true",
			-- zbarimg: "disabled" leaves it out, with GraphicsMagick too
			"-Dimagemagick=auto",
			"-Dgraphicsmagick=enabled",
			"-Dgtk=gtk3",
			"-Dgir=true",
			"-Dqt=true",
			"-Dqt6=false",
			"-Dpython=python3",
			"-Djava=disabled",
			"-Dnpapi=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "gtk" then
		files.keep(gtk_files)
	elseif sub == "qt" then
		files.keep(qt_files)
	else
		files.remove(gtk_files)
		files.remove(qt_files)
	end
	if sub == "main" then
		files.remove(python_files)
		files.remove(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, less those that open an X display, then zbarimg
		-- on one of upstream's barcode images.
		main = [[
			meson test -C build --print-errorlogs --no-suite display
			test -e "$ROOT/usr/lib/libzbar.so.0"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/zbarimg" --version
			readelf -d "$ROOT/usr/bin/zbarimg" | grep -q 'libGraphicsMagick'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/zbarimg" -q "$SRC/examples/ean-13.png" | grep -q 'EAN-13:'
		]],
		python = [[
			ls "$ROOT"/usr/lib/python3*/site-packages/zbar*.so >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/zbar.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" zbar
			test ! -e "$ROOT/usr/include/zbar/zbargtk.h"
		]],
		-- The widgets and their zbarcam front ends need a display: they
		-- link the toolkit and libzbar.
		gtk = [[
			readelf -d "$ROOT/usr/lib/libzbargtk.so.0" | grep -qF '[libgtk-3.so.0]'
			readelf -d "$ROOT/usr/bin/zbarcam-gtk" | grep -qF '[libzbargtk.so.0]'
			test -s "$ROOT/usr/lib/girepository-1.0/ZBar-1.0.typelib"
			grep -q 'gtk+-3.0' "$ROOT/usr/lib/pkgconfig/zbar-gtk.pc"
		]],
		qt = [[
			readelf -d "$ROOT/usr/lib/libzbarqt.so.0" | grep -qF '[libQt5Widgets.so.5]'
			readelf -d "$ROOT/usr/lib/libzbarqt.so.0" | grep -qF '[libzbar.so.0]'
			readelf -d "$ROOT/usr/bin/zbarcam-qt" | grep -qF '[libzbarqt.so.0]'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
