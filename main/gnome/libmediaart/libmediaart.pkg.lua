local version = ZOI.VERSION or "1.9.7"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"b56de8114b4ffe70c02796829f49dc169a9f8e4d3fee58afcc8681d2341488d2222b2cbc222d6ed961c1a8b552f0a2d3080c427e0ce1ccb8dffb8a1c10820129"
local series = version:match("^(%d+%.%d+)")

-- Media art (album covers) extraction and caching for GNOME's media
-- applications, as Arch Linux builds libmediaart: the gdk-pixbuf backend,
-- introspection data, the Vala API and the gtk-doc reference. As Arch Linux,
-- the test cover image's alpha channel is removed before the tests (with
-- ImageMagick), which otherwise compare it against a JPEG.
-- Split into main (the library and typelib), dev (headers, .so link,
-- pkg-config file, GIR and vapi) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/libmediaart/" .. series .. "/libmediaart-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/libmediaart/" .. series .. "/libmediaart-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "libmediaart",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for handling media art caches",
	website = "https://gitlab.gnome.org/GNOME/libmediaart",
	git = "https://gitlab.gnome.org/GNOME/libmediaart",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martyn Russell, Sam Thursfield and the libmediaart contributors",
		website = "https://gitlab.gnome.org/GNOME/libmediaart",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmediaart-2.0.so" },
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
			libs = { "libmediaart-2.0.so.0" },
			hints = { dnf = "libmediaart", pacman = "libmediaart", apt = "libmediaart-2.0-0" },
		},
	},
	tags = { "c", "library", "multimedia", "gnome" },
	sources = sources,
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/imagemagick",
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
					"zoi:@main/gdk-pixbuf2",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/libmediaart",
				},
			},
			docs = {},
		},
	},
})

local src = "libmediaart-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmediaart-2.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = {
	"usr/share/gtk-doc",
}

function prepare()
	once.run("prepared", function()
		sh.run([[magick "$SRC/tests/cover.png" -alpha off "$SRC/tests/cover.png"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dimage_library=gdk-pixbuf",
			"-Dgtk_doc=true",
			"-Dtests=true",
		})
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
		-- Upstream's tests (as Arch Linux's check()), then the staged library.
		main = [[
			meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libmediaart-2.0.so.0" | grep -q 'libgdk_pixbuf-2.0'
			test -s "$ROOT/usr/lib/girepository-1.0/MediaArt-2.0.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmediaart-2.0/libmediaart/mediaart.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmediaart-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/MediaArt-2.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/libmediaart-2.0.vapi"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libmediaart"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
