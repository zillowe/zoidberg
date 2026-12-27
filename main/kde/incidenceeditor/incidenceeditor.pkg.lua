local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"248beccb5b30fa9f6afc74a3d89a81a3b7b93112af703667fd577105ecc9ffd223ea2adbb7b97cfb63a80cd53de4cba026d0b3474666342eaaa407decf3e3b36"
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
	"LicenseRef-Qt-Commercial-exception-1.0",
	"MIT",
}

-- KOrganizer's event and to-do editor, as Arch Linux builds it. Upstream's
-- tests run in test() (Arch Linux does not run them).
--   main: the library and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "incidenceeditor",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE PIM incidence editor",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/incidenceeditor",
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
			"libKPim6IncidenceEditor.so",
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
			libs = { "libKPim6IncidenceEditor.so.6.9" },
			hints = { dnf = "incidenceeditor", pacman = "incidenceeditor" },
		},
	},
	tags = { "kde", "qt6", "pim", "calendar", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/incidenceeditor-"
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
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/calendarsupport:dev",
					"zoi:@main/kde/eventviews:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdiagram:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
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
					"zoi:@main/kde/akonadi-calendar",
					"zoi:@main/kde/akonadi-contacts",
					"zoi:@main/kde/akonadi-mime",
					"zoi:@main/kde/calendarsupport",
					"zoi:@main/kde/eventviews",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdiagram",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kldap",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/kpimtextedit",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/calendarsupport:dev",
					"zoi:@main/kde/eventviews:dev",
					"zoi:@main/kde/incidenceeditor",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdiagram:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "incidenceeditor-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6IncidenceEditor.so",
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
			# date-time and time zone combo box tests, on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E '(akonadi-(sqlite|mysql)-incidencedatetime|ktimezonecombobox)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6IncidenceEditor.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6IncidenceEditor.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6IncidenceEditor.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/IncidenceEditor/incidenceeditor/editoritemmanager.h"
			test -f "$ROOT/usr/lib/cmake/KPim6IncidenceEditor/KPim6IncidenceEditorConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6IncidenceEditor.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
