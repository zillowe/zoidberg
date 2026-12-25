local version = ZOI.VERSION or "26.3.5"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the intel-onevpl-26.3.5 tag, pinned by Arch Linux's
-- sha256sums. Upstream publishes no signature.
local sha256 = "92867a0f8c09d81419102a61713e9f98dfd2af3fc9c91c6f4fb6d0c784c8e442"

-- As Arch Linux: Intel's oneVPL runtime for GPUs from Tiger Lake on
-- (libmfx-gen, which @core/libvpl's dispatcher loads for Quick Sync Video),
-- built with NDEBUG and audio encoding, without upstream's tests (they need
-- googletest). Arch Linux's patch only quiets the Makefile build and is not
-- needed with Ninja. Intel GPUs exist on x86 only: this package is for
-- amd64.

metadata({
	name = "vpl-gpu-rt",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intel VPL runtime implementation for Intel GPUs (Tiger Lake and newer)",
	website = "https://github.com/intel/vpl-gpu-rt",
	git = "https://github.com/intel/vpl-gpu-rt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/vpl-gpu-rt",
	},
	provides = { "libmfx-gen.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmfx-gen.so.1.2" },
		hints = { dnf = "intel-vpl-gpu-rt", pacman = "vpl-gpu-rt", apt = "libmfx-gen1.2" },
	},
	tags = { "c++", "library", "intel", "video", "qsv", "hardware-acceleration" },
	sources = {
		{
			url = "https://github.com/intel/vpl-gpu-rt/archive/intel-onevpl-"
				.. version
				.. "/vpl-gpu-rt-"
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
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libdrm",
			"zoi:@core/libva",
			"zoi:@main/intel-media-driver",
		},
	},
})

local src = "vpl-gpu-rt-intel-onevpl-" .. version

function build()
	sh.run(
		[[
		export CFLAGS="${CFLAGS:-} -DNDEBUG" CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
		cmake -S "$SRC" -B build -G Ninja \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_BUILD_TYPE=None \
			-DBUILD_TESTS=OFF \
			-DMFX_ENABLE_AENC=ON \
			-Wno-dev
	]],
		{ SRC = src }
	)
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged runtime exports the oneVPL entry points the dispatcher
	-- looks up (with their symbol versions).
	sh.run([[
		lib="$ROOT/usr/lib/libmfx-gen.so.1.2"
		nm -D --defined-only "$lib" | grep -q ' MFXInitialize@@'
		nm -D --defined-only "$lib" | grep -q ' MFXQueryImplsDescription@@'
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmfx-gen
	]])
	return true
end
