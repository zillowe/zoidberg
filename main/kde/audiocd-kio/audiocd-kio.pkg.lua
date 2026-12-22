local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"69149ba5b499e7d26b4ef93deb17d06b339f8654d06e47f97bcf92902ce2e7c98da750ec164d5f23b89dbc636cf0b8d9625659d4268e40e226650a6e63db5016"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships (it has no LICENSES/ directory).
local licenses = {
	"COPYING",
	"COPYING.DOC",
}

-- The KIO worker that rips audio CDs (audiocd:/ in Dolphin) through cdparanoia,
-- with WAV, FLAC, Ogg Vorbis and MP3 (LAME) encoders and libkcddb lookups, and
-- its settings module, as Arch Linux builds it. The Opus encoder runs opusenc
-- from @main/opus-tools when it is installed (an optional dependency, as in
-- Arch Linux; no build flag). Upstream's tests are not built: Arch
-- Linux builds without them; test() checks the staged files.
--   main: the library, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "audiocd-kio",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Kioslave for accessing audio CDs",
	website = "https://apps.kde.org/kio_audiocd/",
	git = "https://invent.kde.org/multimedia/audiocd-kio",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libaudiocdplugins.so",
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
			libs = { "libaudiocdplugins.so.5" },
			hints = { dnf = "kio-audiocd", pacman = "audiocd-kio" },
		},
	},
	tags = { "kde", "qt6", "kio", "audio-cd", "cd-ripping", "multimedia", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/audiocd-kio-"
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
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lame:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/cdparanoia:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkcddb:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libogg",
					"zoi:@core/libvorbis",
					"zoi:@main/cdparanoia",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/libkcddb",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/solid",
				},
				optional = {
					"zoi:@main/opus-tools: Opus encoding (opusenc)",
				},
			},
			dev = {
				required = {
					"zoi:@core/flac:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@main/cdparanoia:dev",
					"zoi:@main/kde/audiocd-kio",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkcddb:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
})

local src = "audiocd-kio-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libaudiocdplugins.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
			test -e "$ROOT/usr/lib/libaudiocdplugins.so.5"
			readelf -d "$ROOT/usr/lib/libaudiocdplugins.so.5" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/audiocd/libaudiocd_encoder_flac.so"
			test -f "$ROOT/usr/lib/qt6/plugins/audiocd/libaudiocd_encoder_opus.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/audiocd.so"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings_qwidgets/kcm_audiocd.so"
			test -f "$ROOT/usr/share/applications/kcm_audiocd.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libaudiocdplugins.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/audiocdplugins/audiocdencoder.h"
			test -L "$ROOT/usr/lib/libaudiocdplugins.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
