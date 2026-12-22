local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f0d249638eb604e1fa13b6f966be3a79fadeabea56116c3dc1ea18ddc0ee7315259c1e79a8c4b45c9293fdca5d4246aa6cb43b1c4ad4045d1ced28bdf7f5fecf"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- Sieve (server-side mail filter) scripts for KDE PIM: the ManageSieve client,
-- the script parser and the editors, as Arch Linux builds it. Upstream's tests
-- run in test() (Arch Linux does not run them).
--   main: the libraries and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "libksieve",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE PIM library for managing sieves",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/libksieve",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
			"libKPim6KManageSieve.so",
			"libKPim6KSieve.so",
			"libKPim6KSieveCore.so",
			"libKPim6KSieveUi.so",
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
			libs = { "libKPim6KSieveCore.so.6.9" },
			hints = { dnf = "libksieve", pacman = "libksieve" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "sieve", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libksieve-"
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
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-webengine",
					"zoi:@main/kde/sonnet",
					"zoi:@main/kde/syntax-highlighting",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libksieve",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
})

local src = "libksieve-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6KManageSieve.so",
	"usr/lib/libKPim6KSieve.so",
	"usr/lib/libKPim6KSieveCore.so",
	"usr/lib/libKPim6KSieveUi.so",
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
			# Upstream's tests, as Alpine Linux runs them, without the ones
			# that need OpenGL, on Qt's offscreen platform with a private home
			# and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(libksieveui-findbar-findbarbase|sieveeditorhelphtmlwidget|sieveeditor-autocreatescripts-sieveeditorgraphicalmodewidget)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6KManageSieve.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6KSieve.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6KSieveCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6KSieveUi.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6KSieveCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6KManageSieve.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/KManageSieve/kmanagesieve/sievejob.h"
			test -f "$ROOT/usr/lib/cmake/KPim6KManageSieve/KPim6KManageSieveConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6KSieve/KPim6KSieveConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6KSieveCore/KPim6KSieveCoreConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6KManageSieve.so"
			test -L "$ROOT/usr/lib/libKPim6KSieve.so"
			test -L "$ROOT/usr/lib/libKPim6KSieveCore.so"
			test -L "$ROOT/usr/lib/libKPim6KSieveUi.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
