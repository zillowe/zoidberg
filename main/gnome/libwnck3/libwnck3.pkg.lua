local version = ZOI.VERSION or "43.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"51304ab6ad543d10e8542257b24964dbce454eb1bedfa26fc926797b01373b9effad8097fe0f18216439d0339525377abb9e3c88b58cc2e7ed04832cb40a27ed"
local major = version:match("^(%d+)")

-- The Window Navigator Construction Kit for GTK 3: X11 window and
-- workspace lists for pagers, task lists and window switchers (GNOME
-- Flashback, Xfce-style panels, gnome-shell's X11 helpers), built as Arch
-- Linux's libwnck3: startup notification, XRes, introspection data, the
-- gtk-doc reference and wnckprop and wnck-urgency-monitor; upstream's tests
-- run in test() as Arch runs them. Split into main (the library, typelib
-- and tools), dev (headers, .so link, pkg-config file and GIR) and docs
-- (the API reference).

metadata({
	name = "libwnck3",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to manage X windows and workspaces (for pagers or task lists)",
	website = "https://gitlab.gnome.org/GNOME/libwnck",
	git = "https://gitlab.gnome.org/GNOME/libwnck",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Havoc Pennington, Alberts Muktupāvels and the libwnck contributors",
		website = "https://gitlab.gnome.org/GNOME/libwnck",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wnck-urgency-monitor", "wnckprop" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libwnck-3.so" },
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
			libs = { "libwnck-3.so.0" },
			hints = { dnf = "libwnck3", pacman = "libwnck3", apt = "libwnck-3-0" },
		},
	},
	tags = { "c", "library", "x11", "gtk", "window-management", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libwnck/" .. major .. "/libwnck-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libwnck/" .. major .. "/libwnck-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxres:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/startup-notification:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/xorg/libxres",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/pango",
					"zoi:@main/startup-notification",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/libwnck3",
				},
			},
			docs = {},
		},
	},
})

local src = "libwnck-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libwnck-3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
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
		-- Upstream's tests, as Arch Linux runs them, then the staged
		-- library, its optional parts and the tools.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libwnck-3.so.0"
			for l in libstartup-notification-1 libXRes; do
				readelf -d "$ROOT/usr/lib/libwnck-3.so.0" | grep -q "$l"
			done
			test -s "$ROOT/usr/lib/girepository-1.0/Wnck-3.0.typelib"
			test -x "$ROOT/usr/bin/wnckprop"
			test -x "$ROOT/usr/bin/wnck-urgency-monitor"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libwnck-3.0/libwnck/libwnck.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwnck-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Wnck-3.0.gir"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/libwnck-3.0/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
