local version = ZOI.VERSION or "4.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0dbd88464985051f4c43e64a4d0b7e2d65e7f6b54fd2bae4ec1790fbdf9f79348aa91d4839c72a4f66297d5a9c7b379cc34923b99b97130a5443e5b2c0cc8a9a"
-- The keys Arch Linux lists (the copies @main/kde/qca-qt6 and
-- @main/kde/bluedevil use).
local signing_keys = {
	"CB9387521E1EE0127DA804843FDBB55084CC5D84", -- Harald Sitter
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
}
-- The license texts upstream ships (it has no LICENSES/ directory).
local licenses = {
	"COPYING.LIB",
}

-- Phonon, KDE's multimedia framework (Qt 6 build, as Arch Linux's phonon-qt6:
-- PulseAudio integration, the Qt Designer plugin and the settings module). The
-- playback backends are separate: @main/kde/phonon-qt6-vlc. Upstream's tests
-- are not built: Arch Linux builds without them; test() checks the staged
-- files.
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links, CMake packages and pkg-config file

metadata({
	name = "phonon",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The multimedia framework by KDE",
	website = "https://community.kde.org/Phonon",
	git = "https://invent.kde.org/libraries/phonon",
	license = "LGPL-2.1-or-later",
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
		main = { "phononsettings" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libphonon4qt6.so",
			"libphonon4qt6experimental.so",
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
			libs = { "libphonon4qt6.so.4" },
			hints = { dnf = "phonon-qt6", pacman = "phonon-qt6" },
		},
	},
	tags = { "kde", "qt6", "multimedia", "audio", "video", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/phonon/"
				.. version
				.. "/phonon-"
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@core/pulseaudio: PulseAudio support",
					"zoi:@main/kde/qt6-tools: Designer plugin",
				},
			},
			dev = {
				required = {
					"zoi:@core/pulseaudio:dev",
					"zoi:@main/kde/phonon",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "phonon-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libphonon4qt6.so",
	"usr/lib/libphonon4qt6experimental.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- Qt 6 only, as Arch Linux.
			"-DPHONON_BUILD_QT5=OFF",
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
			test -e "$ROOT/usr/lib/libphonon4qt6.so.4"
			test -e "$ROOT/usr/lib/libphonon4qt6experimental.so.4"
			readelf -d "$ROOT/usr/lib/libphonon4qt6.so.4" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/phononsettings"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/phonon4qt6widgets.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libphonon4qt6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/phonon4qt6/phonon/abstractaudiooutput.h"
			test -f "$ROOT/usr/lib/cmake/phonon4qt6/Phonon4Qt6Config.cmake"
			test -f "$ROOT/usr/lib/cmake/phonon4qt6/Phonon4Qt6ExperimentalConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/phonon4qt6/Phonon4Qt6ConfigVersion.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion phonon4qt6)" = "$VER"
			test -L "$ROOT/usr/lib/libphonon4qt6.so"
			test -L "$ROOT/usr/lib/libphonon4qt6experimental.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
