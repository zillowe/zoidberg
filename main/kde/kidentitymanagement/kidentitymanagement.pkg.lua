local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b0c800f0a5fd4f67776f9dbe4206a56039498278ca10a77e7731c68cabf66a673333b653607b34b07ccb0c75b788d96ad7b57027c464d9c2537a276becddb0e7"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- User identities (name, addresses, signatures) for KDE PIM: the core, widgets
-- and Qt Quick libraries, as Arch Linux builds it. Upstream's tests run in
-- test() (Arch Linux does not run them).
--   main: the libraries, QML modules and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "kidentitymanagement",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to assist in handling user identities",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/kidentitymanagement",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
			"libKPim6IdentityManagementCore.so",
			"libKPim6IdentityManagementQuick.so",
			"libKPim6IdentityManagementWidgets.so",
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
			libs = { "libKPim6IdentityManagementCore.so.6.9" },
			hints = { dnf = "kidentitymanagement", pacman = "kidentitymanagement" },
		},
	},
	tags = { "kde", "qt6", "pim", "identity", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kidentitymanagement-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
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
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kpimtextedit",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/kirigami-addons: QML bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kidentitymanagement-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6IdentityManagementCore.so",
	"usr/lib/libKPim6IdentityManagementQuick.so",
	"usr/lib/libKPim6IdentityManagementWidgets.so",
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
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without the
			# signature and identity model tests, on Qt's offscreen platform
			# with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'kpimidentity(-signature|core-identitymodel)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6IdentityManagementCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6IdentityManagementQuick.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6IdentityManagementWidgets.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6IdentityManagementCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kidentitymanagement/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6IdentityManagementCore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/KIdentityManagementCore/kidentitymanagementcore/identity.h"
			test -f "$ROOT/usr/lib/cmake/KPim6IdentityManagementCore/KPim6IdentityManagementCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6IdentityManagementQuick/KPim6IdentityManagementQuickConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6IdentityManagementWidgets/KPim6IdentityManagementWidgetsConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6IdentityManagementCore.so"
			test -L "$ROOT/usr/lib/libKPim6IdentityManagementQuick.so"
			test -L "$ROOT/usr/lib/libKPim6IdentityManagementWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
