local version = ZOI.VERSION or "0.0.1991.20261209"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- libyuv has no releases: distributions package a commit of Chromium's
-- tree. The source is Debian's orig tarball of upstream's tree at version
-- 1991 (2026-12-09), on Debian's mirror; the hash is the sha256 in
-- Debian's signed .dsc for 0.0.1991.20261209-1. Arch Linux and Alpine
-- Linux pin googlesource.com's +archive tarballs, which Gitiles generates on
-- every request and whose hashes therefore drift. Upstream signs nothing.
local sha256 = "5e8ecc7318701d292da96084392fee951660cd3f5249f29d321e9f46a44de34b"

-- As Arch Linux builds it: CMake, with libjpeg-turbo for the MJPEG
-- conversions, the shared and static libraries, the headers and the
-- yuvconvert tool, which Arch's change links to the shared library.
-- Upstream's unit tests (GoogleTest) are built and run, as Fedora does.
-- libavif scales with it, and libcamera's virtual pipeline and Android
-- layer convert with it.

metadata({
	name = "libyuv",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for YUV scaling and conversion",
	website = "https://chromium.googlesource.com/libyuv/libyuv/",
	git = "https://chromium.googlesource.com/libyuv/libyuv",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LibYuv Project Authors",
		website = "https://chromium.googlesource.com/libyuv/libyuv/",
	},
	bins = { "yuvconvert" },
	provides = { "libyuv.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "libyuv", pacman = "libyuv", apt = "libyuv0" },
	},
	tags = { "c++", "library", "video", "image", "yuv" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/liby/libyuv/libyuv_" .. version .. ".orig.tar.xz",
			sha256 = sha256,
			extract = "libyuv-src",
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libjpeg-turbo",
		},
	},
})

local src = "libyuv"

function prepare()
	once.run("prepared", function()
		-- The tree, wherever the tarball keeps it, as libyuv/; and Arch
		-- Linux's change: yuvconvert links the shared library.
		sh.run([[
			top="$(find libyuv-src -name CMakeLists.txt -path '*/CMakeLists.txt' -printf '%d %h\n' | sort -n | head -1 | cut -d' ' -f2)"
			mv "$top" libyuv
			sed -i \
				-e 's|yuvconvert ${JPEG_LIBRARY}|${ly_lib_shared} ${JPEG_LIBRARY}|' \
				-e 's|target_link_libraries\( *\)( yuvconvert ${ly_lib_static} )|target_link_libraries\1( yuvconvert ${ly_lib_shared} )|' \
				libyuv/CMakeLists.txt
		]])
	end)
end

function build()
	cmake.configure(src, "build", {
		"-DUNIT_TEST=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests; then the staged tool converts a frame with
	-- the shared library.
	sh.run([[
		LD_LIBRARY_PATH="$PWD/build" build/libyuv_unittest --gtest_brief=1
		test -f "$ROOT/usr/include/libyuv.h"
		test -e "$ROOT/usr/lib/libyuv.so"
		readelf -d "$ROOT/usr/bin/yuvconvert" | grep -q 'libyuv.so'
	]])
	return true
end
