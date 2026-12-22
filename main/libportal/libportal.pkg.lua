local version = ZOI.VERSION or "0.11.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512). Upstream signs nothing (Arch Linux
-- builds the git tag).
local sha512 =
	"6e9d2c4a041d9701d21c8dad30b8d7cd980e30859123a0508fba978b81c5b2c1dcd74f3059e10c37121d7f3600a192917143919356f266cf9ab178d75e48d962"

-- GIO-style asynchronous APIs for the desktop portals, as Arch Linux
-- builds it: the GLib library with its introspection data and Vala
-- bindings, the GTK 3, GTK 4, Qt 5 and Qt 6 backends (window parents for
-- portal dialogs), and the API reference (gi-docgen), with the upstream fix for
-- Qt 6.9 Arch Linux applies (patches/0001). Split as Arch Linux splits it
-- (Arch's package names in brackets):
--   main: libportal and its typelib [libportal]
--   dev:  libportal's headers, .so link, pkg-config file, GIR and Vala
--         bindings (Arch keeps them in libportal)
--   gtk3: libportal-gtk3 with its headers, GIR and Vala bindings
--         [libportal-gtk3]
--   gtk4: libportal-gtk4, likewise [libportal-gtk4]
--   qt5:  libportal-qt5 with its headers [libportal-qt5]
--   qt6:  libportal-qt6 with its headers [libportal-qt6]
--   docs: the API reference [libportal-docs]
-- Upstream's tests (the Qt ones, and the pytest suite against
-- python-dbusmock's mock portals) run under Xvfb, as Arch Linux's check();
-- test() also builds a program against each staged library.

metadata({
	name = "libportal",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "GIO-style async APIs for most Flatpak portals",
	website = "https://github.com/flatpak/libportal",
	git = "https://github.com/flatpak/libportal",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthias Clasen and the libportal contributors",
		website = "https://github.com/flatpak/libportal",
	},
	sub_packages = { "main", "dev", "gtk3", "gtk4", "qt5", "qt6", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		gtk3 = {},
		gtk4 = {},
		qt5 = {},
		qt6 = {},
		docs = {},
	},
	sub_provides = {
		main = { "libportal.so" },
		dev = {},
		gtk3 = { "libportal-gtk3.so" },
		gtk4 = { "libportal-gtk4.so" },
		qt5 = { "libportal-qt5.so" },
		qt6 = { "libportal-qt6.so" },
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
			libs = { "libportal.so.1" },
			hints = { dnf = "libportal", pacman = "libportal", apt = "libportal1" },
		},
		gtk3 = {
			libs = { "libportal-gtk3.so.1" },
			hints = { dnf = "libportal-gtk3", pacman = "libportal-gtk3", apt = "libportal-gtk3-1" },
		},
		gtk4 = {
			libs = { "libportal-gtk4.so.1" },
			hints = { dnf = "libportal-gtk4", pacman = "libportal-gtk4", apt = "libportal-gtk4-1" },
		},
		qt5 = {
			libs = { "libportal-qt5.so.1" },
			hints = { dnf = "libportal-qt5", pacman = "libportal-qt5", apt = "libportal-qt5-1" },
		},
		qt6 = {
			libs = { "libportal-qt6.so.1" },
			hints = { dnf = "libportal-qt6", pacman = "libportal-qt6", apt = "libportal-qt6-1" },
		},
	},
	tags = { "c", "library", "portal", "flatpak", "desktop" },
	sources = {
		{
			url = "https://github.com/flatpak/libportal/releases/download/"
				.. version
				.. "/libportal-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/0001-qt6-Fix-build-against-Qt-6.9.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					-- upstream's pytest suite, which configure looks for
					-- (Arch Linux's checkdepends)
					"zoi:@core/python/pytest",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/python-dbusmock",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					-- moc and the QtGui private headers.
					"zoi:@main/kde/qt5-base:dev",
					"zoi:@main/kde/qt5-x11extras:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/xdg-desktop-portal:the portal service",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libportal",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/libportal",
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/libportal",
				},
			},
			qt5 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt5-base",
					"zoi:@main/kde/qt5-x11extras",
					"zoi:@main/libportal",
				},
			},
			qt6 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/libportal",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "libportal-" .. version
