local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"33ee0b8706e487f8dc91778bee0b61c126daaf1a3fca39a701842936f4f56923f590d7439669013ee6462ffc1c266d0a67b941256af7dbcbbe98be72d40b944e"

-- As Arch Linux builds it: image format plugins for TIFF (system libtiff),
-- WebP (system libwebp), TGA, WBMP and ICNS. Plugins only (with their small
-- CMake packages), so the package is not split. Left off as in Arch Linux:
-- JPEG 2000 (Jasper) and MNG (libmng), neither packaged.

metadata({
	name = "imageformats",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plugins for additional image formats: TIFF, TGA, WBMP, WEBP",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtimageformats",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	replaces = { "@main/kde/qt6-imageformats<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/imageformats/libqwebp.so" },
		hints = { dnf = "qt6-qtimageformats", pacman = "qt6-imageformats" },
	},
	tags = { "qt", "qt6", "plugin", "image", "webp", "tiff" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtimageformats-everywhere-src-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libtiff",
			"zoi:@core/libwebp",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "qtimageformats-everywhere-src-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-imageformats" or ("qt6-imageformats-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The plugins link the system libraries.
		main = [[
			p="$ROOT/usr/lib/qt6/plugins/imageformats"
			for f in libqtiff.so libqwebp.so libqtga.so libqwbmp.so libqicns.so; do test -f "$p/$f"; done
			readelf -d "$p/libqtiff.so" | grep -q 'libtiff'
			readelf -d "$p/libqwebp.so" | grep -q 'libwebp'
			test -f "$ROOT/usr/lib/cmake/Qt6Gui/Qt6QTiffPluginConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
