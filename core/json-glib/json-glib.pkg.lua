local version = ZOI.VERSION or "1.10.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). GNOME publishes no signatures for it (Arch Linux builds the git
-- tag signed by Emmanuele Bassi, 53EF3DC3B63E2899271BD26322E8091EEA11BBB7,
-- which needs a checkout).
local sha512 =
	"f4ba8660b586a4e738803e4dbfdfcd34fa7ceba9189e7bf3f2b50e21f4d4886f99535ceb3453c89b1d1ae8d96bf4168a135b73b7e1a2dbc46b19e9b710ad56a1"
local series = version:match("^(%d+%.%d+)")

-- JSON for GLib, as Arch Linux builds it (with the manual pages, the GIR
-- and typelib data and the API reference, without the installed tests),
-- split into main, dev and docs.

metadata({
	name = "json-glib",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "JSON library built on GLib",
	website = "https://gnome.pages.gitlab.gnome.org/json-glib/",
	git = "https://gitlab.gnome.org/GNOME/json-glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Emmanuele Bassi and the json-glib contributors",
		website = "https://gitlab.gnome.org/GNOME/json-glib",
	},
	-- main: libjson-glib-1.0.so.0, json-glib-validate, json-glib-format and
	--       the typelib
	-- dev:  its headers, libjson-glib-1.0.so, pkg-config file and GIR
	-- docs: the API reference made with gi-docgen (Arch's json-glib-docs)
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "json-glib-format", "json-glib-validate" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libjson-glib-1.0.so" },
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
			libs = { "libjson-glib-1.0.so.0" },
			hints = { dnf = "json-glib", pacman = "json-glib", apt = "libjson-glib-1.0-0" },
		},
	},
	tags = { "c", "library", "json", "glib", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/json-glib/" .. series .. "/json-glib-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/json-glib/" .. series .. "/json-glib-" .. version .. ".tar.xz",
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
					-- The API reference.
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- The GIR and typelib data.
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- rst2man and rst2html5, for the manual pages.
					"zoi:@core/python/docutils",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib",
				},
			},
			docs = {},
		},
	},
})

local src = "json-glib-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinstalled_tests=false",
			"-Dman=true",
			"-Dintrospection=enabled",
			"-Ddocumentation=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	local dev_files = {
		"usr/include",
		"usr/lib/libjson-glib-1.0.so",
		"usr/lib/pkgconfig",
		"usr/share/gir-1.0",
	}
	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	-- COPYING is a link to this file.
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		meson.test("build")
		sh.run([[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			ls "$ROOT"/usr/share/man/man1/json-glib-validate.1* >/dev/null
			printf '{"a":[1,2,{"b":null}]}' > json-glib-test.json
			"$ROOT/usr/bin/json-glib-validate" json-glib-test.json
			"$ROOT/usr/bin/json-glib-format" --prettify json-glib-test.json | grep -q '"b" : null'
			printf '{"a":' > json-glib-bad.json
			! "$ROOT/usr/bin/json-glib-validate" json-glib-bad.json
			test -s "$ROOT/usr/lib/girepository-1.0/Json-1.0.typelib"
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/json-glib-1.0/json-glib/json-glib.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" json-glib-1.0
			test -s "$ROOT/usr/share/gir-1.0/Json-1.0.gir"
		]])
	elseif sub == "docs" then
		sh.run([[test -s "$ROOT/usr/share/doc/json-glib-1.0/index.html"]])
	end
	return true
end
