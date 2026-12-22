local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d4215cbf04604bcb38c3f39aad7a212b759e61eb666ccae422e05834e56f20a2b8b98229e015815bc6cfafff19f99b0e69b6dbea055e3f39ff38942fda26bf97"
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
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
}

-- Importers of other mail clients' folders, as Arch Linux builds it. Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the libraries and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "mailimporter",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Mail importer library",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/mailimporter",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
			"libKPim6MailImporter.so",
			"libKPim6MailImporterAkonadi.so",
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
			libs = { "libKPim6MailImporter.so.6.9" },
			hints = { dnf = "mailimporter", pacman = "mailimporter" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "import", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/mailimporter-"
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
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/pimcommon:dev",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/akonadi-mime",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/mailimporter",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "mailimporter-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6MailImporter.so",
	"usr/lib/libKPim6MailImporterAkonadi.so",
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
			test -e "$ROOT/usr/lib/libKPim6MailImporter.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MailImporterAkonadi.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6MailImporter.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6MailImporter.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/MailImporter/mailimporter/filterbalsa.h"
			test -f "$ROOT/usr/lib/cmake/KPim6MailImporter/KPim6MailImporterConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6MailImporterAkonadi/KPim6MailImporterAkonadiConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6MailImporter.so"
			test -L "$ROOT/usr/lib/libKPim6MailImporterAkonadi.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
