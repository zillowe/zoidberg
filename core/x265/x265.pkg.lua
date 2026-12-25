local version = ZOI.VERSION or "4.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball, which is not signed.
local sha512 =
	"0c4ded0388b79ecdfe28b7f48da095ecb12a7e1fc7cd92f8d35a850087de562081582de69846a7d64e03889d6b8da620b5fa084dac3ab8734a05552f68bf8623"

-- As Arch Linux builds it: 10-bit and 12-bit encoders built static and
-- linked into the 8-bit shared library (one libx265 for every bit depth),
-- with HDR10+ and the x265 program, without libnuma (as Arch Linux's build,
-- whose clean chroot lacks it). core/ffmpeg links it (--enable-libx265).

metadata({
	name = "x265",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "H.265/HEVC video encoder",
	website = "https://www.x265.org/",
	git = "https://bitbucket.org/multicoreware/x265_git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MulticoreWare and the x265 authors",
		website = "https://www.x265.org/",
	},
	-- main: libx265.so and the x265 program
	-- dev: the headers, libx265.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "x265" },
		dev = {},
	},
	sub_provides = {
		main = { "libx265.so" },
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
			commands = { "x265" },
			hints = { dnf = "x265", pacman = "x265", apt = "x265" },
		},
	},
	tags = { "c++", "library", "cli", "video", "codec", "hevc" },
	sources = {
		{
			url = "https://bitbucket.org/multicoreware/x265_git/downloads/x265_" .. version .. ".tar.gz",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/x265",
				},
			},
		},
	},
})

local src = "x265_" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			# As Arch Linux: GCC 15 and later need the header for uint8_t.
			f="$SRC/source/dynamicHDR10/json11/json11.cpp"
			sed -i 's/^#include <limits>.*/&\n#include <cstdint>/' "$f"
			grep -q '^#include <cstdint>' "$f"
			common="-S $SRC/source -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None -DENABLE_HDR10_PLUS=TRUE -DENABLE_LIBNUMA=OFF -Wno-dev"
			hdr="-DENABLE_CLI=FALSE -DENABLE_SHARED=FALSE -DEXPORT_C_API=FALSE -DHIGH_BIT_DEPTH=TRUE"
			cmake -B build-10 $common $hdr
			cmake --build build-10 -j"$(nproc)"
			cmake -B build-12 $common $hdr -DMAIN12=TRUE
			cmake --build build-12 -j"$(nproc)"
			cmake -B build $common -DENABLE_SHARED=TRUE -DENABLE_STATIC=FALSE \
				-DEXTRA_LIB='x265_main10.a;x265_main12.a' -DEXTRA_LINK_FLAGS='-L .' \
				-DLINKED_10BIT=TRUE -DLINKED_12BIT=TRUE
			ln -sfr build-10/libx265.a build/libx265_main10.a
			ln -sfr build-12/libx265.a build/libx265_main12.a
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
	sh.run([[rm -f "$ROOT"/usr/lib/libx265.a]])
	if sub == "main" then
		files.keep({ "usr/lib/libx265.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libx265.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged x265 has the three bit depths linked in and encodes
		-- two grey 64x64 frames, at 8 and 10 bits.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/x265" --version 2>&1 | grep -q '8bit+10bit+12bit'
			w="$(mktemp -d "$PWD/x265-test.XXXXXX")"
			head -c 12288 /dev/zero | tr '\0' '\200' > "$w/in.yuv"
			"$ROOT/usr/bin/x265" --input-res 64x64 --fps 25 --frames 2 -o "$w/out8.hevc" "$w/in.yuv"
			"$ROOT/usr/bin/x265" --input-res 64x64 --fps 25 --frames 2 --output-depth 10 -o "$w/out10.hevc" "$w/in.yuv"
			test -s "$w/out8.hevc" && test -s "$w/out10.hevc"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/x265.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" x265
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
