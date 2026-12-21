local version = ZOI.VERSION or "1.5.5"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature. Arch Linux has 1.5.7 from git,
-- with no published tarball hash.
local sha512 =
	"afb35de76be5c1b8558b3956586b8b7b044aa7709d7ce1b99b6b55e54f72c604eea50ae44962985c68ef681a69accb0a2a7f6a8678b8165e2aeee93632a0ff2f"

-- As Arch Linux builds it (CMake, OpenSSL encryption, shared only, the
-- test programs Arch Linux's check() runs), split:
--   main:  libsrt.so.1.5
--   dev:   the headers, libsrt.so and the pkg-config files
--   tools: srt-live-transmit, srt-file-transmit, srt-tunnel, srt-ffplay
-- core/ffmpeg links it (--enable-libsrt).

metadata({
	name = "srt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Secure Reliable Transport, a low-latency video streaming protocol",
	website = "https://www.srtalliance.org/",
	git = "https://github.com/Haivision/srt",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Haivision Systems and the SRT contributors",
		website = "https://github.com/Haivision/srt",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "srt-ffplay", "srt-file-transmit", "srt-live-transmit", "srt-tunnel" },
	},
	sub_provides = {
		main = { "libsrt.so" },
		dev = {},
		tools = {},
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
			libs = { "libsrt.so.1.5" },
			hints = { dnf = "srt-libs", pacman = "srt", apt = "libsrt1.5-openssl" },
		},
		tools = {
			commands = { "srt-live-transmit" },
			hints = { dnf = "srt", pacman = "srt", apt = "srt-tools" },
		},
	},
	tags = { "c++", "library", "cli", "network", "streaming", "video" },
	sources = {
		{
			url = "https://github.com/Haivision/srt/archive/v" .. version .. ".tar.gz",
			name = "srt-" .. version .. ".tar.gz",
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
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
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
					"zoi:@core/openssl",
				},
			},
			dev = {
				required = {
					"zoi:@core/openssl",
					"zoi:@core/srt",
				},
			},
			tools = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/srt",
				},
			},
		},
	},
})

local src = "srt-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DENABLE_STATIC=OFF -DENABLE_TESTING=ON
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
		files.keep({ "usr/lib/libsrt.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libsrt.so", "usr/lib/pkgconfig" })
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test programs (as Arch Linux's check()), then the
		-- staged library's OpenSSL linkage.
		main = [[
			cd build
			./uriparser-test
			./utility-test
			readelf -d "$ROOT"/usr/lib/libsrt.so.1.* | grep -q 'libcrypto'
		]],
		dev = [[
			test -f "$ROOT/usr/include/srt/srt.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion srt)" = "$VER"
		]],
		tools = [[
			LD_LIBRARY_PATH="$PWD/build" "$ROOT/usr/bin/srt-live-transmit" -version 2>&1 | grep -qF "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
