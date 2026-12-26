local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"bd6b0985a82b4295d0cda96b34ea81961503eb655d93d3f6d7e5e851e7c7a059b99cc8878dcf4d542ad54258ca6afcfd3cc83f2b44086b2b98a0bd89d8a79ab0"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
}

-- Purpose: sharing actions (the share menu) and their plugins, as Arch
-- Linux builds it: with KAccounts (the Nextcloud and YouTube plugins,
-- through @main/kde/kaccounts-integration and the accounts-sso stack) and
-- the barcode plugin (Prison's QML module, checked at configure time).
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the tests
-- matching menutest are left out, as Alpine Linux leaves them out.
--   main: the libraries, programs, plugins, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "purpose",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Framework for providing abstractions to get the developers purposes fulfilled",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/purpose",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later",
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
			"libKF6Purpose.so",
			"libKF6PurposeWidgets.so",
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
			libs = { "libKF6Purpose.so.6" },
			hints = { dnf = "kf6-purpose", pacman = "purpose" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "sharing", "plugins" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/purpose-"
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
					"zoi:@core/intltool",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kaccounts-integration:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/prison:dev",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/kde/kaccounts-integration",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/libaccounts-qt",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
				optional = {
					"zoi:@main/kde/kdeclarative: the Nextcloud and YouTube plugins",
					"zoi:@main/kde/prison: the QR code plugin",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/purpose",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "purpose-" .. version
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
		local skip = "menutest"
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
			test -e "$ROOT/usr/lib/libKF6Purpose.so.6"
			test -e "$ROOT/usr/lib/libKF6PurposeWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6Purpose.so.6" | grep -q 'libKF6CoreAddons\.so\.6'
			readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/sharefileitemaction.so" | grep -q 'libKF6KIOWidgets\.so\.6'
			test -x "$ROOT/usr/lib/kf6/purposeprocess"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/sharefileitemaction.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/purpose/barcodeplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/purpose/bluetoothplugin.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/purpose/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6Purpose.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/Purpose"
			test -d "$ROOT/usr/include/KF6/PurposeWidgets"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6Purpose/KF6PurposeConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6Purpose.so"
			test -L "$ROOT/usr/lib/libKF6PurposeWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
