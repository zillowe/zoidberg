local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d17deeee869f105546003904763389224b79e12b15fe01efeba9a6326c67a929756a7578b220576cf04e6950b3ba9cc63fcd251071b45d520dd5aacc64c921c6"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
}

-- libkomparediff2, the library Kompare (@main/kde/kompare) and KDevelop use
-- to parse and model diffs, as Arch Linux builds it. Upstream's parser
-- tests run in test(), as Alpine Linux's check() runs them (Arch Linux
-- builds without them).
--   main: the library and its translations
--   dev:  the headers, .so link and CMake package

metadata({
	name = "libkomparediff2",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to compare files and strings",
	website = "https://invent.kde.org/sdk/libkomparediff2",
	git = "https://invent.kde.org/sdk/libkomparediff2",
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
		main = { "libkomparediff2.so" },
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
			libs = { "libkomparediff2.so.6" },
			hints = { dnf = "libkomparediff2", pacman = "libkomparediff2" },
		},
	},
	tags = { "kde", "qt6", "library", "diff" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libkomparediff2-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kxmlgui:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkomparediff2",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libkomparediff2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkomparediff2.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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
		-- Upstream's tests (diff parsing), on Qt's offscreen platform with a
		-- private home; then the staged library.
		main = [[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libkomparediff2.so.6"
			readelf -d "$ROOT/usr/lib/libkomparediff2.so.6" | grep -q 'libKF6KIOCore'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libkomparediff2.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KompareDiff2/KompareDiff2/DiffModel"
			test -f "$ROOT/usr/include/KompareDiff2/komparediff2/diffmodel.h"
			test -f "$ROOT/usr/include/KompareDiff2/komparediff2_version.h"
			test -f "$ROOT/usr/lib/cmake/KompareDiff2/KompareDiff2Config.cmake"
			test -L "$ROOT/usr/lib/libkomparediff2.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
