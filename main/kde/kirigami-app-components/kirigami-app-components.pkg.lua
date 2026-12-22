local version = ZOI.VERSION or "1.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux also checks its signature, by Marco Martin
-- (1FA881591C26B276D7A5518EEAAF29B42A678C20), whose key is DSA-1024, which
-- Zoi rejects: the hash is pinned without the signature check.
local sha512 =
	"0b788043c9234c94ce5c0c2eefd07693f9eaa3d53f81404155affbc2aa4742a1835a253fb839834286ba699a37aad10efd7c9247e98c5f090d5ea6e06b8b956f"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/FSFAP.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.1-or-later.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
}

-- Kirigami App Components, the Kirigami add-ons for full KDE applications
-- (action collections, the about and settings pages, shortcut editing), as Arch
-- Linux builds it. NeoChat needs it. Upstream's tests run in test() (Arch Linux
-- does not run them).
--   main: the library, QML modules and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kirigami-app-components",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Kirigami addons and modules necessary to do a full featured KDE application",
	website = "https://invent.kde.org/libraries/kirigami-app-components",
	git = "https://invent.kde.org/libraries/kirigami-app-components",
	license = "BSD-3-Clause AND CC0-1.0 AND FSFAP AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LicenseRef-KDE-Accepted-LGPL",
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
			"libKirigamiActionCollection.so",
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
			libs = { "libKirigamiActionCollection.so.6" },
			hints = { dnf = "kf6-kirigami-app-components", pacman = "kirigami-app-components" },
		},
	},
	tags = { "kde", "qt6", "kirigami", "qml", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/kirigami-app-components/kirigami-app-components-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami-app-components",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kirigami-app-components-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKirigamiActionCollection.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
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
			# Upstream's tests, on Qt's offscreen platform, on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libKirigamiActionCollection.so.6"
			readelf -d "$ROOT/usr/lib/libKirigamiActionCollection.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigami/actioncollection/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKirigamiActionCollection.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/Kirigami/ActionCollection/actioncollection.h"
			test -f "$ROOT/usr/lib/cmake/KF6KirigamiAppComponents/KF6KirigamiAppComponentsConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6KirigamiAppComponents/KF6KirigamiAppComponentsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKirigamiActionCollection.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
