local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"7ef738bec52cd85175d4899467fa670cc647e28caf5e94ae05aabc87b576d26831797ca555b332396def52cf0033685809d93026822d6c9eb75a8725a0201a4e"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the library, plugins and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kauth",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Abstraction to system policy and authentication features",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kauth",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6AuthCore.so",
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
			libs = { "libKF6AuthCore.so.6" },
			hints = { dnf = "kf6-kauth", pacman = "kauth" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "polkit", "authentication" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kauth-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/polkit-qt6:dev",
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
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/polkit-qt6",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/polkit-qt6:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kauth-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/lib/kf6/kauth",
	"usr/share/kf6/kauth",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them: KAuthHelperTest
			# hangs, KAuthFdTest is broken.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(KAuthHelper|KAuthFd)Test'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6AuthCore.so.6"
			readelf -d "$ROOT/usr/lib/libKF6AuthCore.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kauth/backend/kauth_backend_plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kauth/helper/kauth_helper_plugin.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KAuthCore/kauth/action.h"
			test -f "$ROOT/usr/lib/cmake/KF6Auth/KF6AuthConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6AuthCore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
