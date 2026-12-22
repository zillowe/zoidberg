local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"53bc14c6f8aa6971a4b1464d9afbf1f71a8fcc1dc46de383fbae1eba0f2ab26380ebf92a5a0772ac65992171d4aec16544eefbec77f14957fce440e0b2f6c0fb"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}

-- Gwenview, KDE's image viewer, as Arch Linux builds it: the application,
-- the importer, its KPart, Baloo for ratings and tags (Arch Linux's
-- semantic info backend), RAW pictures through @main/kde/libkdcraw, FITS
-- through @main/cfitsio, colour management (lcms2), annotation through
-- @main/kde/kimageannotator, activities and sharing (Purpose).
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching
-- (thumbnailprovider|placetreemodel|urlutils|importer|contextmanager)test
-- are left out, as Alpine Linux leaves them out.

metadata({
	name = "gwenview",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A fast and easy to use image viewer",
	website = "https://apps.kde.org/gwenview/",
	git = "https://invent.kde.org/graphics/gwenview",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later AND GFDL-1.2-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "gwenview", "gwenview_importer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gwenview" },
		hints = { dnf = "gwenview", pacman = "gwenview" },
	},
	tags = { "kde", "image-viewer", "photo", "graphics", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/gwenview-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cfitsio:dev",
					"zoi:@main/exiv2:dev",
					"zoi:@main/kde/baloo:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorpicker:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kimageannotator:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdcraw:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/lcms2",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libtiff",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@main/cfitsio",
			"zoi:@main/exiv2",
			"zoi:@main/kde/baloo",
			"zoi:@main/kde/kcolorpicker",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kfilemetadata",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kimageannotator",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkdcraw",
			"zoi:@main/kde/plasma-activities",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-multimedia",
			"zoi:@main/kde/qt6-svg",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@main/kde/kimageformats: XCF, EXR, PSD and more image formats",
			"zoi:@main/kde/qt6-imageformats: TIFF, WebP and more image formats",
		},
	},
})

local src = "gwenview-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
			"-DGWENVIEW_SEMANTICINFO_BACKEND=Baloo",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.DOC")
end

function test()
	-- Upstream's tests, on Qt's offscreen platform with a private home
	-- and runtime directory.
	sh.run([[
		rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
		HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
			dbus-run-session -- ctest --test-dir build --output-on-failure -E '(thumbnailprovider|placetreemodel|urlutils|importer|contextmanager)test'
	]])
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libgwenviewlib.so.5"
		test -x "$ROOT/usr/bin/gwenview"
		test -x "$ROOT/usr/bin/gwenview_importer"
		readelf -d "$ROOT/usr/lib/libgwenviewlib.so.5" | grep -q 'libexiv2'
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/slideshowfileitemaction.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/gvpart.so"
		test -f "$ROOT/usr/share/applications/org.kde.gwenview.desktop"
		test -f "$ROOT/usr/share/applications/org.kde.gwenview_importer.desktop"
	]],
		{ VER = version }
	)
	return true
end
