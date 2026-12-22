local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"e3fa9468e2c8addbde79fa10cae669ad8c8ba3634d9b26b7d89c4627ea5374866e5dfdd8da555e9ba4d3afd14de579627779cdc2bd7fc754176413fdfdef45a1"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"LGPL-2.0-or-later",
	"LGPL-3.0-or-later",
}

-- The KDE Frameworks calendar library (iCalendar, RFC 5545, through
-- @core/libical), with its QML and Python (PySide6) bindings, as Arch Linux
-- builds it. Upstream's tests run in test() (Arch Linux does not run them).
--   main: the library, QML modules, data and the Python module
--   dev:  headers, .so links, the CMake package, pkg-config file, and the
--         bindings' header and typesystem (for bindings that build on them)

metadata({
	name = "kcalendarcore",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The KDE calendar access library",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kcalendarcore",
	license = "BSD-3-Clause AND LGPL-2.0-or-later AND LGPL-3.0-or-later",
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
			"libKF6CalendarCore.so",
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
			libs = { "libKF6CalendarCore.so.6" },
			hints = { dnf = "kf6-kcalendarcore", pacman = "kcalendarcore" },
		},
	},
	tags = { "kde", "qt6", "frameworks", "calendar", "icalendar", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kcalendarcore-"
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
					"zoi:@core/libical:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/pyside6:dev",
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
					"zoi:@core/libical",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@core/libical:dev",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kcalendarcore-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/libKF6CalendarCore.so",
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
			# Upstream's tests, as Alpine Linux runs them, without
			# testtimesininterval and the MS Exchange compatibility test, on
			# Qt's offscreen platform with a private home and runtime
			# directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'testtimesininterval|Compat-MSExchange.ics|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6CalendarCore.so.6"
			readelf -d "$ROOT/usr/lib/libKF6CalendarCore.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/calendarcore/qmldir"
			# The Python module.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KCalendarCore.*.so)"
			readelf -d "$py" | grep -q 'libKF6CalendarCore\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKF6CalendarCore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KCalendarCore/kcalendarcore/alarm.h"
			test -f "$ROOT/usr/lib/cmake/KF6CalendarCore/KF6CalendarCoreConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6CalendarCore/KF6CalendarCoreConfigVersion.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6CalendarCore)" = "$VER"
			test -L "$ROOT/usr/lib/libKF6CalendarCore.so"
			test -f "$ROOT/usr/include/PySide6/KCalendarCore/kcalendarcore_python.h"
			test -f "$ROOT/usr/share/PySide6/typesystems/typesystem_kcalendarcore.xml"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
