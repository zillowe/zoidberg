local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, checked against its signature, made with the
-- key Arch Linux lists (Arch Linux builds the git tag).
local sha512 =
	"853393fe23daec3edeae582e519dae998d6d2be43fbe2dc4d62546e0839069a3241cc3fda77e19557ee441b572ac6fdf78df919d74fddb5318477995590cab23"
-- Albert Astals Cid (listed by Arch Linux).
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7",
}
-- upstream's test documents (GitLab's archive; the hash matches Gentoo's
-- Manifest, sha512), and the one added since, up to the commit Arch Linux
-- pairs with the release.
local test_commit = "48b6219b84fc0a708040cb279d51095cc4e1c603"
local test_sha512 =
	"cffca02e949829a82533b0d9241de01d016f3f2b29d00b5582cdd1dabd2d97aadf78d9a23fcd083d59a49e3c482efad02af1ed592a93231477b74299af86cfa4"
local new_test_commit = "0ef006dca68d2206387eca1d36ae06733812e387"

-- As Arch Linux builds its poppler pkgbase (CMake, the unstable API
-- headers, Splash (with Boost's headers) and cairo output, the C++ and
-- GLib frontends, libcurl, NSS and GPGME signatures, Little CMS, OpenJPEG,
-- Brotli, libjpeg, libpng, libtiff and HarfBuzz, the pdf* utilities and the
-- GLib API reference with gtk-doc), split as Arch Linux splits it:
--   main: libpoppler, libpoppler-cpp and the pdf* utilities
--   glib: libpoppler-glib and its typelib (Arch's poppler-glib)
--   qt5:  libpoppler-qt5 with its headers, .so link and pkg-config file
--         (Arch's poppler-qt5)
--   qt6:  libpoppler-qt6 likewise (Arch's poppler-qt6); so dev pulls in
--         no Qt
--   dev:  headers, .so links, pkg-config files and the GIR of the others
--   docs: the poppler-glib API reference (gtk-doc)
-- Signatures through both NSS (the default backend, as Arch) and GPGME
-- (@main/gpgmepp, as Arch). The GTK test programs (poppler-glib-demo,
-- gtk-test, pdf-inspector) are built, as upstream's default and Arch
-- Linux, but not installed (neither does Arch).
-- Upstream's tests run with its test documents.

metadata({
	name = "poppler",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "PDF rendering library based on xpdf 3.0",
	website = "https://poppler.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/poppler/poppler",
	license = "GPL-2.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT AND HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Albert Astals Cid and the poppler contributors",
		website = "https://poppler.freedesktop.org/",
	},
	sub_packages = { "main", "glib", "qt5", "qt6", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"pdfattach",
			"pdfdetach",
			"pdffonts",
			"pdfimages",
			"pdfinfo",
			"pdfseparate",
			"pdfsig",
			"pdftocairo",
			"pdftohtml",
			"pdftoppm",
			"pdftops",
			"pdftotext",
			"pdfunite",
		},
		glib = {},
		qt5 = {},
		qt6 = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libpoppler.so", "libpoppler-cpp.so" },
		glib = { "libpoppler-glib.so" },
		qt5 = { "libpoppler-qt5.so" },
		qt6 = { "libpoppler-qt6.so" },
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
			libs = { "libpoppler-cpp.so.3" },
			commands = { "pdftotext", "pdfinfo" },
			hints = { dnf = "poppler-utils", pacman = "poppler", apt = "poppler-utils" },
		},
		glib = {
			libs = { "libpoppler-glib.so.8" },
			hints = { dnf = "poppler-glib", pacman = "poppler-glib", apt = "libpoppler-glib8" },
		},
		qt5 = {
			libs = { "libpoppler-qt5.so.1" },
			hints = { dnf = "poppler-qt5", pacman = "poppler-qt5", apt = "libpoppler-qt5-1t64" },
		},
		qt6 = {
			libs = { "libpoppler-qt6.so.3" },
			hints = { dnf = "poppler-qt6", pacman = "poppler-qt6", apt = "libpoppler-qt6-3" },
		},
	},
	tags = { "c++", "library", "pdf", "document", "rendering" },
	sources = {
		{
			url = "https://poppler.freedesktop.org/poppler-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/poppler/test/-/archive/"
					.. test_commit
					.. "/test-"
					.. test_commit
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/21/poppler-test-" .. test_commit .. ".tar.bz2",
			},
			sha512 = test_sha512,
		},
		{
			url = "https://gitlab.freedesktop.org/poppler/test/-/raw/"
				.. new_test_commit
				.. "/unittestcases/richmedia_instance_asset.pdf",
			name = "richmedia_instance_asset.pdf",
			sha512 = "80ab19ea879be20c71adcf9a49b43dfdc9cb5739ed42216adeb9e92d711c505a6eecf1733061742831fcba99eacf86ba49ca6175ec9fecb8aa30dfafacc9e097",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openjpeg2:dev",
					-- OpenJPEG's CMake package stops without its tools
					"zoi:@core/openjpeg2:tools",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					-- header-only use in Splash: no run-time dependency
					"zoi:@main/boost:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt6/base:dev",
					-- CJK fonts for upstream's tests (Arch Linux's
					-- checkdepends).
					"zoi:@main/fonts/noto-fonts-cjk",
					"zoi:@main/poppler-data",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/curl",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/gpgmepp",
				},
				optional = {
					"zoi:@main/poppler-data: encoding data to display CJK and Cyrillic PDFs (highly recommended)",
				},
			},
			glib = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/poppler",
				},
			},
			qt5 = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/poppler",
				},
			},
			qt6 = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/poppler",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/poppler",
					"zoi:@main/poppler:glib",
					-- Its .pc files require these.
					"zoi:@core/lcms2:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@main/gpgmepp:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "poppler-" .. version
