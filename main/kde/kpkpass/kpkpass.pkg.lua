local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"254aaa3072acd0eba5a303558e4f1c8a4b15248455c7e3b5d63c1f9fdfea03fc2db66b6cf8b10cdfc1696f2e0a6883bc5782822870d8f8eef569f798fe2544e3"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- A reader for Apple Wallet passes (.pkpass), as Arch Linux builds it.
-- Upstream's tests run in test() (Arch Linux does not run them).
--   main: the library, QML modules and data
--   dev:  headers, .so links, the CMake package and Qt metatypes

metadata({
	name = "kpkpass",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Apple Wallet Pass reader",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/kpkpass",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
			"libKPim6PkPass.so",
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
			libs = { "libKPim6PkPass.so.6.9" },
			hints = { dnf = "kpkpass", pacman = "kpkpass" },
		},
	},
	tags = { "kde", "qt6", "pim", "pkpass", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kpkpass-"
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
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/shared-mime-info",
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
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/shared-mime-info",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kpkpass",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kpkpass-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/qt6/metatypes",
	"usr/lib/libKPim6PkPass.so",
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
			# Upstream's tests, as Alpine Linux runs them, on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6PkPass.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6PkPass.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/pkpass/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6PkPass.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/KPkPass/barcode.h"
			test -f "$ROOT/usr/lib/cmake/KPim6PkPass/KPim6PkPassConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6PkPass.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
