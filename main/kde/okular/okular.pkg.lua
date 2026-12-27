local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"28705d3b6bf01710c02bc8ff77fd352468756bf891eff3c967d1140e7b21d94a8dda8128719c7db980c1e4de989b4e5a83a9c098095cf9f710a6bbcab29fe14f"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"GFDL-1.2-or-later",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
	"X11",
}

-- Okular, KDE's document viewer, as Arch Linux builds it: the application,
-- its KPart and core library, and the generators for PDF (@main/poppler),
-- PostScript (libspectre), DjVu, TIFF, comic books, Markdown (discount),
-- FictionBook, plain text, images, XPS, EPub (@main/ebook-tools) and
-- Mobipocket (@main/kde/kdegraphics-mobipocket), with text-to-speech (Qt
-- Speech) and sharing (Purpose). As in Arch Linux, the EPub and Mobipocket
-- libraries are optional: their generators load only when the library is
-- installed.
-- Upstream's shell test runs in test() on Qt's offscreen platform, the one
-- Alpine Linux's check() runs (the others need OpenGL or a session; Arch
-- Linux builds without them).
--   main: the application, core library, generators, KPart and data
--   dev:  the core library headers, .so link and CMake package

metadata({
	name = "okular",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Document Viewer",
	website = "https://apps.kde.org/okular/",
	git = "https://invent.kde.org/graphics/okular",
	license = "BSD-2-Clause AND BSD-3-Clause AND GFDL-1.2-or-later AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT AND X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "okular" },
		dev = {},
	},
	sub_provides = {
		main = { "libOkular6Core.so" },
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
			libs = { "libOkular6Core.so.5" },
			commands = { "okular" },
			hints = { dnf = "okular", pacman = "okular" },
		},
	},
	tags = { "kde", "pdf", "document-viewer", "ebook", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/okular-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/discount:dev",
					"zoi:@main/djvulibre:dev",
					"zoi:@main/ebook-tools:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdegraphics-mobipocket:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkexiv2:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/threadweaver:dev",
					"zoi:@main/libspectre:dev",
					"zoi:@main/poppler:dev",
					"zoi:@main/poppler:qt6",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libtiff",
					"zoi:@core/zlib",
					"zoi:@main/discount",
					"zoi:@main/djvulibre",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkexiv2",
					"zoi:@main/kde/purpose",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/kde/qt6-speech",
					"zoi:@main/kde/qt6/svg",
					"zoi:@main/kde/threadweaver",
					"zoi:@main/libspectre",
					"zoi:@main/poppler:qt6",
				},
				optional = {
					"zoi:@main/ebook-tools: EPub support",
					"zoi:@main/kde/kdegraphics-mobipocket: Mobipocket support",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/okular",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "okular-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libOkular6Core.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure -R '^shelltest'
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libOkular6Core.so.5"
			test -x "$ROOT/usr/bin/okular"
			readelf -d "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_poppler.so" | grep -q 'libpoppler-qt6'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/okularpart.so"
			test -f "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_comicbook.so"
			test -f "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_djvu.so"
			test -f "$ROOT/usr/share/applications/okularApplication_comicbook.desktop"
			test -f "$ROOT/usr/share/applications/okularApplication_djvu.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libOkular6Core.so"
			test -f "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_epub.so"
			test -f "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_mobi.so"
			test -f "$ROOT/usr/lib/qt6/plugins/okular_generators/okularGenerator_md.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/okular/core/action.h"
			test -f "$ROOT/usr/include/okular/core/annotations.h"
			test -f "$ROOT/usr/lib/cmake/Okular6/Okular6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libOkular6Core.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
