local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"01098f33e649cddf32375a37676b38f3046c425ba9aa822e7a0591fe14ed3123fecad85f8ef9a4523865f17f527843156d81a7e0bec37c1f573d4b32ccd2808d"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it, with the Aspell, Hunspell, Hebrew (Hspell,
-- @main/hspell) and Finnish (Voikko, @main/libvoikko) backends. Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the libraries, plugins, QML modules, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "sonnet",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Spelling framework for Qt",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/sonnet",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-or-later",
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
		main = { "parsetrigrams6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6SonnetCore.so",
			"libKF6SonnetUi.so",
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
			libs = { "libKF6SonnetUi.so.6" },
			hints = { dnf = "kf6-sonnet", pacman = "sonnet" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "spelling" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/sonnet-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/aspell:dev",
					"zoi:@main/hspell:dev",
					"zoi:@main/hunspell:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libvoikko:dev",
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
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/aspell: spell checking with Aspell",
					"zoi:@main/hspell: spell checking for Hebrew",
					"zoi:@main/hunspell: spell checking with Hunspell",
					"zoi:@main/kde/qt6-declarative: QML bindings",
					"zoi:@main/libvoikko: Finnish support via Voikko (with @main/voikko-fi)",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/sonnet",
				},
			},
		},
	},
})

local src = "sonnet-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without
			# sonnet-test_autodetect (it needs dictionaries).
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'sonnet-test_autodetect'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6SonnetCore.so.6"
			test -e "$ROOT/usr/lib/libKF6SonnetUi.so.6"
			readelf -d "$ROOT/usr/lib/libKF6SonnetUi.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/parsetrigrams6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/sonnet/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/sonnet6widgets.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/sonnet/sonnet_aspell.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/sonnet/sonnet_hspell.so" | grep -q 'libhspell'
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/sonnet/sonnet_voikko.so" | grep -q 'libvoikko'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/SonnetCore/sonnet/backgroundchecker.h"
			test -f "$ROOT/usr/lib/cmake/KF6Sonnet/KF6SonnetConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6SonnetCore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
