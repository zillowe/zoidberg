local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f4ff723144880acb05b7e4250ce25e1735a6dfc8f3ce80da3d6eb2e954413acd15ded03782e5bbacd261f435c410653290a18d62e1e46c20f3b4e7ac01b1125b"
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

-- Akonadi's contacts support: the contact libraries, widgets and editor, as
-- Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not run
-- them).
--   main: the libraries, plugins and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "contacts",
	repo = "main/kde/akonadi",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Libraries and daemons to implement Contact Management in Akonadi",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi-contacts",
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
			"libKPim6AkonadiContactCore.so",
			"libKPim6AkonadiContactWidgets.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/akonadi-contacts<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKPim6AkonadiContactCore.so.6.9" },
			hints = { dnf = "akonadi-contacts", pacman = "akonadi-contacts" },
		},
	},
	tags = { "kde", "qt6", "pim", "akonadi", "contacts", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-contacts-"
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
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/qt6/base:dev",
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
					"zoi:@main/kde/grantleetheme",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/ktexttemplate",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/prison",
					"zoi:@main/kde/qt6/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi/contacts",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "akonadi-contacts-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AkonadiContactCore.so",
	"usr/lib/libKPim6AkonadiContactWidgets.so",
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
			test -e "$ROOT/usr/lib/libKPim6AkonadiContactCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiContactWidgets.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6AkonadiContactCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/akonadi_serializer_addressee.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AkonadiContactCore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/AkonadiContactCore/akonadi/abstractcontactformatter.h"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiContactCore/KPim6AkonadiContactCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6AkonadiContactWidgets/KPim6AkonadiContactWidgetsConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AkonadiContactCore.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiContactWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
