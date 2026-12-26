local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"7a991ecb687f74c10a659bfabc1dbbe0b122687e40daad1df31ca7f0221e3eb9630463f90ea85e5542df884999eab7293de672892ca11c93632d3b04b67055c3"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Akonadi's e-mail support: the MIME libraries, serializer plugin and the mail
-- QML bindings, as Arch Linux builds it. Upstream's tests run in test() (Arch
-- Linux does not run them).
--   main: the library, plugins, QML modules and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "mime",
	repo = "main/kde/akonadi",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Libraries and daemons to implement basic email handling",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi-mime",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
			"libKPim6AkonadiMime.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/akonadi-mime<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKPim6AkonadiMime.so.6.9" },
			hints = { dnf = "akonadi-mime", pacman = "akonadi-mime" },
		},
	},
	tags = { "kde", "qt6", "pim", "akonadi", "email", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-mime-"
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
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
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
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi/mime",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "akonadi-mime-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AkonadiMime.so",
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
			# Upstream's tests, as Alpine Linux runs them, without
			# mailserializerplugintest, on Qt's offscreen platform with a
			# private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E 'mailserializerplugintest|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6AkonadiMime.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6AkonadiMime.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/akonadi/mime/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/akonadi_serializer_mail.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AkonadiMime.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/AkonadiMime/akonadi/addressattribute.h"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiMime/KPim6AkonadiMimeConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AkonadiMime.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
