local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"6ee1b6f3bab684d70eb6df92f42c0b18e5741201761c9a846a0756f26b6fecf73fc4cf1c5f13608288c9bb86de203a0a5e36e22998334ee1c135b730f4b70c5a"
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
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
	"Qt-LGPL-exception-1.1",
}

-- The Akonadi PIM storage service (akonadiserver, akonadictl, the agent
-- framework) and its client libraries, as Arch Linux builds it. Since KDE Gear
-- 26.04 upstream's (and Arch Linux's) default database backend is SQLite, built
-- in; the MariaDB and PostgreSQL backends are found at run time (mariadbd and
-- mariadb-install-db, or pg_ctl), so @main/mariadb and @core/postgresql are
-- build dependencies (for their paths) and optional at run time, with Qt's SQL
-- drivers for them. The AppArmor profiles for the server and its database
-- processes are installed, as upstream does. The Python bindings (PySide6)
-- are built, as Arch Linux builds them. Upstream's tests run in test() (Arch
-- Linux does not run them).
--   main: the libraries, programs, plugins, QML modules, data and the Python
--         module
--   dev:  headers, .so links, the CMake package, and the bindings' header
--         and typesystem (for bindings that build on them)

metadata({
	name = "akonadi",
	repo = "main/kde",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "PIM layer, which provides an asynchronous API to access all kind of PIM data",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/akonadi",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
		main = { "akonadi-db-migrator", "akonadi2xml", "akonadi_agent_launcher", "akonadi_agent_server", "akonadi_control", "akonadi_knut_resource", "akonadi_rds", "akonadiagentconfigdialog", "akonadictl", "akonadiselftest", "akonadiserver", "akonaditest", "asapcat" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKPim6AkonadiAgentBase.so",
			"libKPim6AkonadiAgentWidgetBase.so",
			"libKPim6AkonadiCore.so",
			"libKPim6AkonadiPrivate.so",
			"libKPim6AkonadiWidgets.so",
			"libKPim6AkonadiXml.so",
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
			libs = { "libKPim6AkonadiCore.so.6.9" },
			hints = { dnf = "akonadi-server", pacman = "akonadi" },
		},
	},
	tags = { "kde", "qt6", "pim", "akonadi", "database", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akonadi-"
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
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql",
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@core/xz",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/pyside6:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/mariadb",
					"zoi:@main/shared-mime-info",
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
					"zoi:@core/libxml2",
					"zoi:@core/xz",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@core/postgresql: the PostgreSQL database backend",
					"zoi:@main/kde/kirigami-addons: QML bindings",
					"zoi:@main/kde/pyside6: Python bindings",
					"zoi:@main/kde/qt6-base:mysql: the MariaDB database backend (Qt's SQL driver)",
					"zoi:@main/kde/qt6-base:psql: the PostgreSQL database backend (Qt's SQL driver)",
					"zoi:@main/mariadb: the MariaDB database backend",
				},
			},
			dev = {
				required = {
					-- xsltproc, which the Akonadi CMake macros run
					"zoi:@core/libxslt",
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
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

local src = "akonadi-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6AkonadiAgentBase.so",
	"usr/lib/libKPim6AkonadiAgentWidgetBase.so",
	"usr/lib/libKPim6AkonadiCore.so",
	"usr/lib/libKPim6AkonadiPrivate.so",
	"usr/lib/libKPim6AkonadiWidgets.so",
	"usr/lib/libKPim6AkonadiXml.so",
	"usr/share/PySide6",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them (one at a time, on a
			# private session bus, without mimetypechecker and
			# dbinitializertest), on Qt's offscreen platform with a private
			# home and runtime directory.
			# The server's socket is below the runtime directory, and the path
			# of a socket has at most 107 characters: keep it short. Without a
			# terminal Qt logs to the journal.
			export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 HOME="$PWD/test-home"
			export XDG_RUNTIME_DIR="$(mktemp -d /tmp/ak.XXXXXX)"
			trap 'rm -rf "$XDG_RUNTIME_DIR"' EXIT
			rm -rf "$HOME" && mkdir -p "$HOME"
			# akonaditest starts a test only once Akonadi knows a resource, and
			# waits forever without one: the only one here, knut, is staged.
			export XDG_DATA_DIRS="$ROOT/usr/share:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			# tageditwidgettest and tagwidgettest press a button in a dialog 100 ms
			# after it opens and hang when they miss it, as they did here; KDE's
			# own CI runs none of the akonadi-sqlite tests.
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j1 -E 'mimetypechecker|AkonadiServer-dbinitializertest|akonadi-sqlite-(tageditwidget|tagwidget)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6AkonadiAgentBase.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiAgentWidgetBase.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiPrivate.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiWidgets.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6AkonadiXml.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6AkonadiCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadi-db-migrator"
			test -x "$ROOT/usr/bin/akonadi2xml"
			test -x "$ROOT/usr/bin/akonadi_agent_launcher"
			test -x "$ROOT/usr/bin/akonadi_agent_server"
			test -x "$ROOT/usr/bin/akonadi_control"
			test -x "$ROOT/usr/bin/akonadi_knut_resource"
			test -x "$ROOT/usr/bin/akonadi_rds"
			test -x "$ROOT/usr/bin/akonadiagentconfigdialog"
			test -x "$ROOT/usr/bin/akonadictl"
			test -x "$ROOT/usr/bin/akonadiselftest"
			test -x "$ROOT/usr/bin/akonadiserver"
			test -x "$ROOT/usr/bin/akonaditest"
			test -x "$ROOT/usr/bin/asapcat"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/akonadi/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/akonadi6widgets.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/akonadi_test_searchplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/config/knutconfig.so"
			test -f "$ROOT/usr/share/applications/org.kde.akonadi.configdialog.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.akonadi.desktop"
			test -f "$ROOT/usr/share/dbus-1/services/org.freedesktop.Akonadi.Control.service"
			test -f "$ROOT/usr/lib/systemd/user/akonadi_control.service"
			test -f "$ROOT/etc/apparmor.d/usr.bin.akonadiserver"
			test -f "$ROOT/etc/apparmor.d/mariadbd_akonadi"
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/AkonadiCore.*.so)"
			readelf -d "$py" | grep -q 'libKPim6AkonadiCore\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6AkonadiAgentBase.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/AkonadiAgentBase/akonadi/accountbase.h"
			test -f "$ROOT/usr/lib/cmake/KPim6Akonadi/KPim6AkonadiConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6AkonadiAgentBase.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiAgentWidgetBase.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiCore.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiPrivate.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiWidgets.so"
			test -L "$ROOT/usr/lib/libKPim6AkonadiXml.so"
			test -f "$ROOT/usr/include/PySide6/AkonadiCore/akonadicore_python.h"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_akonadi.xml"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