local testdata = "test-" .. test_commit
local glib_files = {
	"usr/lib/libpoppler-glib.so.*",
	"usr/lib/girepository-1.0",
}
local qt5_files = {
	"usr/include/poppler/qt5",
	"usr/lib/libpoppler-qt5.so*",
	"usr/lib/pkgconfig/poppler-qt5.pc",
}
local qt6_files = {
	"usr/include/poppler/qt6",
	"usr/lib/libpoppler-qt6.so*",
	"usr/lib/pkgconfig/poppler-qt6.pc",
}
local dev_files = {
	"usr/include",
	"usr/lib/libpoppler.so",
	"usr/lib/libpoppler-cpp.so",
	"usr/lib/libpoppler-glib.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- Poppler refuses the build type None; this one is -O2 -g.
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DENABLE_UNSTABLE_API_ABI_HEADERS=ON",
			"-DENABLE_GTK_DOC=ON",
			"-DENABLE_GLIB=ON",
			"-DENABLE_CPP=ON",
			"-DENABLE_UTILS=ON",
			"-DENABLE_LIBCURL=ON",
			"-DENABLE_NSS3=ON",
			"-DENABLE_LCMS=ON",
			"-DENABLE_LIBOPENJPEG=openjpeg2",
			"-DENABLE_LIBJPEG=ON",
			"-DENABLE_LIBTIFF=ON",
			"-DWITH_PNG=ON",
			"-DENABLE_HARFBUZZ=ON",
			"-DWITH_GObjectIntrospection=ON",
			"-DENABLE_QT5=ON",
			"-DENABLE_QT6=ON",
			"-DENABLE_GPGME=ON",
			"-DENABLE_BOOST=ON",
			"-DENABLE_BROTLI=ON",
			"-DBUILD_GTK_TESTS=ON",
			"-DINSTALL_GLIB_DEMO=OFF",
			"-DBUILD_CPP_TESTS=ON",
		})
		-- The test documents, by absolute path.
		sh.run([[
			cp richmedia_instance_asset.pdf "$TESTDATA/unittestcases/"
			cmake -S "$SRC" -B build -DTESTDATADIR="$PWD/$TESTDATA"
		]], { SRC = src, TESTDATA = testdata })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(glib_files)
		files.remove(qt5_files)
		files.remove(qt6_files)
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "glib" then
		files.keep(glib_files)
	elseif sub == "qt5" then
		files.keep(qt5_files)
	elseif sub == "qt6" then
		files.keep(qt6_files)
	elseif sub == "dev" then
		files.remove(qt5_files)
		files.remove(qt6_files)
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING3")
	zlicense(src .. "/README-XPDF")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests with its test documents (Arch Linux's check();
		-- the Qt 5 and Qt 6 ones offscreen),
		-- then the staged utilities on a PDF made with pdftocairo.
		main = [[
			LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure -j"$(nproc)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libpoppler-cpp.so.3"
			ls "$ROOT"/usr/lib/libpoppler.so.* >/dev/null
			readelf -d "$ROOT"/usr/lib/libpoppler.so.[0-9]* | grep -q 'libgpgmepp'
			readelf -d "$ROOT"/usr/lib/libpoppler.so.[0-9]* | grep -q 'libnss3'
			readelf -d "$ROOT"/usr/lib/libpoppler.so.[0-9]* | grep -q 'libbrotlidec'
			pdf="$(ls "$TESTDATA"/unittestcases/*.pdf | head -1)"
			"$ROOT/usr/bin/pdfinfo" "$pdf" | grep -q '^Pages:'
			"$ROOT/usr/bin/pdftoppm" -png -r 36 -f 1 -l 1 "$pdf" poppler-test
			ls poppler-test*.png >/dev/null
			"$ROOT/usr/bin/pdftocairo" -pdf -f 1 -l 1 "$pdf" poppler-test.pdf
			head -c 5 poppler-test.pdf | grep -q '%PDF'
			"$ROOT/usr/bin/pdfsig" -v 2>&1 | grep -q "$VER"
			# The GTK test programs are built, not installed (as Arch).
			test -x build/glib/demo/poppler-glib-demo
			test ! -e "$ROOT/usr/bin/poppler-glib-demo"
		]],
		glib = [[
			ls "$ROOT"/usr/lib/libpoppler-glib.so.8* >/dev/null
			test -s "$ROOT/usr/lib/girepository-1.0/Poppler-0.18.typelib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/poppler/glib/poppler.h"
			test -f "$ROOT/usr/include/poppler/cpp/poppler-document.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion poppler)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" poppler-glib poppler-cpp
			test -s "$ROOT/usr/share/gir-1.0/Poppler-0.18.gir"
		]],
		-- Upstream's Qt 5 and Qt 6 tests ran with main's; the staged frontend links
		-- QtGui and ships its headers and pkg-config file.
		qt5 = [[
			test -e "$ROOT/usr/lib/libpoppler-qt5.so.1"
			readelf -d "$ROOT/usr/lib/libpoppler-qt5.so.1" | grep -q 'libQt5Gui'
			test -f "$ROOT/usr/include/poppler/qt5/poppler-qt5.h"
			grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/poppler-qt5.pc"
		]],
		qt6 = [[
			test -e "$ROOT/usr/lib/libpoppler-qt6.so.3"
			readelf -d "$ROOT/usr/lib/libpoppler-qt6.so.3" | grep -q 'libQt6Gui'
			test -f "$ROOT/usr/include/poppler/qt6/poppler-qt6.h"
			grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/poppler-qt6.pc"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/poppler/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version, TESTDATA = testdata })
	end
	return true
end
