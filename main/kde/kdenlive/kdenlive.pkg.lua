local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"1a659fb2ffeec2a1664ac1c0b8def670f89e13a959cea6dff641b28d8518328bedca5e7b2ef7d0a4aa7622f714866a4553058aae208fffa73f9dbcdf1b9af2c9"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"Apache-2.0",
	"BSD-2-Clause",
	"BSD-3-Clause",
	"BSL-1.0",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Kdenlive, KDE's non-linear video editor on MLT (@main/mlt), as Arch
-- Linux builds it: Qt 6 and KF6, KDDockWidgets (@main/kde/kddockwidgets)
-- for its panels, OpenTimelineIO (@main/opentimelineio) import and export,
-- Purpose sharing, KNewStuff downloads, the MLT thumbnailer for Dolphin,
-- the QML timeline and monitors, and the handbook; with Arch Linux's
-- backport of upstream commit 556515ed (patches/, a startup crash with a
-- global menu; the file's hash matches Arch Linux's sha256). FFmpeg's
-- programs and frei0r's effects are used at run time, and speech to text
-- through VOSK with the vosk Python module (@main/vosk-api:python, an
-- optional dependency as in Arch Linux; models are downloaded at run time),
-- and DV capture from FireWire camcorders through dvgrab (@main/dvgrab,
-- optional as in Arch Linux). Optional features whose providers are not
-- packaged: motion tracking (OpenCV in MLT), speech to text through
-- Whisper (Kdenlive runs OpenAI's Python openai-whisper on PyTorch, not
-- whisper.cpp), VR360 effects (bigsh0t), noise suppression for voice (the
-- LV2 plugin; MLT's rnnoise filter is there) and screen capture
-- (recordmydesktop). Upstream's tests are off, as Arch Linux (they need
-- MLT's full module set and a display); test() checks the staged files.

metadata({
	name = "kdenlive",
	repo = "main/kde",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A non-linear video editor for Linux using the MLT video framework",
	website = "https://apps.kde.org/kdenlive/",
	git = "https://invent.kde.org/multimedia/kdenlive",
	license = "GPL-3.0-or-later AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.1-or-later AND LGPL-3.0-or-later AND BSD-2-Clause AND BSD-3-Clause AND MIT AND Apache-2.0 AND BSL-1.0 AND CC-BY-SA-4.0 AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kdenlive", "kdenlive_render" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- a large Qt/QML application
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kdenlive" },
		hints = { dnf = "kdenlive", pacman = "kdenlive" },
	},
	tags = { "kde", "video", "editing", "multimedia", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdenlive-"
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/imath:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kddockwidgets:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-networkauth:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/mlt:dev",
					"zoi:@main/opentimelineio:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg",
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/frei0r-plugins",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kddockwidgets",
			"zoi:@main/kde/kfilemetadata",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/ktextwidgets",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-multimedia",
			"zoi:@main/kde/qt6-networkauth",
			"zoi:@main/kde/qt6-svg",
			"zoi:@main/kde/solid",
			"zoi:@main/mlt",
			"zoi:@main/opentimelineio",
		},
		optional = {
			"zoi:@main/dvgrab: DV capture from FireWire camcorders",
			"zoi:@main/kde/kimageformats: dds, xcf, exr, psd and more image formats",
			"zoi:@main/kde/qt6-imageformats: tiff, webp and more image formats",
			"zoi:@main/kde/plasma-desktop: theme configuration",
			"zoi:@main/vosk-api:python: speech to text (VOSK engine)",
		},
	},
})

local src = "kdenlive-" .. version

function build()
	once.run("built", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/fix-startup-crash.patch"]], { SRC = src })
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
			"-DBUILD_RUN_QMLLINT=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged program (linked with MLT, OTIO and KDDockWidgets), its
	-- renderer, the MLT thumbnailer, QML module and data.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/kdenlive"
		test -x "$ROOT/usr/bin/kdenlive_render"
		for lib in libmlt++-7 libopentimelineio libkddockwidgets-qt6 libKF6Purpose libKF6NewStuffCore; do
			readelf -d "$ROOT/usr/bin/kdenlive" | grep -q "$lib"
		done
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/mltpreview.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kdenlive/qmldir"
		test -f "$ROOT/usr/share/applications/org.kde.kdenlive.desktop"
		test -f "$ROOT/usr/share/config.kcfg/kdenlivesettings.kcfg"
		ls "$ROOT"/usr/share/kdenlive/effects/*.xml >/dev/null
		grep -qF "$VER" "$ROOT/usr/share/metainfo/org.kde.kdenlive.appdata.xml"
	]],
		{ VER = version }
	)
	return true
end
