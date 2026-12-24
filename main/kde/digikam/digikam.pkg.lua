local version = ZOI.VERSION or "9.2.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux also checks its signature, by the digiKam project's key
-- (D1CF2444A7858C5F2FB095B74A77747BC2386E50), whose self-signatures are
-- SHA-1 bound, which Zoi rejects: the hash is pinned without the
-- signature check.
local sha512 =
	"f5dd54a37c3ceeaa0412dc46dafd956a423a51b8a5622c0fbcbe61cae2ccd756f59db94d49c447a27b3b9482c46c20e95a4123998fcfc194403d14c0dee05b21"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/Apache-2.0.txt",
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/GPL-3.0-only.txt",
	"LICENSES/GPL-3.0-or-later.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.1-only.txt",
	"LICENSES/LGPL-2.1-or-later.txt",
	"LICENSES/LGPL-3.0-only.txt",
	"LICENSES/LicenseRef-KDE-Accepted-GPL.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
	"LICENSES/LicenseRef-Qt-Commercial.txt",
	"LICENSES/MIT.txt",
	"LICENSES/Qt-LGPL-exception-1.1.txt",
}

-- digiKam, KDE's photo management application, and Showfoto, its image editor,
-- as Arch Linux builds them: KFileMetadata, the media player (Qt Multimedia),
-- Akonadi contacts and the application styles on; face detection and
-- recognition, red-eye removal and image quality sorting through OpenCV 4.13
-- (@main/opencv; Arch Linux's OpenCV 5 patches are not needed); lens correction
-- through Lensfun; HEIF, JPEG XL, JPEG 2000 (Jasper) and RAW (libraw is bundled
-- upstream) images; ImageMagick loaders; panorama and RAW import through hugin,
-- darktable or RawTherapee when installed (not packaged); the natural-language
-- search through llama.cpp (@main/llama-cpp on @main/ggml; Arch Linux's
-- ENABLE_NLSEARCH_LLAMACPP; its language model is not packaged). Large build:
-- the 2xlarge runner. Upstream's tests are not built: Arch Linux builds
-- without them; test() checks the staged files.
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "digikam",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "An advanced digital photo management application",
	website = "https://www.digikam.org/",
	git = "https://invent.kde.org/graphics/digikam",
	license = "Apache-2.0 AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND LicenseRef-Qt-Commercial AND MIT",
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
		main = { "cleanup_digikamdb", "digikam", "digitaglinktree", "showfoto" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libdigikamcore.so",
			"libdigikamdatabase.so",
			"libdigikamgui.so",
		},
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
			libs = { "libdigikamgui.so.9.2.0" },
			hints = { dnf = "digikam", pacman = "digikam" },
		},
	},
	tags = { "kde", "qt6", "application", "photo", "graphics", "photography" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/digikam/"
				.. version
				.. "/digiKam-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- bison and flex: digiKam leaves its panorama tool out without them.
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/expat",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/x265:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/eigen",
					"zoi:@main/exiv2:dev",
					"zoi:@main/imagemagick:dev",
					"zoi:@main/jasper:dev",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libksane:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/networkauth:dev",
					"zoi:@main/kde/qt6/scxml:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/threadweaver:dev",
					"zoi:@main/lensfun:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libgphoto2:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/llama-cpp:dev",
					"zoi:@main/opencv:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/expat",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/perl",
					"zoi:@core/x265",
					"zoi:@core/xorg/libx11",
					"zoi:@core/zlib",
					"zoi:@main/exiftool",
					"zoi:@main/exiv2",
					"zoi:@main/imagemagick",
					"zoi:@main/jasper",
					"zoi:@main/kde/akonadi/contacts",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/knotifyconfig",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libksane",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/kde/qt6/networkauth",
					"zoi:@main/kde/qt6/scxml",
					"zoi:@main/kde/qt6/svg",
					"zoi:@main/kde/qt6/webengine",
					"zoi:@main/kde/solid",
					"zoi:@main/kde/sonnet",
					"zoi:@main/kde/threadweaver",
					"zoi:@main/ggml",
					"zoi:@main/lensfun",
					"zoi:@main/libglvnd",
					"zoi:@main/libgphoto2",
					"zoi:@main/libheif",
					"zoi:@main/llama-cpp",
					"zoi:@main/opencv",
				},
				optional = {
					"zoi:@main/kde/qt6/imageformats: support for additional image formats (WEBP, TIFF)",
				},
			},
			dev = {
				required = {
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/x265:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/exiv2:dev",
					"zoi:@main/imagemagick:dev",
					"zoi:@main/jasper:dev",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/digikam",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libksane:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/networkauth:dev",
					"zoi:@main/kde/qt6/scxml:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/threadweaver:dev",
					"zoi:@main/lensfun:dev",
					"zoi:@main/libgphoto2:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/opencv:dev",
				},
			},
		},
	},
})

-- The archive is digiKam-, the directory in it digikam-.
local src = "digikam-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libdigikamcore.so",
	"usr/lib/libdigikamdatabase.so",
	"usr/lib/libdigikamgui.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- As Arch Linux.
			"-DENABLE_KFILEMETADATASUPPORT=ON",
			"-DENABLE_MEDIAPLAYER=ON",
			"-DENABLE_AKONADICONTACTSUPPORT=ON",
			"-DENABLE_APPSTYLES=ON",
			"-DENABLE_NLSEARCH_LLAMACPP=ON",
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
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libdigikamcore.so.9.2.0"
			test -e "$ROOT/usr/lib/libdigikamdatabase.so.9.2.0"
			test -e "$ROOT/usr/lib/libdigikamgui.so.9.2.0"
			readelf -d "$ROOT/usr/lib/libdigikamgui.so.9.2.0" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/cleanup_digikamdb"
			test -x "$ROOT/usr/bin/digikam"
			test -x "$ROOT/usr/bin/digitaglinktree"
			test -x "$ROOT/usr/bin/showfoto"
			test -f "$ROOT/usr/lib/qt6/plugins/digikam/bqm/Bqm_AntiVignetting_Plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/digikam/dimg/DImg_HEIF_Plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/digikam/editor/Editor_AdjustCurvesTool_Plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/digikam/generic/Generic_Panorama_Plugin.so"
			test -f "$ROOT/usr/share/applications/org.kde.digikam.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.showfoto.desktop"
			readelf -d "$ROOT/usr/lib/libdigikamcore.so.9.2.0" | grep -q 'libopencv_dnn'
			readelf -d "$ROOT/usr/lib/libdigikamcore.so.9.2.0" | grep -q 'liblensfun'
			readelf -d "$ROOT"/usr/lib/libdigikam*.so.9.2.0 | grep -q 'libllama\.so'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libdigikamcore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/digikam/batchtool.h"
			test -f "$ROOT/usr/lib/cmake/DigikamCore/DigikamCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/DigikamDatabase/DigikamDatabaseConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/DigikamGui/DigikamGuiConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/DigikamCore/DigikamCoreConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libdigikamcore.so"
			test -L "$ROOT/usr/lib/libdigikamdatabase.so"
			test -L "$ROOT/usr/lib/libdigikamgui.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
