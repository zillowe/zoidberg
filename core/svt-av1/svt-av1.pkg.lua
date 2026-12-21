local version = ZOI.VERSION or "4.3.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha512 =
	"1d131943fef2bea9bb7a193aae8d10e5225cb8df36a880633226105f88ef735a48c29a0d78d578933b9f0bca2f41a16023ce71adf46c4f0e587f7123d60f074a"

-- As Arch Linux builds it: shared, no -march=native (NATIVE=OFF), the
-- distribution's flags instead of the forced Release type, with the
-- SvtAv1EncApp encoder. Upstream's unit tests download GoogleTest and
-- test vectors, so they are not built. core/ffmpeg links it
-- (--enable-libsvtav1).

metadata({
	name = "svt-av1",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Scalable Video Technology AV1 encoder",
	website = "https://gitlab.com/AOMediaCodec/SVT-AV1",
	git = "https://gitlab.com/AOMediaCodec/SVT-AV1.git",
	license = "BSD-3-Clause-Clear",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Alliance for Open Media and the SVT-AV1 contributors",
		website = "https://gitlab.com/AOMediaCodec/SVT-AV1",
	},
	-- main: libSvtAv1Enc.so.4 and SvtAv1EncApp
	-- dev: the headers, libSvtAv1Enc.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "SvtAv1EncApp" },
		dev = {},
	},
	sub_provides = {
		main = { "libSvtAv1Enc.so" },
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
			libs = { "libSvtAv1Enc.so.4" },
			hints = { dnf = "svt-av1-libs", pacman = "svt-av1", apt = "libsvtav1enc4" },
		},
	},
	tags = { "c", "library", "cli", "video", "codec", "av1" },
	sources = {
		{
			url = "https://github.com/AOMediaCodec/SVT-AV1/archive/v" .. version .. ".tar.gz",
			name = "SVT-AV1-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/svt-av1",
				},
			},
		},
	},
})

local src = "SVT-AV1-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: keep the distribution's build type.
		sh.run([[sed -i '/CMAKE_BUILD_TYPE Release/d' "$SRC/CMakeLists.txt"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DNATIVE=OFF -DBUILD_TESTING=OFF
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
		files.keep({ "usr/lib/libSvtAv1Enc.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libSvtAv1Enc.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/PATENTS.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged encoder turns two grey 64x64 frames into an AV1 stream.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/svt-test.XXXXXX")"
			head -c 12288 /dev/zero | tr '\0' '\200' > "$w/in.yuv"
			"$ROOT/usr/bin/SvtAv1EncApp" -w 64 -h 64 -n 2 --preset 12 -i "$w/in.yuv" -b "$w/out.ivf"
			test -s "$w/out.ivf"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/svt-av1/EbSvtAv1Enc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion SvtAv1Enc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
