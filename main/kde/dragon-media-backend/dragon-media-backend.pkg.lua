local version = ZOI.VERSION or "0.90.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- invent.kde.org's archive of the release tag (KDE publishes no tarball for
-- it yet); the hash matches Fedora's sources file (SHA512) and Alpine
-- Linux's APKBUILD. 0.90.0 is the newest release with a published hash
-- (Arch Linux builds the 0.90.1 git tag); Elisa needs 0.90.0 or later.
local sha512 =
	"f0509bffcf12d2709c3bb07706893bc5aa22bd1ffbd5eb716141432c035eab16de0f208aac833855f8ba402b99cd167fa34556ee9fa70567b4adbd5e70fc9989"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC-BY-3.0",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Dragon Media Backend, Elisa's audio engine (FFmpeg decoding, FFT spectrum
-- through kissfft, SDL 3 and PulseAudio output sinks), as Arch Linux builds
-- it. Its CD support is off, as in Arch Linux (libcdio is not among its
-- dependencies there).
-- Alpine Linux does not run upstream's tests (they need audio devices), so
-- test() checks the staged files.
--   main: the library, audio sink plugins and QML module
--   dev:  the headers, .so link and CMake package

metadata({
	name = "dragon-media-backend",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt C++ library intended for desktop music players",
	website = "https://invent.kde.org/libraries/dragon-media-backend",
	git = "https://invent.kde.org/libraries/dragon-media-backend",
	license = "BSD-3-Clause AND CC-BY-3.0 AND CC-BY-SA-4.0 AND CC0-1.0 AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "libDragonMediaBackend.so" },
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
			libs = { "libDragonMediaBackend.so.0" },
			hints = { dnf = "dragon-media-backend", pacman = "dragon-media-backend" },
		},
	},
	tags = { "kde", "qt6", "library", "audio", "multimedia" },
	sources = {
		{
			url = "https://invent.kde.org/libraries/dragon-media-backend/-/archive/v"
				.. version
				.. "/dragon-media-backend-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sdl3:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kissfft:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sdl3",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/dragon-media-backend",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "dragon-media-backend-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libDragonMediaBackend.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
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
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libDragonMediaBackend.so.0"
			readelf -d "$ROOT/usr/lib/libDragonMediaBackend.so.0" | grep -q 'libavcodec'
			test -f "$ROOT/usr/lib/qt6/plugins/DragonMediaBackend/AudioSink/dragonpulseaudiosink.so"
			test -f "$ROOT/usr/lib/qt6/plugins/DragonMediaBackend/AudioSink/dragonsdlaudiosink.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/dragonmediabackend/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libDragonMediaBackend.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/DragonMediaBackend/dragonplayer.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/DragonMediaBackend/DragonMediaBackendConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libDragonMediaBackend.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
