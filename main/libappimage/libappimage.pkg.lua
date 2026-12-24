local version = ZOI.VERSION or "1.0.4.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream tags this release v1.0.4-5; Zoi's version is Arch Linux's 1.0.4.5.
local tag = version:gsub("^(%d+%.%d+%.%d+)%.(%d+)$", "%1-%2")
-- Debian's copy of the 1.0.4-5 release (GitHub's archive of the tag); the
-- hash matches Debian's libappimage_1.0.4-5-7.dsc (SHA256). Upstream signs
-- nothing (Arch Linux builds the git tag), and no other distribution
-- publishes a hash of a release tarball.
local sha256 = "2c4e18860a790c5959da6eb064cbd07f165fe6a9b15989491a3a3f176d06af31"

-- libappimage, the AppImage reference library (reading AppImages, desktop
-- integration and thumbnails), as Arch Linux builds it: every dependency
-- from the system (xz, @main/squashfuse, libarchive, @main/boost's
-- filesystem library, @main/xdg-utils-cxx), with icons rendered through
-- cairo and librsvg. Arch Linux's two fixes are applied: upstream commit
-- 1e0515b2 (a missing <cstdint> include, for GCC 13 and later) with sed,
-- and its CMake 4 patch, which only raises cmake_minimum_required, also
-- with sed: the installed CMake package holds some of these files, so
-- programs that use it need them too. It turns on @main/kde/kfilemetadata's
-- AppImage extractor and @main/kde/kio/extras' AppImage thumbnailer.
-- Upstream's tests need a bundled GoogleTest checkout that the release does
-- not carry (Arch Linux builds without them), so test() checks the staged
-- files.
--   main: the shared library
--   dev:  the headers, .so link, static helper libraries, CMake package and
--         pkg-config file

metadata({
	name = "libappimage",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Reference implementation of the AppImage specification",
	website = "https://appimage.org/",
	git = "https://github.com/AppImageCommunity/libappimage",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The AppImage project",
		website = "https://appimage.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libappimage.so" },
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
			libs = { "libappimage.so.1.0" },
			hints = { pacman = "libappimage", apt = "libappimage1.0abi1t64" },
		},
	},
	tags = { "c++", "library", "appimage", "packaging" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/liba/libappimage/libappimage_" .. tag .. ".orig.tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/libarchive",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vim",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/librsvg:dev",
					"zoi:@main/squashfuse:dev",
					"zoi:@main/xdg-utils-cxx:dev",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libarchive",
					"zoi:@core/xz",
					"zoi:@main/boost",
					"zoi:@main/cairo",
					"zoi:@main/librsvg",
					"zoi:@main/squashfuse",
					"zoi:@main/xdg-utils-cxx",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/libarchive",
					"zoi:@core/xz",
					"zoi:@main/boost:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/libappimage",
					"zoi:@main/librsvg:dev",
					"zoi:@main/squashfuse:dev",
					"zoi:@main/xdg-utils-cxx:dev",
				},
			},
		},
	},
})

local src = "libappimage-" .. tag
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libappimage.so",
	"usr/lib/*.a",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- Upstream commit 1e0515b2 (Arch Linux cherry-picks it).
		sh.run(
			[[grep -q '<cstdint>' "$SRC/src/libappimage/utils/hashlib.h" ||
				sed -i 's|^#include <istream>$|#include <cstdint>\n#include <istream>|' "$SRC/src/libappimage/utils/hashlib.h"
			grep -q '<cstdint>' "$SRC/src/libappimage/utils/hashlib.h"
			find "$SRC" \( -name CMakeLists.txt -o -name '*.cmake' \) -exec \
				sed -i 's/^cmake_minimum_required(VERSION [23]\.[0-9.]*)/cmake_minimum_required(VERSION 3.20)/' {} +
			grep -qx 'cmake_minimum_required(VERSION 3.20)' "$SRC/cmake/scripts.cmake"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Fat LTO objects for the static helper libraries, as Arch Linux.
		sh.run(
			[[
			export CFLAGS="$CFLAGS -ffat-lto-objects"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DUSE_SYSTEM_XZ=ON \
				-DUSE_SYSTEM_SQUASHFUSE=ON \
				-DUSE_SYSTEM_LIBARCHIVE=ON \
				-DUSE_SYSTEM_BOOST=ON \
				-DUSE_SYSTEM_XDGUTILS=ON \
				-DBUILD_TESTING=OFF
		]],
			{ SRC = src }
		)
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
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libappimage.so.1.0"
			readelf -d "$ROOT/usr/lib/libappimage.so.1.0" | grep -q 'libsquashfuse'
			readelf -d "$ROOT/usr/lib/libappimage.so.1.0" | grep -q 'libarchive'
			readelf -d "$ROOT/usr/lib/libappimage.so.1.0" | grep -q 'librsvg-2'
			nm -D --defined-only "$ROOT/usr/lib/libappimage.so.1.0" | grep -q ' appimage_get_type$'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libappimage.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/appimage/appimage.h"
			test -f "$ROOT/usr/include/appimage/core/AppImage.h"
			test -L "$ROOT/usr/lib/libappimage.so"
			test -f "$ROOT/usr/lib/libappimage_shared.a"
			test -f "$ROOT/usr/lib/cmake/libappimage/libappimageConfig.cmake"
			grep -qx 'cmake_minimum_required(VERSION 3.20)' "$ROOT/usr/lib/cmake/libappimage/scripts.cmake"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libappimage
		]],
	}
	sh.run(checks[sub])
	return true
end
