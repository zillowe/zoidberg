local version = ZOI.VERSION or "0.5"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.5 tag and the trained network it is built
-- with (lpcnet_191005_v1.0.tgz, C sources of the model's weights); both
-- hashes match Fedora's sources file (sha512). Upstream signs nothing, and
-- the server upstream's build downloads the model from (rowetel.com) no
-- longer has it, so it comes from Fedora's lookaside cache, by that hash.
local sha512 =
	"5582356a4075ea844999a53f3103a19951276db943a20ed43170ef56627d96e92381c479a55b22266d8805e769b6409410542407ad19a97ce24da17b21fbcd79"
local model = "lpcnet_191005_v1.0.tgz"
local model_sha512 =
	"ffa52c492f2ef1ca09c34b321b36d9dd26f6d3a2e807f4601858b45a1c6159b45b846bfaf3d37c74acead955c0ad47c2d06cb08b8347d5ec441cd751f2110167"

-- LPCNet for FreeDV: the neural-network speech codec of FreeDV 2020, which
-- core/codec2 links (its LPCNet modes), as Fedora builds it (Arch Linux
-- does not package it): the model's sources placed where upstream's CMake
-- looks for them instead of downloading them, and Fedora's patch
-- (patches/) that links libm. Upstream picks -mavx2/-mavx/-msse4.1 from
-- the build host's /proc/cpuinfo; that detection is turned off here, so
-- the library runs on any CPU of the architecture (the portable C kernels).
-- Split:
--   main: liblpcnetfreedv.so.0.5
--   dev:  the header, .so link, CMake package and the lpcnet_enc and
--         lpcnet_dec tools (as Fedora's devel package)

metadata({
	name = "lpcnetfreedv",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LPCNet neural-network speech codec for FreeDV",
	website = "https://github.com/drowe67/LPCNet",
	git = "https://github.com/drowe67/LPCNet",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jean-Marc Valin, David Rowe and the LPCNet contributors",
		website = "https://github.com/drowe67/LPCNet",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "lpcnet_dec", "lpcnet_enc" },
	},
	sub_provides = {
		main = { "liblpcnetfreedv.so" },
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
			libs = { "liblpcnetfreedv.so.0.5" },
			hints = { dnf = "lpcnetfreedv", apt = "liblpcnetfreedv0" },
		},
	},
	tags = { "c", "library", "audio", "codec", "speech", "radio" },
	sources = {
		{
			url = "https://github.com/drowe67/LPCNet/archive/v" .. version .. "/LPCNet-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://src.fedoraproject.org/repo/pkgs/lpcnetfreedv/"
				.. model
				.. "/sha512/"
				.. model_sha512
				.. "/"
				.. model,
			sha512 = model_sha512,
			-- upstream's CMake unpacks it from the build directory
			extract = false,
		},
		{ path = "patches/lpcnetfreedv-libm.patch" },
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lpcnetfreedv",
				},
			},
		},
	},
	test = {
		required = {
			-- writes the test tone
			"zoi:@core/python",
		},
	},
})

local src = "LPCNet-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i ../lpcnetfreedv-libm.patch
			mkdir -p build
			cp "$MODEL" build/
		]],
			{ SRC = src, MODEL = model }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- upstream asks for CMake 3.0
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			-- no CPU detection on the build host: portable code
			"-DDISABLE_CPU_OPTIMIZATION=ON",
			"-DAVX2=OFF",
			"-DAVX=OFF",
			"-DSSE=OFF",
			"-DNEON=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/liblpcnetfreedv.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/bin", "usr/include", "usr/lib/liblpcnetfreedv.so", "usr/lib/cmake" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/liblpcnetfreedv.so.$VER"
			readelf -d "$ROOT/usr/lib/liblpcnetfreedv.so.$VER" | grep -q 'NEEDED.*\[libm\.so'
		]],
		-- Two seconds of a 16 kHz tone through the quantised encoder and
		-- the network decoder.
		dev = [[
			test -f "$ROOT/usr/include/lpcnet/lpcnet_freedv.h"
			export LD_LIBRARY_PATH="$PWD/build/src"
			w="$(mktemp -d "$PWD/lpcnet-test.XXXXXX")"
			python3 -c '
import math, struct, sys
sys.stdout.buffer.write(b"".join(struct.pack("<h", int(8000 * math.sin(2 * math.pi * 440 * i / 16000))) for i in range(32000)))
' > "$w/in.raw"
			"$ROOT/usr/bin/lpcnet_enc" -s < "$w/in.raw" > "$w/out.bit"
			test -s "$w/out.bit"
			"$ROOT/usr/bin/lpcnet_dec" -s < "$w/out.bit" > "$w/back.raw"
			test "$(stat -c %s "$w/back.raw")" -gt 16000
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
