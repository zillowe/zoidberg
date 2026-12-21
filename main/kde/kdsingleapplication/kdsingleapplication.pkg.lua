local version = ZOI.VERSION or "1.2.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.2.1 tag, as Fedora downloads it (its forge
-- macros); the hash matches Fedora's sources file (SHA512). Arch Linux
-- builds the same tag from git. Upstream signs nothing.
local sha512 =
	"7c8aa168a3183805f6fc5a4e5675527f9c14de0b7c0924333c8cc29b092000d35ed46044c4b8f4b2e68ee59e64fcb4ae04df83f4899ffa5128f8871eb3929a25"

-- KDSingleApplication, KDAB's helper for applications that run as a single
-- instance (a second start hands its arguments to the first, over a local
-- socket), as Arch Linux builds it: Qt 6, shared. Kleopatra uses it.
-- Upstream's tests are built and run in test(), as Fedora runs them.
--   main: libkdsingleapplication-qt6
--   dev:  the headers, .so link, CMake package and qmake module

metadata({
	name = "kdsingleapplication",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDAB's helper class for single-instance policy applications",
	website = "https://github.com/KDAB/KDSingleApplication",
	git = "https://github.com/KDAB/KDSingleApplication",
	license = "MIT AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Klarälvdalens Datakonsult AB (KDAB)",
		website = "https://www.kdab.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libkdsingleapplication-qt6.so" },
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
			libs = { "libkdsingleapplication-qt6.so.1.2" },
			hints = { dnf = "kdsingleapplication-qt6", pacman = "kdsingleapplication" },
		},
	},
	tags = { "qt", "qt6", "kde", "library" },
	sources = {
		{
			url = "https://github.com/KDAB/KDSingleApplication/archive/v"
				.. version
				.. "/KDSingleApplication-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/ninja",
					"zoi:@main/kde/qt6-base:dev",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kdsingleapplication",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "KDSingleApplication-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkdsingleapplication-qt6.so",
	"usr/lib/qt6/mkspecs",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDSingleApplication_QT6=ON",
			-- As Fedora: upstream's tests (off by default).
			"-DKDSingleApplication_TESTS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Upstream installs its README and license texts as documentation;
	-- the licenses go where zlicense() puts them.
	sh.run([[rm -r "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Fedora runs them, on Qt's offscreen platform
			# with a private home and runtime directory (the instances meet on
			# a local socket there).
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure
			# The staged files.
			test -e "$ROOT/usr/lib/libkdsingleapplication-qt6.so.1.2"
			readelf -d "$ROOT/usr/lib/libkdsingleapplication-qt6.so.1.2" | grep -q 'libQt6Network\.so\.6'
			test ! -e "$ROOT/usr/lib/libkdsingleapplication-qt6.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kdsingleapplication-qt6/kdsingleapplication.h"
			test -f "$ROOT/usr/lib/cmake/KDSingleApplication-qt6/KDSingleApplication-qt6Config.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KDSingleApplication-qt6/KDSingleApplication-qt6ConfigVersion.cmake"
			test -f "$ROOT/usr/lib/qt6/mkspecs/modules/qt_KDSingleApplication.pri"
			test -L "$ROOT/usr/lib/libkdsingleapplication-qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
