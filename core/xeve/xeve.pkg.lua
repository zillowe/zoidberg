local version = ZOI.VERSION or "0.7.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Fedora's "free" tarball: upstream's v0.7.1 archive without src_main, the
-- Main profile's sources (Fedora's xeve_gen_free_tarball.sh removes only
-- that directory). It comes from Fedora's lookaside cache, by the sha512
-- of Fedora's sources file. Upstream signs nothing.
local sha512 =
	"866697b91868ed6d01c09eddea2f100046fb4cf6f5bad98ea324660738fe0097fb7bab892e19aec83663bdef90baf291ebc52e604b2e8a235c577343e4937973"

-- XEVE, Samsung's fast MPEG-5 Part 1 (EVC, Essential Video Coding)
-- encoder, as Fedora builds it (Arch Linux does not package it): the
-- Baseline profile only (-DSET_PROF=BASE: tools older than 20 years or
-- otherwise freely usable; the Main profile adds patented tools, so its
-- sources are not even in the tarball), with Fedora's patch (patches/)
-- that bounds a string copy of the encoder program. Upstream builds with
-- -Werror, which a newer compiler's warnings would turn into build
-- failures; it is dropped. The encoder program is linked statically to
-- the library, as upstream builds it. core/ffmpeg links it
-- (--enable-libxeveb), as Fedora's ffmpeg does. Split:
--   main: libxeveb.so.0 and xeveb_app
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "xeve",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MPEG-5 EVC (Essential Video Coding) encoder, Baseline profile",
	website = "https://github.com/mpeg5/xeve",
	git = "https://github.com/mpeg5/xeve",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Samsung Electronics and the XEVE contributors",
		website = "https://github.com/mpeg5/xeve",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "xeveb_app" },
		dev = {},
	},
	sub_provides = {
		main = { "libxeveb.so" },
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
			libs = { "libxeveb.so.0" },
			hints = { dnf = "xeve-libs" },
		},
	},
	tags = { "c", "library", "video", "codec", "evc" },
	sources = {
		{
			url = "https://src.fedoraproject.org/repo/pkgs/xeve/xeve-free-"
				.. version
				.. ".tar.gz/sha512/"
				.. sha512
				.. "/xeve-free-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/xeve-fix-build-i386.patch" },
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
					"zoi:@core/xeve",
				},
			},
		},
	},
	test = {
		required = {
			-- decodes the test stream
			"zoi:@core/xevd",
			-- writes the test frames
			"zoi:@core/python",
		},
	},
})

local src = "xeve-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../xeve-fix-build-i386.patch
			sed -i 's/ -Werror / /' CMakeLists.txt
			# no git checkout: upstream's CMake reads the version from here
			echo "v$VER" > version.txt
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	once.run("built", function()
		-- The kernels (SSE/AVX or NEON) follow CMAKE_SYSTEM_PROCESSOR.
		cmake.configure(src, "build", { "-DSET_PROF=BASE" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; not the
	-- static library (in /usr/lib/xeveb).
	cmake.install("build")
	files.remove({ "usr/lib/xeveb" })
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libxeveb.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libxeveb.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Five frames of a gradient (8-bit 4:2:0) encoded, and the stream
		-- decoded with core/xevd's decoder.
		main = [[
			test -e "$ROOT/usr/lib/libxeveb.so.0"
			w="$(mktemp -d "$PWD/xeve-test.XXXXXX")"
			python3 -c '
import sys
w, h = 64, 64
frame = bytes((x + y) % 256 for y in range(h) for x in range(w)) + bytes([128]) * (w * h // 2)
sys.stdout.buffer.write(frame * 5)
' > "$w/in.yuv"
			"$ROOT/usr/bin/xeveb_app" -i "$w/in.yuv" -w 64 -h 64 -z 25 -q 30 \
				--profile baseline -o "$w/out.evc"
			test -s "$w/out.evc"
			xevdb_app -i "$w/out.evc" -o "$w/dec.yuv"
			test -s "$w/dec.yuv"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/xeveb/xeve.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xeveb)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
