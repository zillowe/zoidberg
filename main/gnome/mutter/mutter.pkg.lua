local version = ZOI.VERSION or "51.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the gvdb subproject Arch Linux
-- takes from git; the hash matches Fedora's sources file (sha512). GNOME
-- publishes no signature for it (Arch builds the git tag, unsigned).
local sha512 = "248e48582434469630ad20671e4489ced735df3a829a4d3efdd4e01912f671acf581393322e138c23499d7b975c8ed97d07a0b509a2163bcd4640374a1945d55"
local major = version:match("^(%d+)")

-- GNOME's Wayland display server and compositor (libmutter, with its
-- Clutter, Cogl and Mtk libraries), as Arch Linux builds it: the native
-- (KMS) backend with OpenGL, GLES 2 and EGL (EGLStreams through
-- egl-wayland), Xwayland started on demand with the X11 window manager
-- parts for its clients, libei/libeis input emulation, the remote desktop
-- and screen cast interfaces (PipeWire), colour management (colord and
-- lcms2, ICC profiles and HDR), libwacom tablets, sensors (iio-sensor-
-- proxy), event sounds (libcanberra), startup notification, image loading
-- through glycin, introspection data (GNOME Shell's JavaScript uses it),
-- the gdctl display tool with its bash completion, the Mutter Development
-- Kit (MDK, a nested development session), the Sysprof profiler
-- integration (-Dprofiler, the default: capture marks through
-- @core/libsysprof-capture and Sysprof's D-Bus profiler interface from
-- @main/gnome/sysprof), the API reference (gi-docgen) and the manual
-- pages (docutils).
-- Built with Arch Linux's flags (-O3, -fno-semantic-interposition,
-- -Bsymbolic-functions) and without the tests (-Dtests=disabled, as Arch).
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:   the compositor library, its private libraries and typelibs,
--           the tools, schemas and translations [mutter]
--   devkit: the Mutter Development Kit [mutter-devkit]
--   dev:    headers, .so links, pkg-config files and GIRs (Arch keeps
--           them in mutter)
--   docs:   the API reference [mutter-docs]

metadata({
	name = "mutter",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Window manager and compositor for GNOME",
	website = "https://gitlab.gnome.org/GNOME/mutter",
	git = "https://gitlab.gnome.org/GNOME/mutter",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/mutter",
	},
	sub_packages = { "main", "devkit", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mutter", "gdctl", "gnome-service-client" },
		devkit = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmutter-" .. major .. ".so" },
		devkit = {},
		dev = {},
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
			commands = { "mutter", "gdctl" },
			libs = { "libmutter-" .. major .. ".so.0" },
			hints = { dnf = "mutter", pacman = "mutter", apt = "mutter" },
		},
	},
	tags = { "c", "wayland", "compositor", "window-manager", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/mutter/" .. major .. "/mutter-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/mutter/" .. major .. "/mutter-" .. version .. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libcanberra",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/egl-wayland",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gnome-settings-daemon:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/sysprof:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libei",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/libwacom",
					"zoi:@main/mesa",
					"zoi:@main/pango:dev",
					"zoi:@main/pipewire:dev",
					-- gdctl's bash completion (register-python-argcomplete).
					"zoi:@main/python/argcomplete",
					"zoi:@main/startup-notification:dev",
					"zoi:@main/xorg/libxcvt",
					"zoi:@main/xorg/xwayland",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2",
					"zoi:@core/libcanberra",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/pixman",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xkeyboard-config",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxau",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxtst",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/colord",
					"zoi:@main/colord:libs",
					"zoi:@main/dconf",
					"zoi:@main/egl-wayland",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/glycin",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gnome-settings-daemon",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/graphene",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/iio-sensor-proxy",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libei",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/libwacom",
					"zoi:@main/mesa",
					"zoi:@main/pango",
					"zoi:@main/pipewire",
					-- gdctl
					"zoi:@main/python/argcomplete",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/startup-notification",
					"zoi:@main/xorg/xwayland",
				},
			},
			devkit = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libxkbcommon",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/mutter",
					"zoi:@main/libei",
					"zoi:@main/pipewire",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libxkbcommon",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/mutter",
					"zoi:@main/graphene:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/pango:dev",
					-- Its .pc files require these.
					"zoi:@core/lcms2:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/gnome/gnome-settings-daemon:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/startup-notification:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "mutter-" .. version
local devkit_files = {
	"usr/lib/mutter-devkit",
	"usr/share/applications/org.gnome.Mutter.Mdk.desktop",
	"usr/share/icons/hicolor/scalable/apps/org.gnome.Mutter.Mdk.Devel.svg",
	"usr/share/icons/hicolor/scalable/apps/org.gnome.Mutter.Mdk.svg",
	"usr/share/icons/hicolor/symbolic/apps/org.gnome.Mutter.Mdk-symbolic.svg",
}
local dev_files = {
	"usr/include",
	"usr/lib/libmutter-" .. major .. ".so",
	"usr/lib/mutter-" .. major .. "/lib*.so",
	"usr/lib/mutter-" .. major .. "/*.gir",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/mutter-" .. major .. "/doc" }

function build()
	once.run("built", function()
		-- Arch Linux's flags for the compositor (the later -O3 wins).
		sh.run([[export CFLAGS="${CFLAGS:-} -O3 -fno-semantic-interposition"
			export LDFLAGS="${LDFLAGS:-} -Wl,-Bsymbolic-functions"
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload \
				-Db_pie=true \
				-Ddocs=true \
				-Dinstalled_tests=false \
				-Dtests=disabled
		]], { SRC = src })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(devkit_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "devkit" then
		files.keep(devkit_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests need a GPU or a virtual machine (Arch Linux
		-- does not run them either): the staged compositor, its private
		-- libraries and typelibs, Xwayland support and the tools.
		main = [[
			test -x "$ROOT/usr/bin/mutter"
			test -x "$ROOT/usr/bin/gdctl"
			test -e "$ROOT/usr/lib/libmutter-$MAJOR.so.0"
			for l in clutter cogl mtk; do
				ls "$ROOT"/usr/lib/mutter-$MAJOR/libmutter-$l-$MAJOR.so.* >/dev/null
			done
			for t in Meta Clutter Cogl Mtk; do
				test -s "$ROOT/usr/lib/mutter-$MAJOR/$t-$MAJOR.typelib"
			done
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libeis.so'
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libpipewire-0.3'
			readelf -d "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'libcolord'
			strings "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q '/usr/bin/Xwayland'
			strings "$ROOT/usr/lib/libmutter-$MAJOR.so.0" | grep -q 'org.gnome.Sysprof3.Profiler'
			ls "$ROOT"/usr/share/glib-2.0/schemas/org.gnome.mutter.gschema.xml >/dev/null
			ls "$ROOT"/usr/share/man/man1/gdctl.1* >/dev/null
		]],
		devkit = [[
			test -x "$ROOT/usr/lib/mutter-devkit"
			readelf -d "$ROOT/usr/lib/mutter-devkit" | grep -q 'libei.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/mutter-$MAJOR/meta/meta-plugin.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmutter-$MAJOR)" = "$VER"
			test -s "$ROOT/usr/lib/mutter-$MAJOR/Meta-$MAJOR.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/mutter-$MAJOR/doc"]],
	}
	sh.run(checks[sub], { VER = version, MAJOR = major })
	return true
end
