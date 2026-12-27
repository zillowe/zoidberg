local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"04fae427485e81b012e526f8fcc85860c1e7641ca639b2f452192e88e8f377764a77342fde4d8469b2bb738dd6bb911406e48326a831685bea64c75fbbdf236c"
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
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- The mail folder, filter and archive support KMail is built on, as Arch Linux
-- builds it. Upstream's tests run in test() (Arch Linux does not run them).
--   main: the library, plugins, QML modules and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "mailcommon",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE PIM library providing support for mail applications",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/mailcommon",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
			"libKPim6MailCommon.so",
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
			libs = { "libKPim6MailCommon.so.6.9" },
			hints = { dnf = "mailcommon", pacman = "mailcommon" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/mailcommon-"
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
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/mailimporter:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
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
					"zoi:@main/gpgmepp",
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/akonadi-contacts",
					"zoi:@main/kde/akonadi-mime",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kmailtransport",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/libkleo",
					"zoi:@main/kde/mailimporter",
					"zoi:@main/kde/messagelib",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qgpgme",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-multimedia",
					"zoi:@main/kde/syntax-highlighting",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/mailcommon",
					"zoi:@main/kde/mailimporter:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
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

local src = "mailcommon-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6MailCommon.so",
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
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E '(akonadi-mysql-filterimportthunderbird|akonadi-sqlite-filterimportthunderbird|akonadi-sqlite-filterimportbalsa|akonadi-mysql-filterimportsylpheed|mailcommon-filter-filteractionencrypt|akonadi-mysql-foldertreewidget|akonadi-sqlite-foldertreewidget|akonadi-mysql-favorites|akonadi-sqlite-favorites)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6MailCommon.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6MailCommon.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/mailcommon/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/mailcommon6widgets.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6MailCommon.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/MailCommon/mailcommon/accountconfigorderdialog.h"
			test -f "$ROOT/usr/lib/cmake/KPim6MailCommon/KPim6MailCommonConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6MailCommon.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
