local version = ZOI.VERSION or "0.3.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"d3d56e4906477b68d088bf83bde666f9ea8bf383add592772aad53dd571e727f1bc0410dd020e12212ede5ff8e26cb46150a9860a6f7af29c4d195f03e946fe9"
local series = version:match("^(%d+%.%d+)")

-- A GObject library for rendering XPS (XML Paper Specification)
-- documents with cairo, as Arch Linux builds libgxps: libarchive for the
-- package, FreeType fonts, colour management with lcms2, JPEG, PNG and TIFF
-- images, the xpsto* converters (PDF, PostScript, SVG, PNG, JPEG) with their
-- man pages (DocBook XSL), introspection data and the gtk-doc reference.
-- Papers opens XPS documents with it.
-- Split into main (the library, typelib and converters), dev (headers, .so
-- link, pkg-config file and GIR) and docs.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/libgxps/" .. series .. "/libgxps-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/libgxps/" .. series .. "/libgxps-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "libgxps",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XPS Documents library",
	website = "https://gitlab.gnome.org/GNOME/libgxps",
	git = "https://gitlab.gnome.org/GNOME/libgxps",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlos Garcia Campos and the libgxps contributors",
		website = "https://gitlab.gnome.org/GNOME/libgxps",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "xpstojpeg", "xpstopdf", "xpstopng", "xpstops", "xpstosvg" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgxps.so" },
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
			libs = { "libgxps.so.2" },
			hints = { dnf = "libgxps", pacman = "libgxps", apt = "libgxps2" },
		},
	},
	tags = { "c", "library", "xps", "documents" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libarchive",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@main/cairo",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/cairo:dev",
					"zoi:@main/libgxps",
				},
			},
			docs = {},
		},
	},
})

local src = "libgxps-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgxps.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = {
	"usr/share/gtk-doc",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Denable-man=true",
			"-Denable-gtk-doc=true",
			"-Denable-test=true",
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
		-- Upstream's tests (as Arch Linux's check()), then the staged library
		-- and converters.
		main = [[
			meson test -C build --print-errorlogs
			readelf -d "$ROOT/usr/lib/libgxps.so.2" | grep -q 'libarchive'
			readelf -d "$ROOT/usr/lib/libgxps.so.2" | grep -q 'liblcms2'
			for t in xpstojpeg xpstopdf xpstopng xpstops xpstosvg; do
				test -x "$ROOT/usr/bin/$t"
				test -f "$ROOT/usr/share/man/man1/$t.1"
			done
			test -s "$ROOT/usr/lib/girepository-1.0/GXPS-0.1.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libgxps/gxps.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgxps)" = "$VER"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libgxps"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
