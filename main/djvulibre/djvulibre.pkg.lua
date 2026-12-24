local version = ZOI.VERSION or "3.5.30"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge, with its configure script); the
-- hash matches Fedora's sources file and Gentoo's Manifest (sha512). Upstream
-- signs nothing. Arch Linux builds the 3.5.30.1 git tag, for which no release
-- tarball exists; 3.5.30 is the latest release.
local sha512 =
	"b68291cd844d9f3b92acae39014a7f3c1b3e8f024053a79f527fa322683ac3d09d170cae8d4dc409249cc9d9feb3ec692cfeea22c9795a64c9418a92d22dc95c"

-- DjVuLibre, the DjVu document library and tools, as Arch Linux builds
-- djvulibre: libdjvulibre (with JPEG and TIFF support), the command-line
-- tools (ddjvu, djvused, c44, cjb2, djvm, the XML tools, ...) and their man
-- pages. The desktop integration (the DjVu MIME type and its icons) is
-- installed from the tarball's files instead of configure's desktopfiles
-- step, which runs xdg-utils and rsvg-convert at install time (as Gentoo
-- does). Papers reads DjVu documents with it.
-- Split into main (the library, tools and MIME data) and dev (headers, .so
-- link and pkg-config file).

local sources = {
	{
		url = {
			"https://downloads.sourceforge.net/djvu/djvulibre-" .. version .. ".tar.gz",
			"https://distfiles.gentoo.org/distfiles/be/djvulibre-" .. version .. ".tar.gz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "djvulibre",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Suite to create, manipulate and view DjVu ('déjà vu') documents",
	website = "https://djvu.sourceforge.net/",
	git = "https://sourceforge.net/p/djvu/djvulibre-git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Léon Bottou, Bill Riemers and the DjVuLibre contributors",
		website = "https://sourceforge.net/p/djvu/djvulibre-git",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ddjvu", "djvused", "djvutxt", "djvudump", "djvm", "c44", "cjb2" },
		dev = {},
	},
	sub_provides = {
		main = { "libdjvulibre.so" },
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
			libs = { "libdjvulibre.so.21" },
			hints = { dnf = "djvulibre-libs", pacman = "djvulibre", apt = "libdjvulibre21" },
		},
	},
	tags = { "c++", "library", "djvu", "documents" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff",
				},
			},
			dev = {
				required = {
					"zoi:@main/djvulibre",
				},
			},
		},
	},
})

local src = "djvulibre-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libdjvulibre.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-desktopfiles",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- The DjVu MIME type and its icons, from the tarball's desktopfiles/.
	sh.run(
		[[
		rm -f "$ROOT"/usr/lib/*.la
		cd "$SRC/desktopfiles"
		for i in 22 32 48 64; do
			install -Dm644 "prebuilt-hi$i-djvu.png" "$ROOT/usr/share/icons/hicolor/${i}x${i}/mimetypes/image-vnd.djvu.png"
		done
		install -Dm644 djvulibre-mime.xml "$ROOT/usr/share/mime/packages/djvulibre-mime.xml"
	]],
		{ SRC = src }
	)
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
		-- The staged tools: a page encoded with c44 from a generated image,
		-- bundled with djvm, read back by djvudump, ddjvu and djvused.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			b="$ROOT/usr/bin"
			{ printf 'P6\n64 48\n255\n'; head -c 9216 /dev/zero | tr '\0' '\200'; } > page.ppm
			"$b/c44" page.ppm page.djvu
			"$b/djvm" -c book.djvu page.djvu page.djvu
			"$b/djvudump" book.djvu | grep -q 'FORM:DJVM'
			test "$("$b/djvused" book.djvu -e n)" = 2
			"$b/ddjvu" -format=pnm -page=1 book.djvu out.pnm
			head -c 2 out.pnm | grep -q 'P[56]'
			test -f "$ROOT/usr/share/man/man1/ddjvu.1"
			test -f "$ROOT/usr/share/mime/packages/djvulibre-mime.xml"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libdjvu/ddjvuapi.h"
			# Not its version: the 3.5.30 tarball's configure says 3.5.29.
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ddjvuapi
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
