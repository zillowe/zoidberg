local version = ZOI.VERSION or "3.12.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"945c68ca3ddc9831b4ad054c14bac291b1b8979c6af4f546745f1a780af61ce69b76941c54e80366fbad1eaee7b0a2f622de6e9ec7f656fc57ff7deb3fee35ab"
local series = version:match("^(%d+%.%d+)")

-- TinySPARQL (formerly Tracker's SPARQL library): the RDF triple store with
-- a SPARQL 1.1 interface behind GNOME's desktop search (LocalSearch, GTK's
-- file chooser search, Nautilus), built as Arch Linux's tinysparql: SQLite
-- with FTS5, ICU for Unicode, word stemming (@main/snowball's
-- libstemmer), D-Bus endpoints, HTTP endpoints (libsoup 3) announced over
-- Avahi, the XDG portal, systemd user units, introspection data, the Vala API, the API reference
-- (gi-docgen), manual pages (asciidoc) and bash completion. Upstream's tests
-- run in test() on a private session bus, as Arch Linux runs them.
-- Split into main (the library, typelib, the tinysparql command, the
-- portal and services), dev (headers, .so link, pkg-config file, GIR and
-- vapi) and docs (Arch's tinysparql-docs).

metadata({
	name = "tinysparql",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low-footprint RDF triple store with a SPARQL 1.1 interface",
	website = "https://tinysparql.org/",
	git = "https://gitlab.gnome.org/GNOME/tinysparql",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlos Garnacho, Sam Thursfield and the TinySPARQL contributors",
		website = "https://gitlab.gnome.org/GNOME/tinysparql",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "tinysparql" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libtinysparql-3.0.so" },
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
			libs = { "libtinysparql-3.0.so.0" },
			commands = { "tinysparql" },
			hints = { dnf = "tinysparql", pacman = "tinysparql", apt = "libtinysparql-3.0-0" },
		},
	},
	tags = { "c", "library", "sparql", "rdf", "database", "search", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/tinysparql/" .. series .. "/tinysparql-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/tinysparql/" .. series .. "/tinysparql-" .. version .. ".tar.xz",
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
					-- The manual pages.
					"zoi:@core/asciidoc",
					"zoi:@core/bash-completion",
					"zoi:@core/dbus",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/icu",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@main/avahi:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/snowball:dev",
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
					"zoi:@core/icu",
					"zoi:@core/json-glib",
					"zoi:@core/libxml2",
					"zoi:@core/sqlite",
					"zoi:@main/avahi",
					"zoi:@main/libsoup3",
					"zoi:@main/snowball:libstemmer",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@main/gnome/tinysparql",
					-- Its .pc files require these.
					"zoi:@main/avahi:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			-- "tinysparql help" opens the manual pages.
			"zoi:@core/man-db",
			-- The functional tests are Python scripts on PyGObject.
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "tinysparql-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtinysparql-3.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests_tap_protocol=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
	zlicense(src .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests on a private session bus, as Arch Linux runs
		-- them; then the staged library, typelibs and command.
		main = [[
			# GLib looks up the proxy in the settings schemas; an install hook
			# compiles them, which does not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			dbus-run-session -- meson test -C build --print-errorlogs -t 3
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/tinysparql-3.0"
			test -e "$ROOT/usr/lib/libtinysparql-3.0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Tsparql-3.0.typelib"
			readelf -d "$ROOT/usr/lib/tinysparql-3.0/libtracker-parser-libicu.so" | grep 'libstemmer'
			ls "$ROOT"/usr/share/man/man1/tinysparql*.1* >/dev/null
			"$ROOT/usr/bin/tinysparql" --version | grep -q "$VER"
			"$ROOT/usr/bin/tinysparql" query --help | grep -q -- '--database'
			test -s "$ROOT/usr/lib/girepository-1.0/Tracker-3.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/tinysparql-3.0/tinysparql.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tinysparql-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Tsparql-3.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/tinysparql-3.0.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
