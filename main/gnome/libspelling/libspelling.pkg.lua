local version = ZOI.VERSION or "0.4.11"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (libspelling-0.4.11.sha256sum on download.gnome.org). GNOME publishes
-- no signature for it (Arch Linux builds the git tag: its SSH signature is
-- not checked either).
local sha256 = "52e53ec3fba0f604cfd0931e26af7f7241a0d4f0208dd5574f43b3589f6d28b2"
local series = version:match("^(%d+%.%d+)")

-- Spell checking for GTK 4 text views and GtkSourceView buffers (GNOME
-- Text Editor, Builder, Apostrophe), built as Arch Linux's libspelling:
-- the Enchant provider (and so Hunspell and Nuspell dictionaries through
-- @main/enchant), ICU word boundaries, sysprof marks, introspection data,
-- the Vala API and the API reference (gi-docgen); upstream's tests run in
-- test() as Arch runs them. Split into main (the library and typelib), dev
-- (headers, .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- libspelling-docs).

metadata({
	name = "libspelling",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Spell checking library for GTK 4",
	website = "https://gitlab.gnome.org/GNOME/libspelling",
	git = "https://gitlab.gnome.org/GNOME/libspelling",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the libspelling contributors",
		website = "https://gitlab.gnome.org/GNOME/libspelling",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libspelling-1.so" },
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
			hints = { dnf = "libspelling", pacman = "libspelling", apt = "libspelling-1-2" },
		},
	},
	tags = { "c", "library", "spell-checking", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libspelling/" .. series .. "/libspelling-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libspelling/" .. series .. "/libspelling-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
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
					"zoi:@core/icu",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/enchant:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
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
					"zoi:@main/enchant",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/gtksourceview5",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libspelling",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- A dictionary for upstream's tests.
			"zoi:@main/enchant:hunspell",
		},
	},
})

local src = "libspelling-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libspelling-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true", "-Denchant=enabled", "-Dinstall-static=false" })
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

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- library and its Enchant provider.
		main = [[
			meson test -C build --print-errorlogs
			ls "$ROOT"/usr/lib/libspelling-1.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libspelling-1.so.? | grep -q 'libenchant-2'
			test -s "$ROOT/usr/lib/girepository-1.0/Spelling-1.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libspelling-1/libspelling.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libspelling-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Spelling-1.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
