local version = ZOI.VERSION or "2.17.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512; Arch Linux's sha256
-- pins the same file) for GitHub's archive of the tag. Upstream publishes
-- no signature.
local sha512 =
	"4bf891a575541412b1f07d3ac85550e66026bc513996ad76685cb222eb312c496de8bd2a4715739f377dcd2650e91a998b66ef0383f74741a7d7422ffd7b56fa"

-- Intel's Video Processing Library dispatcher (oneVPL), as Arch Linux
-- builds it: CMake, NDEBUG, upstream's _FORTIFY_SOURCE instead of the
-- distribution's, no examples, with upstream's tests; the environment script
-- and preview READMEs removed. It loads the Intel GPU runtime
-- (@main/vpl-gpu-rt, optional as in Arch Linux) at run time, so Quick Sync
-- works once a runtime is installed; Arch's other optional runtime,
-- intel-media-sdk for older GPUs, is discontinued and not packaged.
-- core/ffmpeg links it (--enable-libvpl).

metadata({
	name = "libvpl",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Intel Video Processing Library (oneVPL) dispatcher",
	website = "https://intel.github.io/libvpl/",
	git = "https://github.com/intel/libvpl",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/libvpl",
	},
	-- main: libvpl.so.2
	-- dev: the headers, libvpl.so, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libvpl.so" },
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
			libs = { "libvpl.so.2" },
			hints = { dnf = "libvpl", pacman = "libvpl", apt = "libvpl2" },
		},
	},
	tags = { "c++", "library", "video", "hardware", "intel" },
	sources = {
		{
			url = "https://github.com/intel/libvpl/archive/v" .. version .. ".tar.gz",
			name = "libvpl-" .. version .. ".tar.gz",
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
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/vpl-gpu-rt: runtime implementation for Tiger Lake and newer GPUs",
				},
			},
			dev = {
				required = {
					"zoi:@core/libvpl",
				},
			},
		},
	},
})

local src = "libvpl-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/-Wp,-D_FORTIFY_SOURCE=[0-9]//') -DNDEBUG"
			export CXXFLAGS="$(printf '%s' "${CXXFLAGS:-}" | sed 's/-Wp,-D_FORTIFY_SOURCE=[0-9]//') -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_SYSCONFDIR=/etc -DBUILD_EXAMPLES=OFF \
				-DBUILD_TESTS=ON -DINSTALL_EXAMPLES=OFF -Wno-dev
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/libvpl.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvpl.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
		sh.run([[find "$ROOT/usr/include/vpl/preview" -name README.txt -delete]])
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libvpl.so.2"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vpl/mfx.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" vpl
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
