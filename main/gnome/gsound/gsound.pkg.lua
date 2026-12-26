local version = ZOI.VERSION or "1.0.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for the tarball (Arch Linux builds the signed git tag, which needs a
-- checkout).
local sha512 =
	"5d7c4f17154b840abb94b432c33ba950929ddc5aba8c2795b54834d6c6b0280d3d8846acebb1e4e02688045bfb44cfac7dbb96fef44af5a73a12a70f3ece84eb"
local series = version:match("^(%d+%.%d+)")

-- A GObject wrapper around libcanberra for playing event sounds (GNOME
-- Clocks, Settings, gnome-shell extensions), built as Arch Linux's gsound:
-- the gsound-play tool, introspection data, the Vala API and the gtk-doc
-- reference. Split into main (the library, typelib and gsound-play), dev
-- (headers, .so link, pkg-config file, GIR and vapi) and docs (the API
-- reference).

metadata({
	name = "gsound",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small library for playing system sounds",
	website = "https://gitlab.gnome.org/GNOME/gsound",
	git = "https://gitlab.gnome.org/GNOME/gsound",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tristan Brindle and the GSound contributors",
		website = "https://gitlab.gnome.org/GNOME/gsound",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gsound-play" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgsound.so" },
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
			libs = { "libgsound.so.0" },
			hints = { dnf = "gsound", pacman = "gsound", apt = "libgsound0t64" },
		},
	},
	tags = { "c", "library", "sound", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gsound/" .. series .. "/gsound-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gsound/" .. series .. "/gsound-" .. version .. ".tar.xz",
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
					"zoi:@core/gtk-doc",
					"zoi:@core/libcanberra",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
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
					"zoi:@core/libcanberra",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gsound",
				},
			},
			docs = {},
		},
	},
})

local src = "gsound-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgsound.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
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
		-- The staged library, its typelib, and gsound-play starts.
		main = [[
			test -e "$ROOT/usr/lib/libgsound.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/GSound-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libgsound.so.0" | grep -q 'libcanberra'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gsound-play" --help >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/gsound.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gsound)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GSound-1.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/gsound-$VER"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
