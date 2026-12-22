local version = ZOI.VERSION or "1.9.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature.
local sha512 =
	"d65e367bf692dbfcf502dbd50ae498af496dd28af81ff5ab2e2f99b9e314838c499bfea2cb84ab4a35721fd9795a46cbfe46e78e210a1d2076d14d0722f07496"
-- Nicolas Fella (listed by Arch Linux), who signed 1.9.0. keys.openpgp.org
-- does not serve the key, so the committed copy is keyserver.ubuntu.com's
-- (as @main/kde/extra-cmake-modules'). Arch Linux also lists Jonathan
-- Riddell (2D1D5B0588357787DE9EE225EC94D18F7F05997E); a release he signs
-- needs his key added.
local signing_keys = {
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1",
}

-- As Arch Linux builds it: Qt bindings for libpulse (with its GLib main
-- loop), used by Plasma's audio applet and KDE Connect. Upstream's tests
-- need a running PulseAudio-compatible server, so they stay off (as Arch
-- Linux); the staged library is checked instead.
--   main: libKF6PulseAudioQt
--   dev:  the headers, .so link, pkg-config file, CMake package and
--         metatypes

metadata({
	name = "pulseaudio-qt",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt bindings for libpulse",
	website = "https://invent.kde.org/libraries/pulseaudio-qt",
	git = "https://invent.kde.org/libraries/pulseaudio-qt",
	license = "LGPL-2.1-only OR LGPL-3.0-only OR LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libKF6PulseAudioQt.so" },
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
			libs = { "libKF6PulseAudioQt.so.5" },
			hints = { dnf = "pulseaudio-qt", pacman = "pulseaudio-qt" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "audio", "pulseaudio", "kde" },
	sources = {
		{
			url = "https://download.kde.org/stable/pulseaudio-qt/pulseaudio-qt-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2:devel",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@core/pulseaudio:glib2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@core/pulseaudio:dev",
					"zoi:@main/kde/pulseaudio-qt",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "pulseaudio-qt-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libKF6PulseAudioQt.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/lib/qt6/metatypes",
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

	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6PulseAudioQt.so.5"
			readelf -d "$ROOT/usr/lib/libKF6PulseAudioQt.so.5" | grep -q 'libpulse-mainloop-glib'
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KF6PulseAudioQt/PulseAudioQt/Card"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6PulseAudioQt)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/KF6PulseAudioQt/KF6PulseAudioQtConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
