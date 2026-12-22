local version = ZOI.VERSION or "3.0.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"767c5ba0a4dfcc8b5a5bbf1c65b30bb391537024618b29ea5d5d09da04f85e2665cad60a7477e1cebeed0606e17c992cba0af7a89c76699063bb47e741ea8e20"
-- The keys Arch Linux lists. 3.0.1 is signed by Jonathan Esk-Riddell (the
-- copy @main/kde/bluedevil uses); Dag Andersen's is keyserver.ubuntu.com's.
local signing_keys = {
	"42A60D06F449E895F40F09C01638B8A616108B8A", -- Dag Andersen
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
}

-- KChart and KGantt, KDAB's chart and Gantt diagram libraries for Qt 6
-- (KOrganizer's timeline uses KGantt), with their Qt Designer plugins, as Arch
-- Linux builds it. Upstream's tests run in test() (Arch Linux does not run
-- them).
--   main: the libraries and data
--   dev:  headers, .so links, CMake packages and qmake modules

metadata({
	name = "kdiagram",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Powerful libraries for creating business diagrams",
	website = "https://invent.kde.org/graphics/kdiagram",
	git = "https://invent.kde.org/graphics/kdiagram",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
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
			"libKChart6.so",
			"libKGantt6.so",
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
			libs = { "libKChart6.so.3" },
			hints = { dnf = "kdiagram", pacman = "kdiagram" },
		},
	},
	tags = { "kde", "qt6", "charts", "gantt", "diagrams", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/kdiagram/"
				.. version
				.. "/kdiagram-"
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
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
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
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-svg",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kdiagram",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
				},
			},
		},
	},
})

local src = "kdiagram-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/qt6/mkspecs",
	"usr/lib/libKChart6.so",
	"usr/lib/libKGantt6.so",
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
			# TestDrawIntoPainter (it times out), on Qt's offscreen platform
			# with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'TestDrawIntoPainter|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKChart6.so.3"
			test -e "$ROOT/usr/lib/libKGantt6.so.3"
			readelf -d "$ROOT/usr/lib/libKChart6.so.3" | grep -q 'libQt6Core\.so\.6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKChart6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KChart6/KChartAbstractArea.h"
			test -f "$ROOT/usr/lib/cmake/KChart6/KChart6Config.cmake"
			test -f "$ROOT/usr/lib/cmake/KGantt6/KGantt6Config.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KChart6/KChart6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKChart6.so"
			test -L "$ROOT/usr/lib/libKGantt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
