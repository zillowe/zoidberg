local version = ZOI.VERSION or "2.44.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the git tag, unsigned).
local sha512 =
	"5fa8066abbfc29d7d9f07d95af2cfa2668e90381ecf1055ea449d35661b997d55e84e64ae1dedc14cf13d66912d05b1398075c560ce1aeeea7ae60a7d73c873a"
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it: images are decoded by glycin (sandboxed), so
-- gdk-pixbuf's own PNG, JPEG, TIFF and GIF loaders are off; the other
-- legacy loaders (BMP, ICO, ANI, TGA, PNM, QTIF, XBM and XPM) are built
-- in. With the introspection data, the API reference (gi-docgen) and the
-- manual pages (docutils); the thumbnailer is off (glycin-thumbnailer
-- replaces it), as are the installed tests. Arch Linux's pacman hooks are
-- Zoi hooks (hooks/): the loader cache is refreshed when packages install
-- loader modules (as librsvg's or webp-pixbuf-loader's), and removed with
-- this package.
-- Split into main (the library, the typelib and the gdk-pixbuf-* tools),
-- dev (headers, .so link, pkg-config file and GIR) and docs (Arch's
-- gdk-pixbuf2-docs).
--
-- Build cycle: libglycin's SVG loader links @main/librsvg and its GTK 4
-- library links @main/gnome/gtk4, which both link this package. The very
-- first build breaks it here: gdk-pixbuf2 without glycin, with its own
-- PNG, JPEG, TIFF and GIF loaders built in, then librsvg, gtk4 and glycin,
-- then this recipe as is.

-- First build: while true, the build goes without @main/glycin (images
-- are decoded by gdk-pixbuf's own built-in PNG, JPEG, TIFF and GIF
-- loaders, -Dglycin=disabled; see the build cycle above).
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "gdk-pixbuf2",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Image loading library",
	website = "https://gitlab.gnome.org/GNOME/gdk-pixbuf",
	git = "https://gitlab.gnome.org/GNOME/gdk-pixbuf",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Federico Mena Quintero, Emmanuele Bassi and the GdkPixbuf contributors",
		website = "https://gitlab.gnome.org/GNOME/gdk-pixbuf",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gdk-pixbuf-csource", "gdk-pixbuf-pixdata", "gdk-pixbuf-query-loaders" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgdk_pixbuf-2.0.so" },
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
			libs = { "libgdk_pixbuf-2.0.so.0" },
			hints = { dnf = "gdk-pixbuf2", pacman = "gdk-pixbuf2", apt = "libgdk-pixbuf-2.0-0" },
		},
	},
	tags = { "c", "library", "image", "gnome", "gtk" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gdk-pixbuf/" .. series .. "/gdk-pixbuf-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gdk-pixbuf/" .. series .. "/gdk-pixbuf-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The manual pages (rst2man).
					"zoi:@core/python/docutils",
					"zoi:@main/shared-mime-info",
					-- The image decoders: glycin, or on the first build
					-- the libraries gdk-pixbuf's own loaders link.
					table.unpack(first_build and {
						"zoi:@core/libjpeg-turbo",
						"zoi:@core/libpng",
						"zoi:@core/libtiff:dev",
						-- libtiff-4.pc requires libwebp.pc.
						"zoi:@core/libwebp:dev",
					} or { full_build_only("zoi:@main/glycin:dev") }),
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
					"zoi:@main/shared-mime-info",
					-- The image decoders, as for the build.
					table.unpack(first_build and {
						"zoi:@core/libjpeg-turbo",
						"zoi:@core/libpng",
						"zoi:@core/libtiff",
					} or { full_build_only("zoi:@main/glycin") }),
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gdk-pixbuf2",
					-- gdk-pixbuf-2.0.pc requires those of its loaders.
					table.unpack(first_build and {
						"zoi:@core/libjpeg-turbo",
						"zoi:@core/libpng",
						"zoi:@core/libtiff:dev",
					} or {}),
				},
			},
			docs = {},
		},
	},
})

local src = "gdk-pixbuf-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgdk_pixbuf-2.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

-- GLib tells image types by the MIME database, which a hook builds on
-- installed systems; hooks do not run in the build's.
local mime_database = [[
	test -s /usr/share/mime/mime.cache ||
		PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
]]

function prepare()
	once.run("prepared", function()
		-- 0001: animated cursors (ANI) made the glycin loader warn about
		-- what gdk-pixbuf's own ANI loader does, which fails upstream's
		-- tests. 0002 and 0003: upstream's fixes for CVE-2026-16768 (ICO)
		-- and CVE-2026-81893 (JPEG), in loaders glycin replaces, so they
		-- matter while first_build is true.
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(mime_database, {})
		meson.setup(src, "build", {
			"-Dandroid=disabled",
			"-Dbuiltin_loaders=all",
			"-Ddocumentation=true",
			first_build and "-Dgif=enabled" or "-Dgif=disabled",
			first_build and "-Dglycin=disabled" or "-Dglycin=enabled",
			"-Dgtk_doc=true",
			"-Dinstalled_tests=false",
			"-Dintrospection=enabled",
			first_build and "-Djpeg=enabled" or "-Djpeg=disabled",
			"-Dlegacy_xpm=enabled",
			"-Dman=true",
			"-Dothers=enabled",
			first_build and "-Dpng=enabled" or "-Dpng=disabled",
			"-Dthumbnailer=disabled",
			first_build and "-Dtiff=enabled" or "-Dtiff=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
		for _, hook in ipairs({ "gdk-pixbuf-query-loaders", "gdk-pixbuf-remove-loaders-cache" }) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
		end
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
		-- Upstream's tests (those of the built-in loaders; images glycin
		-- decodes need its installed loaders and sandbox), then the staged
		-- tools: gdk-pixbuf-csource converts an XPM image with the built-in
		-- loader. The slow suite has broken images that claim terabytes of
		-- pixels: with a limit on memory loading them fails, as the tests
		-- expect, where a system that overcommits would run out and kill
		-- them.
		main = [[
			meson test -C build --print-errorlogs --no-suite slow
			(
				ulimit -v 4194304
				meson test -C build --print-errorlogs --suite slow
			)
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libgdk_pixbuf-2.0.so.0"
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT/usr/lib/libgdk_pixbuf-2.0.so.0" | grep -q 'libglycin-2'
			else
				readelf -d "$ROOT/usr/lib/libgdk_pixbuf-2.0.so.0" | grep -q 'libpng'
			fi
			test -s "$ROOT/usr/lib/girepository-1.0/GdkPixbuf-2.0.typelib"
			ls "$ROOT"/usr/share/man/man1/gdk-pixbuf-query-loaders.1* >/dev/null
			cat > pixbuf-test.xpm <<'EOF'
/* XPM */
static char *test[] = {
"2 2 2 1",
"a c #FF0000",
"b c #0000FF",
"ab",
"ba"};
EOF
			"$ROOT/usr/bin/gdk-pixbuf-csource" --name=test_image pixbuf-test.xpm | grep -q 'test_image'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gdk-pixbuf-2.0/gdk-pixbuf/gdk-pixbuf.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gdk-pixbuf-2.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GdkPixbuf-2.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/gdk-pixbuf/index.html >/dev/null]],
	}
	if sub == "main" then
		sh.run(mime_database, {})
	end
	if checks[sub] then
		sh.run(checks[sub], {
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
