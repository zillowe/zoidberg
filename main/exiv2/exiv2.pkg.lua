local version = ZOI.VERSION or "0.28.9"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signed source tarball; this is GitHub's archive of
-- the v0.28.9 tag, pinned by hash. The hash matches Alpine Linux's APKBUILD
-- and Fedora's sources file (sha512).
local sha512 =
	"a7fa8fb19e54cdf0b9aac917087c86d45ea1b4a991a85ea8c5dd96af0289df63823901e44604d4c8df55883dcd19aee2efc48d7b5fde313dc0787b842a223a4a"

-- As Arch Linux builds it: video, NLS, XMP (Expat), BMFF (with Brotli),
-- the web-ready support with libcurl, INI configuration (libinih), and
-- the unit tests (GoogleTest) and samples that upstream's tests use (not
-- installed, as Arch Linux removes them).
-- Split as Fedora splits it: main (libexiv2 and its translations), dev
-- (headers, .so link, pkg-config and CMake files) and tools (the exiv2
-- program and its manual page).

metadata({
	name = "exiv2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Exif, IPTC and XMP metadata manipulation library and tools",
	website = "https://exiv2.org/",
	git = "https://github.com/Exiv2/exiv2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andreas Huggel, Robin Mills and the Exiv2 contributors",
		website = "https://exiv2.org/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main", "tools" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "exiv2" },
	},
	sub_provides = {
		main = { "libexiv2.so" },
		dev = {},
		tools = {},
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
			libs = { "libexiv2.so.28" },
			hints = { dnf = "exiv2-libs", pacman = "exiv2", apt = "libexiv2-28" },
		},
		tools = {
			commands = { "exiv2" },
			hints = { dnf = "exiv2", pacman = "exiv2", apt = "exiv2" },
		},
	},
	tags = { "c++", "library", "image", "metadata", "exif", "xmp" },
	sources = {
		{
			url = "https://github.com/Exiv2/exiv2/archive/refs/tags/v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli:dev",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gtest:dev",
					"zoi:@core/libinih",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's tests
					"zoi:@core/python",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/curl",
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gettext",
					"zoi:@core/glibc",
					"zoi:@core/libinih",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/exiv2",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/exiv2",
				},
			},
		},
	},
})

local src = "exiv2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libexiv2.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}
local tools_files = { "usr/bin", "usr/share/man/man1" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_RPATH=ON",
			"-DEXIV2_BUILD_SAMPLES=ON",
			"-DEXIV2_BUILD_UNIT_TESTS=ON",
			"-DEXIV2_ENABLE_VIDEO=ON",
			"-DEXIV2_ENABLE_NLS=ON",
			"-DEXIV2_ENABLE_XMP=ON",
			"-DEXIV2_ENABLE_CURL=ON",
			"-DEXIV2_ENABLE_WEBREADY=ON",
			"-DEXIV2_ENABLE_BMFF=ON",
			"-DEXIV2_ENABLE_INIH=ON",
			"-DEXIV2_BUILD_DOC=OFF",
		})
		cmake.build("build")
		-- The samples are only for the tests: not installed (Arch Linux).
		sh.run([[sed -i '/samples\/cmake_install.cmake/d' build/cmake_install.cmake]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(tools_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep(tools_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit and regression tests (Arch Linux's check()).
		main = [[
			LD_LIBRARY_PATH="$PWD/build/lib" ninja -C build test
			test -e "$ROOT/usr/lib/libexiv2.so.28"
			readelf -d "$ROOT/usr/lib/libexiv2.so.28" | grep -q 'libcurl'
		]],
		dev = [[
			test -f "$ROOT/usr/include/exiv2/exiv2.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion exiv2)" = "$VER"
		]],
		-- exiv2 prints the Exif data of upstream's test images (at least
		-- one of them has some).
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/lib"
			"$ROOT/usr/bin/exiv2" --version | grep -q "$VER"
			found=
			for f in "$SRC"/test/data/*.jpg; do
				if "$ROOT/usr/bin/exiv2" -pt "$f" 2>/dev/null | grep -q '^Exif\.Image\.'; then
					found=1
					break
				fi
			done
			test -n "$found"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
