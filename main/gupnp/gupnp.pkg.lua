local version = ZOI.VERSION or "1.6.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the git tag signed by Jens Georg).
local sha512 =
	"c9a91cdef4da79565291f1ade0c683b3015bc89e3849794461bd6d47eccc45cda8fba120ec3422aa77bf6d352d45f82f434e7db5dcb9545fe612d2f34d1c9116"
local series = version:match("^(%d+%.%d+)")

-- GUPnP, the GObject UPnP framework (control points and devices over
-- GSSDP, @main/gssdp, and libsoup 3), as Arch Linux builds it: libxml2,
-- the introspection data, the Vala API, gupnp-binding-tool with its
-- manual page (xsltproc and the DocBook stylesheets) and the API
-- reference (gi-docgen). gupnp-igd (@main/gupnp-igd), and through it
-- libnice's UPnP port mapping, builds on it. Upstream's tests run in
-- test().
-- Split as Arch Linux (gupnp and gupnp-docs, plus the usual dev split):
--   main: libgupnp-1.6, its typelib and gupnp-binding-tool-1.6
--   dev:  headers, .so link, pkg-config file, GIR and vapi
--   docs: the API reference

metadata({
	name = "gupnp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject-based UPnP framework",
	website = "https://gitlab.gnome.org/GNOME/gupnp",
	git = "https://gitlab.gnome.org/GNOME/gupnp",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jens Georg and the GUPnP contributors",
		website = "https://gitlab.gnome.org/GNOME/gupnp",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gupnp-binding-tool-1.6" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgupnp-1.6.so" },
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
			libs = { "libgupnp-1.6.so.0" },
			hints = { dnf = "gupnp", pacman = "gupnp", apt = "libgupnp-1.6-0" },
		},
	},
	tags = { "c", "library", "upnp", "network", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gupnp/" .. series .. "/gupnp-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gupnp/" .. series .. "/gupnp-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gssdp:dev",
					"zoi:@main/libsoup3:dev",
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
					"zoi:@core/libxml2",
					"zoi:@main/gssdp",
					"zoi:@main/libsoup3",
				},
				optional = {
					"zoi:@core/python: gupnp-binding-tool",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/libxml2",
					"zoi:@main/gssdp:dev",
					"zoi:@main/gupnp",
					"zoi:@main/libsoup3:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gupnp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgupnp-1.6.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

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
		-- Upstream's tests (as Arch Linux's check(), with three times the
		-- usual timeout), then the staged library and tool.
		main = [[
			meson test -C build --print-errorlogs -t 3
			test -e "$ROOT/usr/lib/libgupnp-1.6.so.0"
			readelf -d "$ROOT/usr/lib/libgupnp-1.6.so.0" | grep -q 'libgssdp-1\.6'
			test -s "$ROOT/usr/lib/girepository-1.0/GUPnP-1.6.typelib"
			test -x "$ROOT/usr/bin/gupnp-binding-tool-1.6"
			test -f "$ROOT/usr/share/man/man1/gupnp-binding-tool-1.6.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gupnp-1.6/libgupnp/gupnp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gupnp-1.6)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GUPnP-1.6.gir"
			test -f "$ROOT/usr/share/vala/vapi/gupnp-1.6.vapi"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/gupnp-1.6/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
