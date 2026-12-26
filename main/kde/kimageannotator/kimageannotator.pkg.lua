local version = ZOI.VERSION or "0.7.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512sums). Upstream signs nothing (Arch Linux builds the
-- git tag).
local sha512 =
	"baccdac1972d9bebdf2bf7fbaaacad9a3cd8a7149f3505e620e093069f985208cd097077bc0e4fb3fdd2c0a5885aaf1d385a2b568efebf7146a5aac157e0c5ea"

-- kImageAnnotator, ksnip's image annotation widgets (arrows, text, blur,
-- stickers), built for Qt 6 as a shared library with its translations, as
-- Arch Linux builds it. Gwenview's annotation tool uses it.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching AnnotationTabContextMenuTest are left out, as Alpine Linux
-- leaves them out.
--   main: the library and translations
--   dev:  the headers, .so link and CMake package

metadata({
	name = "kimageannotator",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tool for annotating images",
	website = "https://github.com/ksnip/kImageAnnotator",
	git = "https://github.com/ksnip/kImageAnnotator",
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
		main = { "libkImageAnnotator.so" },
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
			libs = { "libkImageAnnotator.so.0" },
			hints = { dnf = "kimageannotator-qt6", pacman = "kimageannotator" },
		},
	},
	tags = { "qt6", "library", "widgets", "image", "annotation" },
	sources = {
		{
			url = "https://github.com/ksnip/kImageAnnotator/archive/v"
				.. version
				.. "/kimageannotator-"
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
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/kde/kcolorpicker:dev",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@main/kde/kcolorpicker",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-svg",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcolorpicker:dev",
					"zoi:@main/kde/kimageannotator",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kImageAnnotator-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkImageAnnotator.so",
}

function build()
	once.run("built", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/test-image-format.patch"]], { SRC = src })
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
				ctest --test-dir build/tests --output-on-failure -E 'AnnotationTabContextMenuTest'
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkImageAnnotator.so.0"
			readelf -d "$ROOT/usr/lib/libkImageAnnotator.so.0" | grep -q 'libkColorPicker'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libkImageAnnotator.so"
			test -f "$ROOT/usr/share/kImageAnnotator/translations/kImageAnnotator_de.qm"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kImageAnnotator-Qt6/kImageAnnotator/KImageAnnotator.h"
			test -f "$ROOT/usr/include/kImageAnnotator-Qt6/kImageAnnotator/KImageAnnotatorExport.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/kImageAnnotator-Qt6/kImageAnnotator-Qt6Config-version.cmake"
			test -L "$ROOT/usr/lib/libkImageAnnotator.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
