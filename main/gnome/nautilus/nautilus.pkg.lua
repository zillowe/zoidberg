local version = ZOI.VERSION or "51.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the libgxdp subproject Arch Linux
-- takes from git; the hash matches Fedora's sources file (sha512). Arch
-- checks the git tag's signature; the tarball itself is not signed.
local sha512 = "5547c4d143e915cf70244e4ecbdd7fe30e510ac2672d3c253a3a3958d0c935ee22cfb98ca1d31c73786e2b81897f68ac18437ceb4bb300e9cfb95ceae4b430d3"
local major = version:match("^(%d+)")

-- GNOME Files, as Arch Linux builds it: the file manager (GTK 4 and
-- libadwaita) on GIO and gvfs, with search through LocalSearch and
-- TinySPARQL, thumbnails and image properties through glycin, audio and
-- video properties (GStreamer), image metadata (gexiv2), archives through
-- gnome-autoar, cloud provider accounts (libcloudproviders), portals
-- (libportal), the file chooser GNOME's portal backend uses, the
-- extension interface libnautilus-extension with its introspection data
-- and the API reference (gi-docgen). SELinux as Fedora.
-- Upstream's tests (the headless set, without the Tracker ones that cannot
-- set up their inner sandbox) run under a headless Weston, as Arch Linux's
-- check(); test() also checks the staged files.
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:                  Files [nautilus]
--   libnautilus-extension: the extension library and its typelib
--                          [libnautilus-extension]
--   dev:                   headers, .so link, pkg-config file and GIR
--                          (Arch keeps them in libnautilus-extension)
--   docs:                  the API reference [libnautilus-extension-docs]

metadata({
	name = "nautilus",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Default file manager for GNOME",
	website = "https://apps.gnome.org/Nautilus/",
	git = "https://gitlab.gnome.org/GNOME/nautilus",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/nautilus",
	},
	sub_packages = { "main", "libnautilus-extension", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nautilus", "nautilus-autorun-software" },
		["libnautilus-extension"] = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		["libnautilus-extension"] = { "libnautilus-extension.so" },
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
			commands = { "nautilus" },
			hints = { dnf = "nautilus", pacman = "nautilus", apt = "nautilus" },
		},
		["libnautilus-extension"] = {
			libs = { "libnautilus-extension.so.4" },
			hints = {
				dnf = "nautilus-extensions",
				pacman = "libnautilus-extension",
				apt = "libnautilus-extension4",
			},
		},
	},
	tags = { "c", "gnome", "file-manager", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/nautilus/" .. major .. "/nautilus-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/nautilus/" .. major .. "/nautilus-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/icu",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/appstream",
					"zoi:@main/cairo:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gexiv2:dev",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gnome-autoar:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libcloudproviders:dev",
					-- meson looks for it for the tests (-Dtests=headless)
					"zoi:@main/gnome/localsearch",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libportal:dev",
					"zoi:@main/libportal:gtk4",
					"zoi:@main/pango:dev",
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/icu",
					"zoi:@core/libselinux",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gexiv2",
					"zoi:@main/glycin",
					"zoi:@main/glycin:gtk4",
					"zoi:@main/gnome/gnome-autoar",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/gvfs",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/libcloudproviders",
					"zoi:@main/gnome/localsearch",
					"zoi:@main/gnome/nautilus:libnautilus-extension",
					"zoi:@main/gnome/tinysparql",
					"zoi:@main/gnome/xdg-user-dirs-gtk",
					"zoi:@main/graphene",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libportal",
					"zoi:@main/libportal:gtk4",
					"zoi:@main/pango",
				},
			},
			["libnautilus-extension"] = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/nautilus:libnautilus-extension",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends)
			"zoi:@main/python/pygobject",
			"zoi:@main/weston",
		},
	},
})

local src = "nautilus-" .. version
local libne_files = {
	"usr/lib/libnautilus-extension.so.*",
	"usr/lib/girepository-1.0",
}
local dev_files = {
	"usr/include",
	"usr/lib/libnautilus-extension.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=true",
			"-Dselinux=enabled",
			"-Dtests=headless",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(libne_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "libnautilus-extension" then
		files.keep(libne_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests in a headless Weston (Arch Linux's check()),
		-- then the staged files.
		main = [[
			# Install hooks compile the schemas and make the MIME database;
			# they do not run here. The tests read GNOME's settings and
			# compare the types of the archives they write.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			(
				export XDG_RUNTIME_DIR="$PWD/runtime-dir"
				mkdir -p -m 700 "$XDG_RUNTIME_DIR"
				export WAYLAND_DISPLAY="wl-zoi-$$"
				weston --backend=headless --socket="$WAYLAND_DISPLAY" --idle-time=0 &
				weston_pid=$!
				trap 'kill "$weston_pid"; wait' EXIT
				for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && break; sleep 0.2; done
				export NO_AT_BRIDGE=1 GTK_A11Y=none
				meson test -C build --print-errorlogs --no-suite tracker
			)
			test -x "$ROOT/usr/bin/nautilus"
			readelf -d "$ROOT/usr/bin/nautilus" | grep -q 'libtinysparql-3.0'
			readelf -d "$ROOT/usr/bin/nautilus" | grep -q 'libgnome-autoar-0'
			test -f "$ROOT/usr/share/applications/org.gnome.Nautilus.desktop"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.nautilus.gschema.xml"
			ls "$ROOT"/usr/share/dbus-1/services/org.gnome.Nautilus*.service >/dev/null
		]],
		["libnautilus-extension"] = [[
			test -e "$ROOT/usr/lib/libnautilus-extension.so.4"
			test -s "$ROOT/usr/lib/girepository-1.0/Nautilus-4.1.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/nautilus/libnautilus-extension/nautilus-menu-provider.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnautilus-extension-4)" = "$VER"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
