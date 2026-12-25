local version = ZOI.VERSION or "0.5.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"230813b70d8ba3aa42c0dd200dcaa8c0308d697eb87b09be244f766a3526b1f31869d069b374329bc6ceedd851c900faa44710a6a97b4ce678304bb39f3e0636"
local series = version:match("^(%d+%.%d+)")

-- A GObject to SQLite object mapper (GNOME Games, Podcasts, Notes'
-- predecessors, grilo plugins), built as Arch Linux's gom: introspection
-- data with its PyGObject override and the API reference (gi-docgen);
-- upstream's tests run in test() as Arch runs them. Split into main (the
-- library, typelib and override), dev (headers, .so link, pkg-config file
-- and GIR) and docs (Arch's gom-docs).

metadata({
	name = "gom",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GObject to SQLite object mapper library",
	website = "https://gitlab.gnome.org/GNOME/gom",
	git = "https://gitlab.gnome.org/GNOME/gom",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert, Bastien Nocera and the Gom contributors",
		website = "https://gitlab.gnome.org/GNOME/gom",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgom-1.0.so" },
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
			libs = { "libgom-1.0.so.0" },
			hints = { dnf = "gom", pacman = "gom", apt = "libgom-1.0-0t64" },
		},
	},
	tags = { "c", "library", "database", "sqlite", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gom/" .. series .. "/gom-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gom/" .. series .. "/gom-" .. version .. ".tar.xz",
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
					"zoi:@core/python",
					"zoi:@core/sqlite",
					-- The tests' images.
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/python/pygobject",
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
					"zoi:@core/sqlite",
				},
				optional = {
					"zoi:@main/python/pygobject:the Python override",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gom",
				},
			},
			docs = {},
		},
	},
})

local src = "gom-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgom-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Denable-gtk-doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

-- gdk-pixbuf tells image types by the MIME database, which a hook builds on
-- installed systems; hooks do not run in the build's.
local mime_database = [[
	test -s /usr/share/mime/mime.cache ||
		PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
]]

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run(mime_database, {})
	end
	local checks = {
		-- Upstream's tests, as Arch Linux runs them; then the staged library
		-- and its PyGObject override.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libgom-1.0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Gom-1.0.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/Gom.py >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/gom-1.0/gom/gom.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gom-1.0)" = "$VER"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