local backends = {
	gtk3 = {
		"usr/include/libportal-gtk3",
		"usr/lib/libportal-gtk3.*",
		"usr/lib/pkgconfig/libportal-gtk3.pc",
		"usr/lib/girepository-1.0/XdpGtk3-1.0.typelib",
		"usr/share/gir-1.0/XdpGtk3-1.0.gir",
		"usr/share/vala/vapi/libportal-gtk3.*",
	},
	gtk4 = {
		"usr/include/libportal-gtk4",
		"usr/lib/libportal-gtk4.*",
		"usr/lib/pkgconfig/libportal-gtk4.pc",
		"usr/lib/girepository-1.0/XdpGtk4-1.0.typelib",
		"usr/share/gir-1.0/XdpGtk4-1.0.gir",
		"usr/share/vala/vapi/libportal-gtk4.*",
	},
	qt5 = {
		"usr/include/libportal-qt5",
		"usr/lib/libportal-qt5.*",
		"usr/lib/pkgconfig/libportal-qt5.pc",
	},
	qt6 = {
		"usr/include/libportal-qt6",
		"usr/lib/libportal-qt6.*",
		"usr/lib/pkgconfig/libportal-qt6.pc",
	},
}
local dev_files = {
	"usr/include/libportal",
	"usr/lib/libportal.so",
	"usr/lib/pkgconfig/libportal.pc",
	"usr/share/gir-1.0/Xdp-1.0.gir",
	"usr/share/vala/vapi/libportal.*",
}
local docs_files = { "usr/share/doc" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && patch -Np1 -i ../0001-qt6-Fix-build-against-Qt-6.9.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbackend-gtk3=enabled",
			"-Dbackend-gtk4=enabled",
			"-Dbackend-qt5=enabled",
			"-Dbackend-qt6=enabled",
			"-Dportal-tests=false",
			"-Dintrospection=true",
			"-Dvapi=true",
			"-Ddocs=true",
			"-Dtests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if backends[sub] then
		files.keep(backends[sub])
	else
		for _, paths in pairs(backends) do
			files.remove(paths)
		end
		if sub == "main" then
			files.remove(dev_files)
			files.remove(docs_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		elseif sub == "docs" then
			files.keep(docs_files)
		end
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()); then a portal object is
		-- created without a running portal service.
		main = [[
			xvfb-run -a -s '-nolisten local' meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -s "$ROOT/usr/lib/girepository-1.0/Xdp-1.0.typelib"
			cat > portal-test.c <<'EOF'
#include <libportal/portal.h>
int main(void) {
	XdpPortal *portal = xdp_portal_new();
	if (portal == NULL) return 1;
	(void) xdp_portal_running_under_flatpak();
	g_object_unref(portal);
	return 0;
}
EOF
			cc -o portal-test portal-test.c -I"$SRC" -Ibuild \
				-Lbuild/libportal -lportal $(pkg-config --cflags --libs gio-2.0)
			./portal-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/libportal/portal.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libportal)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Xdp-1.0.gir"
			test -s "$ROOT/usr/share/vala/vapi/libportal.vapi"
		]],
		gtk3 = [[
			test -e "$ROOT/usr/lib/libportal-gtk3.so.1"
			test -f "$ROOT/usr/include/libportal-gtk3/portal-gtk3.h"
			test -s "$ROOT/usr/lib/girepository-1.0/XdpGtk3-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libportal-gtk3.so.1" | grep -q 'libgtk-3'
		]],
		gtk4 = [[
			test -e "$ROOT/usr/lib/libportal-gtk4.so.1"
			test -f "$ROOT/usr/include/libportal-gtk4/portal-gtk4.h"
			test -s "$ROOT/usr/lib/girepository-1.0/XdpGtk4-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libportal-gtk4.so.1" | grep -q 'libgtk-4'
		]],
		qt5 = [[
			test -e "$ROOT/usr/lib/libportal-qt5.so.1"
			test -f "$ROOT/usr/include/libportal-qt5/portal-qt5.h"
			readelf -d "$ROOT/usr/lib/libportal-qt5.so.1" | grep -q 'libQt5Gui'
		]],
		qt6 = [[
			test -e "$ROOT/usr/lib/libportal-qt6.so.1"
			test -f "$ROOT/usr/include/libportal-qt6/portal-qt6.h"
			readelf -d "$ROOT/usr/lib/libportal-qt6.so.1" | grep -q 'libQt6Gui'
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
