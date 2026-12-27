local version = ZOI.VERSION or "2.5.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDAB's release tarball; the hash matches Arch Linux's PKGBUILD (sha256;
-- Fedora is still on 2.4.0). Upstream signs releases (key
-- E86C000370B1B9E2A9191AD53DBFB6882C9358FB, KDAB, listed by Arch Linux),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects; Arch Linux checks the signature, and the pinned hash
-- is the trust anchor.
local sha256 = "d86c86c7a186a16400e08f78da2c6d0ac792d45822ced5cba29e3537edee952a"

-- KDDockWidgets, KDAB's advanced docking framework for Qt, as Arch Linux
-- builds it: Qt 6, both front ends (Qt Widgets and Qt Quick), with fmt and
-- spdlog for logging and nlohmann-json for layout saving. Kdenlive
-- (@main/kde/kdenlive) docks its panels with it. Upstream's tests and
-- examples are off, as Arch Linux; test() checks the staged files.
--   main: libkddockwidgets-qt6
--   dev:  the headers, .so link, CMake package and qmake module

metadata({
	name = "kddockwidgets",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Dock Widgets Library by KDAB for Qt6",
	website = "https://github.com/KDAB/KDDockWidgets",
	git = "https://github.com/KDAB/KDDockWidgets",
	license = "(GPL-2.0-only OR GPL-3.0-only) AND BSD-3-Clause AND MIT",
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
		main = { "libkddockwidgets-qt6.so" },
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
			libs = { "libkddockwidgets-qt6.so.4" },
			hints = { dnf = "kddockwidgets-qt6", pacman = "kddockwidgets" },
		},
	},
	tags = { "qt", "qt6", "kde", "library", "widgets", "docking" },
	sources = {
		{
			url = "https://github.com/KDAB/KDDockWidgets/releases/download/v"
				.. version
				.. "/kddockwidgets-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/spdlog",
					-- for Qt's private/qtx11extras_p.h, which includes xcb.h
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fmt",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/spdlog",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kddockwidgets",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "KDDockWidgets-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkddockwidgets-qt6.so",
	"usr/lib/qt6/mkspecs",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDDockWidgets_QT6=ON",
			"-DKDDockWidgets_FRONTENDS=qtwidgets;qtquick",
			"-DKDDockWidgets_TESTS=OFF",
			"-DKDDockWidgets_EXAMPLES=OFF",
			"-DKDDockWidgets_DOCS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Upstream installs its README and license texts as documentation;
	-- the licenses go where zlicense() puts them.
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	for _, l in ipairs({ "BSD-3-Clause", "GPL-2.0-only", "GPL-3.0-only", "MIT" }) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			lib="$(ls "$ROOT"/usr/lib/libkddockwidgets-qt6.so.*.*.* | head -1)"
			for l in libQt6Widgets libQt6Quick libspdlog libfmt; do
				readelf -d "$lib" | grep -q "$l"
			done
			test ! -e "$ROOT/usr/lib/libkddockwidgets-qt6.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/kddockwidgets-qt6"
			grep -qF "$VER" "$ROOT/usr/lib/cmake/KDDockWidgets-qt6/KDDockWidgets-qt6ConfigVersion.cmake"
			test -f "$ROOT/usr/lib/qt6/mkspecs/modules/qt_KDDockWidgets.pri"
			test -L "$ROOT/usr/lib/libkddockwidgets-qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
