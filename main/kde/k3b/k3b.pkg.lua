local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"30eac4b88b8b9ee15875efa6727b8888a4ac6c808ce12cfafcd986ef560ffe128947d3e6e212808b19ef39be838f5b521ea57d8b06d789f348c4c14d6edea3b2"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
}

-- K3b, KDE's CD, DVD and Blu-ray burning program, as Arch Linux builds it
-- (FFmpeg, FLAC, LAME, libmad, Musepack, libsndfile, Ogg Vorbis and TagLib
-- plugins; video DVD ripping through libdvdread). It drives external programs:
-- cdrskin (@extra/libburn, which main may only depend on optionally), cdrecord
-- (@core/cdrtools), cdrdao, growisofs (dvd+rw-tools), vcdimager and cdparanoia,
-- optional as in Arch Linux. Upstream's tests are not built: Arch Linux builds
-- without them; test() checks the staged files.
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "k3b",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Feature-rich and easy to handle CD burning application",
	website = "https://apps.kde.org/k3b/",
	git = "https://invent.kde.org/multimedia/k3b",
	license = "GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later",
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
		main = { "k3b" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libk3bdevice.so",
			"libk3blib.so",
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
			libs = { "libk3blib.so.8" },
			hints = { dnf = "k3b", pacman = "k3b" },
		},
	},
	tags = { "kde", "qt6", "application", "cd-burning", "dvd", "multimedia" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/k3b-"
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lame:dev",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkcddb:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/libmad:dev",
					"zoi:@main/libmpcdec:dev",
					"zoi:@main/taglib:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libdvdread",
					"zoi:@core/libogg",
					"zoi:@core/libsamplerate",
					"zoi:@core/libsndfile",
					"zoi:@core/libvorbis",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/knotifyconfig",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkcddb",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-webengine",
					"zoi:@main/kde/solid",
					"zoi:@main/libmad",
					"zoi:@main/libmpcdec",
					"zoi:@main/taglib",
				},
				optional = {
					"zoi:@core/cdrtools: burning with cdrecord",
					"zoi:@extra/libburn: burning with cdrskin",
					"zoi:@main/cdparanoia: CD ripping",
					"zoi:@main/cdrdao: disk-at-once (DAO) mode",
					"zoi:@main/dvd+rw-tools: DVD and Blu-ray burning (growisofs)",
					"zoi:@main/vcdimager: Video CD burning",
				},
			},
			dev = {
				required = {
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/flac:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@main/kde/k3b",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkcddb:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/libmad:dev",
					"zoi:@main/libmpcdec:dev",
					"zoi:@main/taglib:dev",
				},
			},
		},
	},
})

local src = "k3b-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libk3bdevice.so",
	"usr/lib/libk3blib.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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
			test -e "$ROOT/usr/lib/libk3bdevice.so.8"
			test -e "$ROOT/usr/lib/libk3blib.so.8"
			readelf -d "$ROOT/usr/lib/libk3blib.so.8" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/k3b"
			test -f "$ROOT/usr/lib/qt6/plugins/k3b_plugins/k3baudiometainforenamerplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/k3b_plugins/kcms/kcm_k3bexternalencoder.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/videodvd.so"
			test -f "$ROOT/usr/share/applications/org.kde.k3b.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libk3bdevice.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/k3bactivepipe.h"
			test -L "$ROOT/usr/lib/libk3bdevice.so"
			test -L "$ROOT/usr/lib/libk3blib.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
