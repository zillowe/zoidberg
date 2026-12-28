local version = ZOI.VERSION or "3.3.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.3.0 tag, pinned by hash. Upstream signs nothing
-- and Arch Linux, Fedora, Gentoo and Alpine Linux do not have it, so there is
-- no second source for the hash. Older versions have known security problems
-- (the last ones fixed in 3.3.0).
local sha512 =
	"234ef603f452e73b0ff34e697868e04601e47121d47dbd9989aac0c4f9d8f7eb1038206e1fce5612890ed98c7a2050124ed7a075dab52f451ceffdf73f915263"

-- Fraunhofer's decoder for H.266 (VVC) video, with the program vvdecapp,
-- which turns a bitstream into raw video. It chooses the CPU's instructions
-- when it runs. FFmpeg has a decoder of its own, so players do not need
-- this one. The format is covered by patents, like H.264 and H.265.

metadata({
	name = "vvdec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Decoder for H.266 (VVC) video",
	website = "https://github.com/fraunhoferhhi/vvdec",
	git = "https://github.com/fraunhoferhhi/vvdec",
	-- simde (thirdparty/) is MIT.
	license = "BSD-3-Clause-Clear AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fraunhofer HHI and the VVdeC authors",
		website = "https://www.hhi.fraunhofer.de/",
	},
	bins = { "vvdecapp" },
	provides = { "libvvdec.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c++", "video", "codec", "library", "cli" },
	sources = {
		{
			url = "https://github.com/fraunhoferhhi/vvdec/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vvdec-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "vvdec-" .. version

function build()
	-- Upstream installs nothing with cmake.lua's build type, None.
	cmake.configure(src, "build", {
		"-DBUILD_SHARED_LIBS=ON",
		"-DCMAKE_BUILD_TYPE=Release",
		"-DCMAKE_SKIP_INSTALL_RPATH=ON",
		"-DVVDEC_ENABLE_LINK_TIME_OPT=OFF",
		"-DVVDEC_ENABLE_WERROR=OFF",
		"-DVVDEC_INSTALL_VVDECAPP=ON",
		"-DVVDEC_TOPLEVEL_OUTPUT_DIRS=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's unit tests compare the code for each CPU with the plain
	-- one; its test videos are a download. @main/vvenc's test decodes a
	-- video with this one.
	-- They need the static library.
	cmake.configure(src, "build-static", {
		"-DBUILD_SHARED_LIBS=OFF",
		"-DCMAKE_BUILD_TYPE=Release",
		"-DVVDEC_ENABLE_LINK_TIME_OPT=OFF",
		"-DVVDEC_ENABLE_WERROR=OFF",
		"-DVVDEC_TOPLEVEL_OUTPUT_DIRS=OFF",
	})
	cmake.build("build-static")
	-- The tests with videos are listed as MISSING, and fail, without them.
	cmake.test("build-static", { "-R", "^vvdec_unit_test$" })
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/vvdecapp" --version 2>&1 | grep -qF "$VER"
		test -e "$ROOT/usr/lib/libvvdec.so.3"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libvvdec
	]], { VER = version })
	return true
end
