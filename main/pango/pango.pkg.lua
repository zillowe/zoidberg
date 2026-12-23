local version = ZOI.VERSION or "1.59.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 =
	"2bb2eb17c8a23c3ba61686b3f5d19fbf00f440e8f53ac99c8b5bd257555e196e48c1c287f7d6605a19ef6bc102d0c22382b7fd56fcd089274eaccd4300a00c9f"
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it: cairo, FreeType and fontconfig, Xft, FriBidi,
-- HarfBuzz, libthai and sysprof capture, with the introspection data, the
-- API reference (gi-docgen) and the manual pages (help2man and docutils).
-- Upstream's tests run in test().
-- Split into main (the libraries, the typelibs and pango-view,
-- pango-list and pango-segmentation), dev (headers, .so links, pkg-config
-- files and GIR) and docs (Arch's pango-docs).

metadata({
	name = "pango",
	repo = "main",
	version = version,
	-- As in Arch Linux, whose earlier pango versions had a larger number.
	epoch = 1,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for layout and rendering of text",
	website = "https://www.pango.org/",
	git = "https://gitlab.gnome.org/GNOME/pango",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Owen Taylor, Behdad Esfahbod, Matthias Clasen and the Pango contributors",
		website = "https://www.pango.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "pango-list", "pango-segmentation", "pango-view" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libpango-1.0.so",
			"libpangocairo-1.0.so",
			"libpangoft2-1.0.so",
			"libpangoxft-1.0.so",
		},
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
			libs = { "libpango-1.0.so.0", "libpangocairo-1.0.so.0", "libpangoft2-1.0.so.0" },
			hints = { dnf = "pango", pacman = "pango", apt = "libpango-1.0-0" },
		},
	},
	tags = { "c", "library", "text", "font", "layout", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/pango/" .. series .. "/pango-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/pango/" .. series .. "/pango-" .. version .. ".tar.xz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					-- The manual pages.
					"zoi:@core/help2man",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libthai",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@main/cairo:dev",
					-- A second font for the tests, with Arabic letters.
					"zoi:@main/fonts/ttf-dejavu",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libthai",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxft",
					"zoi:@core/xorg/libxrender",
					"zoi:@main/cairo",
				},
			},
			dev = {
				required = {
					"zoi:@core/fribidi:dev",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libthai",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/pango",
				},
			},
			docs = {},
		},
	},
})

local src = "pango-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpango-1.0.so",
	"usr/lib/libpangocairo-1.0.so",
	"usr/lib/libpangoft2-1.0.so",
	"usr/lib/libpangoxft-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		-- This test measures the digits of the system's default font, and
		-- expects Noto Sans's.
		sh.run([[sed -i '/"\/pango\/font\/boxes\/font-metrics"/d' "$SRC/tests/test-font-data.c"]], { SRC = src })
		meson.setup(src, "build", {
			"-Ddocumentation=true",
			"-Dman-pages=true",
			"-Dsysprof=enabled",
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
		-- Upstream's tests, then pango-view renders a line with the staged
		-- libraries. The tests expect Cantarell as the default font (with
		-- its small capitals and digit widths): the copy upstream ships for
		-- them is installed for this user only.
		main = [[
			mkdir -p tmp fontdata/fonts fontconf/fontconfig
			cp "$SRC/tests/fonts/Cantarell-VF.otf" fontdata/fonts/
			cat > fontconf/fontconfig/fonts.conf <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
	<alias binding="same">
		<family>sans-serif</family>
		<prefer><family>Cantarell</family></prefer>
	</alias>
</fontconfig>
EOF
			export XDG_DATA_HOME="$PWD/fontdata" XDG_CONFIG_HOME="$PWD/fontconf"
			fc-match sans-serif family | grep -q Cantarell
			TMPDIR="$PWD/tmp" meson test -C build --print-errorlogs
			rm -r tmp
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -s "$ROOT/usr/lib/girepository-1.0/Pango-1.0.typelib"
			ls "$ROOT"/usr/share/man/man1/pango-view.1* >/dev/null
			LC_ALL=C.UTF-8 "$ROOT/usr/bin/pango-view" --no-display --text='Zoi ثلاثة' --output=pango-test.png
			head -c 8 pango-test.png | grep -q 'PNG'
			"$ROOT/usr/bin/pango-list" | grep -q 'family name:'
		]],
		dev = [[
			test -f "$ROOT/usr/include/pango-1.0/pango/pango.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion pango)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pangocairo pangoft2 pangoxft
			test -s "$ROOT/usr/share/gir-1.0/Pango-1.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/Pango/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
