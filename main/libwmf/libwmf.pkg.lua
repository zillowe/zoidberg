local version = ZOI.VERSION or "0.2.17"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag (Caolán McNamara's maintained fork, the one
-- Arch Linux and Fedora build); the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag. Upstream signs nothing.
local sha512 =
	"758f62abf36d6993124b064eb1ec4295b0f571c02945861375474b93a1d68b4f298d64d295c836f4c34fc882192995845021ae69bb16d1e8e88630b7de4a5f08"

-- libwmf, the Windows Metafile (WMF) reader and converters, as Arch Linux
-- builds it: Arch's <stdint.h> fix, autoreconf, Ghostscript's font map and
-- the URW fonts (main/fonts/gsfonts) for its font lookups, X11, the
-- gdk-pixbuf loader, and upstream's tests. ImageMagick and GraphicsMagick
-- read WMF files with it.
--   main: libwmf-0.2.so.7, libwmflite-0.2.so.7, wmf2eps, wmf2fig, wmf2gd,
--         wmf2svg, wmf2x, libwmf-fontmap, its fonts and the gdk-pixbuf
--         loader
--   dev:  the headers, .so links, pkg-config file and libwmf-config

metadata({
	name = "libwmf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library for reading vector images in Microsoft's native Windows Metafile Format (WMF)",
	website = "https://github.com/caolanm/libwmf",
	git = "https://github.com/caolanm/libwmf",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Caolán McNamara and the wvWare developers",
		website = "https://github.com/caolanm/libwmf",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "wmf2eps", "wmf2fig", "wmf2gd", "wmf2svg", "wmf2x", "libwmf-fontmap" },
		dev = { "libwmf-config" },
	},
	sub_provides = {
		main = { "libwmf-0.2.so", "libwmflite-0.2.so" },
		dev = {},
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
			libs = { "libwmf-0.2.so.7" },
			hints = { dnf = "libwmf", pacman = "libwmf", apt = "libwmf-0.2-7" },
		},
	},
	tags = { "c", "library", "graphics", "wmf" },
	sources = {
		{
			url = "https://github.com/caolanm/libwmf/archive/v" .. version .. ".tar.gz",
			name = "libwmf-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/expat",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/gdk-pixbuf2:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@main/gdk-pixbuf2:for the gdk-pixbuf loader",
					"zoi:@main/fonts/gsfonts:the URW fonts its font map points to",
					"zoi:@main/ghostscript:Ghostscript's font map",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@main/libwmf",
				},
			},
		},
	},
})

local src = "libwmf-" .. version
local dev_files = {
	"usr/bin/libwmf-config",
	"usr/include",
	"usr/lib/libwmf.so",
	"usr/lib/libwmflite.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			sed -i '/#include <stdlib.h>/i #include <stdint.h>' src/ipa/ipa.c
			autoreconf -fi
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--with-gsfontmap=/usr/share/ghostscript/Resource/Init/Fontmap.GS",
			"--with-gsfontdir=/usr/share/fonts/gsfonts",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library links its image libraries and the gdk-pixbuf loader is
		-- built.
		main = [[
			make -C "$SRC" check
			needed="$(readelf -d "$ROOT"/usr/lib/libwmf-0.2.so.7 "$ROOT"/usr/lib/libwmflite-0.2.so.7)"
			for n in libfreetype libpng libjpeg libX11 libexpat; do
				printf '%s\n' "$needed" | grep -q "NEEDED.*$n"
			done
			ls "$ROOT"/usr/lib/gdk-pixbuf-2.0/*/loaders/io-wmf.so >/dev/null
			test -d "$ROOT/usr/share/libwmf/fonts"
			test -x "$ROOT/usr/bin/wmf2svg"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libwmf/api.h"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/libwmf.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
