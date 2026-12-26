local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0e4450d9e0ec2f0518a6c5fe1598bae95bfd480470ede5f0cc171a4740a8f5769d72b2000a645306c1bfe31904c972137f24132974f369ca350e7b34c217e404"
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
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Akonadi's full-text search: the Xapian-backed indexing agent, search
-- libraries and the KRunner and Akonadi search plugins, as Arch Linux builds
-- it, with the Rust HTML parser of the HTML-to-text helper (through Corrosion;
-- its crates are fetched with Cargo before the build). Upstream's tests run in
-- test() (Arch Linux does not run them).
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "search",
	repo = "main/kde/akonadi",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Libraries and daemons to implement searching in Akonadi",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi-search",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "akonadi_html_to_text", "akonadi_indexing_agent" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPim6AkonadiSearchCore.so",
			"libKPim6AkonadiSearchDebug.so",
			"libKPim6AkonadiSearchPIM.so",
			"libKPim6AkonadiSearchXapian.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/akonadi-search<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKPim6AkonadiSearchCore.so.6.9" },
			hints = { dnf = "akonadi-search", pacman = "akonadi-search" },
		},
	},
	tags = { "kde", "qt6", "pim", "akonadi", "search", "xapian", "library" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-search-"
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
					"zoi:@core/rust",
					"zoi:@main/corrosion",
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/xapian-core:dev",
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
					"zoi:@main/kde/akonadi/mime",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/krunner",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/xapian-core",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi/search",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/xapian-core:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "akonadi-search-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AkonadiSearchCore.so",
	"usr/lib/libKPim6AkonadiSearchDebug.so",
	"usr/lib/libKPim6AkonadiSearchPIM.so",
	"usr/lib/libKPim6AkonadiSearchXapian.so",
}

function build()
	once.run("built", function()
		-- The Rust crates, fetched into the build directory (Cargo.lock pins
		-- them); Corrosion's cargo runs find them in the same CARGO_HOME.
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/agent/rs/htmlparser/Cargo.toml"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DBUILD_TESTING=ON
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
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
			# Upstream's tests, as Alpine Linux runs them, on a private session
			# bus, on Qt's offscreen platform with a private home and runtime
			# directory.
			# The server's socket is below the runtime directory, and the path
			# of a socket has at most 107 characters: keep it short. Without a
			# terminal Qt logs to the journal.
			export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 HOME="$PWD/test-home"
			export XDG_RUNTIME_DIR="$(mktemp -d /tmp/ak.XXXXXX)"
			trap 'rm -rf "$XDG_RUNTIME_DIR"' EXIT
			rm -rf "$HOME" && mkdir -p "$HOME"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E '(queryparser|searchplugin|akonadi-mysql-(scheduler|collectionindexingjob))test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6AkonadiSearchCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiSearchDebug.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiSearchPIM.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiSearchXapian.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6AkonadiSearchCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadi_html_to_text"
			test -x "$ROOT/usr/bin/akonadi_indexing_agent"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/kcms/kcm_krunner_pimcontacts.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/krunner_pimcontacts.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/akonadi_search_plugin.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AkonadiSearchCore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/AkonadiSearch/Debug/akonadisearchdebugdialog.h"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiSearch/KPim6AkonadiSearchConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AkonadiSearchCore.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiSearchDebug.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiSearchPIM.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiSearchXapian.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
