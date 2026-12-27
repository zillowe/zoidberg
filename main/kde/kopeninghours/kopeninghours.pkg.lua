local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"9bdce36c146eeadaba6a2016a94a19c435a8cacf954f9e2fe4df8fe9eb7941a88d6e155bba8b84e1075ecd693f4976ff7a203c4d1a0707fa4d0b2bd63b55b3fa"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kitinerary uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"LGPL-2.0-or-later",
}

-- Parsing, validating and evaluating OpenStreetMap opening hours
-- expressions (the library, its QML module and the PyKOpeningHours Python
-- bindings on Boost.Python), as Arch Linux builds it; used by
-- @main/kde/kosmindoormap. Upstream's tests run in test() (Arch Linux does
-- not run them). Unlike Arch Linux, the Python bindings are a sub-package,
-- so the library does not pull in Boost and Python.
--   main:   the library, the QML module and translations
--   python: the PyKOpeningHours module (Arch's optional boost-libs, python)
--   dev:    headers, the .so link and the CMake package

metadata({
	name = "kopeninghours",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for parsing and evaluating OSM opening hours expressions",
	website = "https://invent.kde.org/libraries/kopeninghours",
	git = "https://invent.kde.org/libraries/kopeninghours",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "python", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		python = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libKOpeningHours.so",
		},
		python = {},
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
			libs = { "libKOpeningHours.so.1" },
			hints = { dnf = "kopeninghours", pacman = "kopeninghours" },
		},
	},
	tags = { "kde", "qt6", "osm", "opening-hours", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kopeninghours-"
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
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
					"zoi:@main/kde/kholidays",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
					"zoi:@main/kde/kopeninghours:python: Python bindings",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/boost",
					"zoi:@main/kde/kopeninghours",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kopeninghours",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "kopeninghours-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKOpeningHours.so",
}
local python_files = {
	"usr/lib/python3.*/site-packages/PyKOpeningHours",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DQT_MAJOR_VERSION=6",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		-- with the directories above the module
		files.remove({ "usr/lib/python3.*" })
	elseif sub == "python" then
		files.keep(python_files)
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
			# Upstream's tests, on Qt's offscreen platform with a private home
			# and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libKOpeningHours.so.1"
			readelf -d "$ROOT/usr/lib/libKOpeningHours.so.1" | grep -q 'libKF6Holidays\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kopeninghours/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKOpeningHours.so"
			! ls -d "$ROOT"/usr/lib/python3.* 2>/dev/null
		]],
		-- The module validates an expression (the bindings are built
		-- validator-only), against the build tree's library.
		python = [[
			site="$(ls -d "$ROOT"/usr/lib/python3.*/site-packages)"
			test -f "$site/PyKOpeningHours/PyKOpeningHours.so"
			LD_LIBRARY_PATH="$PWD/build/bin:$PWD/build/lib" PYTHONPATH="$site" python3 -c '
from PyKOpeningHours import PyKOpeningHours
oh = PyKOpeningHours.OpeningHours()
oh.setExpression("Mo-Fr 08:00-18:00")
assert oh.error() == PyKOpeningHours.Error.NoError, oh.error()
oh.setExpression("Mo-Fr 8 o clock")
assert oh.error() == PyKOpeningHours.Error.SyntaxError, oh.error()
'
		]],
		dev = [[
			test -f "$ROOT/usr/include/KOpeningHours/OpeningHours"
			test -f "$ROOT/usr/include/kopeninghours_version.h"
			test -f "$ROOT/usr/lib/cmake/KOpeningHours/KOpeningHoursConfig.cmake"
			test -L "$ROOT/usr/lib/libKOpeningHours.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
