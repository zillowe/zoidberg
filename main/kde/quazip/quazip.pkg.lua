local version = ZOI.VERSION or "1.7.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Fedora downloads it; the hash
-- matches Fedora's sources file (SHA512). Arch Linux builds the same tag
-- from git. Upstream signs nothing.
local sha512 =
	"423e38def8f93c4c3e7d261227ce0d38f9048d84e2aca029e21b5d0b71915a7ab14d3836a7ed3081cf9f6d3369aaf4eec44ffe2d652cc1a011c211bb940b7e91"

-- QuaZip, a Qt wrapper for zlib's minizip (ZIP archives as QIODevices), as
-- Arch Linux builds its quazip-qt6: Qt 6 (with Qt5Compat's text codecs),
-- shared, with zlib and bzip2 (QuaZip uses its own bundled minizip
-- sources). Krita (@main/kde/krita) reads and writes .kra files with it.
-- Upstream's tests are built and run in test(), as Fedora.
--   main: libquazip1-qt6
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "quazip",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C++ wrapper for the ZIP/UNZIP C package (Qt 6)",
	website = "https://stachenov.github.io/quazip/",
	git = "https://github.com/stachenov/quazip",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sergey A. Tachenov and the QuaZip contributors",
		website = "https://github.com/stachenov/quazip",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libquazip1-qt6.so" },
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
			libs = { "libquazip1-qt6.so.1.7" },
			hints = { dnf = "quazip-qt6", pacman = "quazip-qt6", apt = "libquazip1-qt6-1" },
		},
	},
	tags = { "qt", "qt6", "library", "zip", "compression" },
	sources = {
		{
			url = "https://github.com/stachenov/quazip/archive/v" .. version .. "/quazip-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@core/zlib",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/quazip",
				},
			},
		},
	},
})

local src = "quazip-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libquazip1-qt6.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DQUAZIP_QT_MAJOR_VERSION=6",
			"-DQUAZIP_ENABLE_TESTS=ON",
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
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libquazip1-qt6.so.1.7"
			for lib in libz libbz2 libQt6Core5Compat; do
				readelf -d "$ROOT/usr/lib/libquazip1-qt6.so.1.7" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/QuaZip-Qt6-$VER/quazip/quazip.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion quazip1-qt6)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/QuaZip-Qt6-$VER/QuaZip-Qt6Config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
