local version = ZOI.VERSION or "1.14.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.14.0 tag, pinned by hash. Upstream signs
-- nothing and Arch Linux, Fedora, Gentoo and Alpine Linux do not have it, so
-- there is no second source for the hash.
local sha512 =
	"2b73f10a32da28bdc51913b5ecc229fe56ef0afe0d66a9bb1e76a9044dc04427e55587b6b9a0ca8d315220d4362b663e038a68a89e5b38ecf3ed2e7b5dcb0c58"

-- Fraunhofer's encoder for H.266 (VVC) video: half the size of H.265 for
-- the same picture, but slow to make. vvencapp takes raw video (YUV or Y4M),
-- as FFmpeg writes it. It chooses the CPU's instructions when it runs. The
-- format is covered by patents, like H.264 and H.265.

metadata({
	name = "vvenc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Encoder for H.266 (VVC) video",
	website = "https://github.com/fraunhoferhhi/vvenc",
	git = "https://github.com/fraunhoferhhi/vvenc",
	-- simde (thirdparty/) and JSON for Modern C++ are MIT.
	license = "BSD-3-Clause-Clear AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fraunhofer HHI and the VVenC authors",
		website = "https://www.hhi.fraunhofer.de/",
	},
	bins = { "vvencapp" },
	provides = { "libvvenc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c++", "video", "codec", "library", "cli" },
	sources = {
		{
			url = "https://github.com/fraunhoferhhi/vvenc/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vvenc-" .. version .. ".tar.gz",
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
					"zoi:@core/nlohmann-json",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/vvdec",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "vvenc-" .. version

function build()
	-- Upstream installs nothing with cmake.lua's build type, None.
	cmake.configure(src, "build", {
		"-DBUILD_SHARED_LIBS=ON",
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DVVENC_ENABLE_LINK_TIME_OPT=OFF",
		"-DVVENC_ENABLE_THIRDPARTY_JSON=SYSTEM",
		"-DVVENC_ENABLE_WERROR=OFF",
		"-DVVENC_TOPLEVEL_OUTPUT_DIRS=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests of the library; then the staged encoder makes a
	-- video that vvdec decodes to as many pictures.
	cmake.test("build", { "-R", "vvenclibtest|vvencinterfacetest" })
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/vvencapp" --version 2>&1 | grep -qF "$VER"
		in="$SRC/test/data/RTn23_80x44p15_f15.yuv"
		"$ROOT/usr/bin/vvencapp" -i "$in" -s 80x44 -r 15 --preset faster -o test.266
		vvdecapp -b test.266 -o test.yuv
		# 15 pictures of 80x44 with 4:2:0 colours, of 8 or 10 bits
		s="$(stat -c %s test.yuv)"
		test "$s" = 79200 || test "$s" = 158400
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libvvenc
	]], { SRC = src, VER = version })
	return true
end
