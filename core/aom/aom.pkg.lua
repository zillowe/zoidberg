local version = ZOI.VERSION or "3.15.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512). Upstream publishes no
-- signature for the release tarball.
local sha512 =
	"c2b32bf25c009e9d360d48cca4891c5894ccf5f37c05889755ee9301dce9d40693ba72d2681a369902706d7106b7fc91269a66b761f7cb85061f2b51963a6113"

-- As Arch Linux builds it: CMake's Release type (upstream's -O3, no
-- assertions), shared only, _FORTIFY_SOURCE lowered to 0 as upstream asks,
-- with aomenc and aomdec. Not built: upstream's tests (they download the
-- test vectors and GoogleTest) and the Doxygen documentation (aom-docs).
-- core/ffmpeg links it (--enable-libaom).

metadata({
	name = "aom",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Alliance for Open Media AV1 video codec",
	website = "https://aomedia.org/",
	git = "https://aomedia.googlesource.com/aom",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Alliance for Open Media",
		website = "https://aomedia.org/",
	},
	-- main: libaom.so.3, aomenc and aomdec
	-- dev: the headers, libaom.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "aomdec", "aomenc" },
		dev = {},
	},
	sub_provides = {
		main = { "libaom.so" },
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
			libs = { "libaom.so.3" },
			hints = { dnf = "libaom", pacman = "aom", apt = "libaom3" },
		},
	},
	tags = { "c", "library", "cli", "video", "codec", "av1" },
	sources = {
		{
			url = "https://storage.googleapis.com/aom-releases/libaom-" .. version .. ".tar.gz",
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
					"zoi:@core/nasm",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
			},
			dev = {
				required = {
					"zoi:@core/aom",
				},
			},
		},
	},
})

local src = "libaom-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: the install rules do not need the static library.
		sh.run([[sed -i 's/aom aom_static/aom/' "$SRC/cmake/aom_install.cmake"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=0}"
			export CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=0}"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=1 -DENABLE_TESTS=0 -DENABLE_DOCS=0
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
		files.keep({ "usr/lib/libaom.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libaom.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged aomenc encodes two grey 64x64 frames to AV1 (IVF) and
		-- aomdec decodes them back to the same size.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/aom-test.XXXXXX")"
			head -c 12288 /dev/zero | tr '\0' '\200' > "$w/in.yuv"
			"$ROOT/usr/bin/aomenc" --help 2>&1 | grep -qF "$VER"
			"$ROOT/usr/bin/aomenc" --i420 -w 64 -h 64 --limit=2 --cpu-used=8 --ivf -o "$w/out.ivf" "$w/in.yuv"
			"$ROOT/usr/bin/aomdec" --rawvideo -o "$w/out.yuv" "$w/out.ivf"
			test "$(wc -c < "$w/out.yuv")" -eq 12288
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/aom/aom_encoder.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion aom)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
