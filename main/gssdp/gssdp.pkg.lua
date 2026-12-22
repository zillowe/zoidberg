local version = ZOI.VERSION or "1.6.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the git tag signed by Jens Georg).
local sha512 =
	"23143fcf2ce75a9a9ec5e8fc841c866d8e765948a11352e982e7c6d7320266bc4cabe71a640307d28f9e231ac6e2b24a03c03bfc9491934ed06544f0d90b2012"
local series = version:match("^(%d+%.%d+)")

-- GSSDP, the GObject library for SSDP resource discovery and announcement
-- (the discovery layer of GUPnP, @main/gupnp), as Arch Linux builds it:
-- libsoup 3, the introspection data, the Vala API, the GTK 4 device
-- sniffer with its manual page (rendered with @main/pandoc) and the API
-- reference (gi-docgen). Upstream's tests run in test().
-- Split (Arch Linux's gssdp and gssdp-docs; the sniffer, which needs
-- GTK 4, gets its own sub-package where Arch makes GTK 4 optional):
--   main:    libgssdp-1.6 and its typelib
--   sniffer: gssdp-device-sniffer and its manual page
--   dev:     headers, .so link, pkg-config file, GIR and vapi
--   docs:    the API reference

metadata({
	name = "gssdp",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GObject-based API for handling resource discovery and announcement over SSDP",
	website = "https://gitlab.gnome.org/GNOME/gssdp",
	git = "https://gitlab.gnome.org/GNOME/gssdp",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jens Georg and the GUPnP contributors",
		website = "https://gitlab.gnome.org/GNOME/gssdp",
	},
	sub_packages = { "main", "sniffer", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		sniffer = { "gssdp-device-sniffer" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgssdp-1.6.so" },
		sniffer = {},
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
			libs = { "libgssdp-1.6.so.0" },
			hints = { dnf = "gssdp", pacman = "gssdp", apt = "libgssdp-1.6-0" },
		},
	},
	tags = { "c", "library", "ssdp", "upnp", "network", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gssdp/" .. series .. "/gssdp-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gssdp/" .. series .. "/gssdp-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/libsoup3:dev",
					-- The sniffer's manual page.
					"zoi:@main/pandoc",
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
					"zoi:@main/libsoup3",
				},
			},
			sniffer = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gssdp",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gssdp",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gssdp-" .. version
local sniffer_files = { "usr/bin/gssdp-device-sniffer", "usr/share/man" }
local dev_files = {
	"usr/include",
	"usr/lib/libgssdp-1.6.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtk_doc=true",
			"-Dsniffer=true",
			"-Dmanpages=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(sniffer_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "sniffer" then
		files.keep(sniffer_files)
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgssdp-1.6.so.0"
			readelf -d "$ROOT/usr/lib/libgssdp-1.6.so.0" | grep -q 'libsoup-3\.0'
			test -s "$ROOT/usr/lib/girepository-1.0/GSSDP-1.6.typelib"
		]],
		sniffer = [[
			readelf -d "$ROOT/usr/bin/gssdp-device-sniffer" | grep -q 'libgtk-4'
			test -f "$ROOT/usr/share/man/man1/gssdp-device-sniffer.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gssdp-1.6/libgssdp/gssdp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gssdp-1.6)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GSSDP-1.6.gir"
			test -f "$ROOT/usr/share/vala/vapi/gssdp-1.6.vapi"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/gssdp-1.6/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
