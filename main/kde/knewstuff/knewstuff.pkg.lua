local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"95b7ce1ec201076cb387967dc56be9f8cc05e1d9d19b056f7929361b1c68e964ac0b6e6d1366a05d1e47a7eb981c393e2272be8765d07f1bb704bf76ba2701de"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KNewStuff: browsing and installing add-ons from the store (Attica
-- providers and syndication feeds), with the widgets and QML modules and
-- knewstuff-dialog6.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the Attica
-- provider test, which needs the network, is left out (as Alpine Linux).
--   main: the libraries, programs, plugins, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "knewstuff",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Support for downloading application assets from the network",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/knewstuff",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "knewstuff-dialog6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6NewStuffCore.so",
			"libKF6NewStuffWidgets.so",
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
			libs = { "libKF6NewStuffCore.so.6" },
			hints = { dnf = "kf6-knewstuff", pacman = "knewstuff" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "store", "add-ons", "network" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/knewstuff-"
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
					"zoi:@core/python",
					"zoi:@main/kde/attica:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/syndication:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/attica",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/syndication",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/attica:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/syndication:dev",
				},
			},
		},
	},
})

local src = "knewstuff-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		local skip = "knewstuff-atticaprovidertest"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6NewStuffCore.so.6"
			test -e "$ROOT/usr/lib/libKF6NewStuffWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6NewStuffCore.so.6" | grep -q 'libKF6Attica'
			test -x "$ROOT/usr/bin/knewstuff-dialog6"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/knewstuff6widgets.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/newstuff/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6NewStuffCore.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KNewStuff"
			test -d "$ROOT/usr/include/KF6/KNewStuffCore"
			test -d "$ROOT/usr/include/KF6/KNewStuffWidgets"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6NewStuff/KF6NewStuffConfigVersion.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6NewStuffCore/KF6NewStuffCoreConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6NewStuffCore.so"
			test -L "$ROOT/usr/lib/libKF6NewStuffWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
