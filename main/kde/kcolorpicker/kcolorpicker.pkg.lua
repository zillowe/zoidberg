local version = ZOI.VERSION or "0.3.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512sums). Upstream signs nothing (Arch Linux builds the
-- git tag).
local sha512 =
	"bb91d8dfa555e60206665453cde8f4f7536154fe7660aeab276c0a509bdb19caf04276eb0935537b390657881db020ecb943de3e5b8d286f3cd7d89bf7010674"

-- kColorPicker, ksnip's Qt colour picker button, built for Qt 6 as a shared
-- library as Arch Linux builds it. @main/kde/kimageannotator uses it.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them).
--   main: the library
--   dev:  the headers, .so link and CMake package

metadata({
	name = "kcolorpicker",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt based Color Picker with popup menu",
	website = "https://github.com/ksnip/kColorPicker",
	git = "https://github.com/ksnip/kColorPicker",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Damir Porobic",
		website = "https://github.com/ksnip",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libkColorPicker.so" },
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
			libs = { "libkColorPicker.so.0" },
			hints = { dnf = "kcolorpicker-qt6", pacman = "kcolorpicker" },
		},
	},
	tags = { "qt6", "library", "widgets", "color-picker" },
	sources = {
		{
			url = "https://github.com/ksnip/kColorPicker/archive/v"
				.. version
				.. "/kcolorpicker-"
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcolorpicker",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kColorPicker-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkColorPicker.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTS=ON",
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_WITH_QT6=ON",
			"-DBUILD_EXAMPLE=OFF",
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkColorPicker.so.0"
			readelf -d "$ROOT/usr/lib/libkColorPicker.so.0" | grep -q 'libQt6Widgets'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libkColorPicker.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kColorPicker-Qt6/kColorPicker/KColorPicker.h"
			test -f "$ROOT/usr/include/kColorPicker-Qt6/kColorPicker/KColorPickerExport.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/kColorPicker-Qt6/kColorPicker-Qt6Config-version.cmake"
			test -L "$ROOT/usr/lib/libkColorPicker.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
