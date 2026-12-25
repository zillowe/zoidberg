local version = ZOI.VERSION or "1.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.3.0 tag; the hash matches Fedora's sources
-- file (sha512; Arch Linux is still at 1.2.0). Upstream signs nothing.
local sha512 =
	"d95e8275491ffa7ba0b9b28565ecc90578d6412c21396ec60dc24bcb987e71aac53c95f59ee6e91ce084d90c04d8e941401bc54777c0e730a46bcc4e42ac5867"

-- Codec 2, the low-bitrate speech codec of digital voice radio, and the
-- FreeDV modems, built as Arch Linux builds it (CMake, no RPATH, the codec
-- and modem programs installed from the build tree, ch renamed c2ch) with
-- Fedora's LPCNet support (@core/lpcnetfreedv, FreeDV 2020). core/ffmpeg
-- links it (--enable-libcodec2), as Fedora's ffmpeg does. Upstream's unit
-- tests need Octave and stay off. Split:
--   main: libcodec2.so.1.3 and the programs (c2enc, c2dec, freedv_tx, ...)
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "codec2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low-bitrate speech codec and FreeDV modems for digital voice radio",
	website = "https://www.rowetel.com/codec2.html",
	git = "https://github.com/drowe67/codec2",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Rowe and the Codec 2 contributors",
		website = "https://www.rowetel.com/codec2.html",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "c2enc", "c2dec", "c2sim", "c2ch", "freedv_tx", "freedv_rx" },
		dev = {},
	},
	sub_provides = {
		main = { "libcodec2.so" },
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
			libs = { "libcodec2.so.1.3" },
			hints = { dnf = "codec2", pacman = "codec2", apt = "libcodec2-1.2" },
		},
	},
	tags = { "c", "library", "audio", "codec", "speech", "radio" },
	sources = {
		{
			url = "https://github.com/drowe67/codec2/archive/" .. version .. "/codec2-" .. version .. ".tar.gz",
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
					"zoi:@core/lpcnetfreedv:dev",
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
					"zoi:@core/lpcnetfreedv",
				},
			},
			dev = {
				required = {
					"zoi:@core/codec2",
					"zoi:@core/lpcnetfreedv:dev",
				},
			},
		},
	},
})

local src = "codec2-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_RPATH=YES",
			"-DLPCNET=ON",
			"-DUNITTEST=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Arch Linux's list of the programs to install from the build tree.
	sh.run([[
		find build -type f -regextype posix-extended \
			-regex '.*/(c2(demo|dec|enc|sim)|ch|freedv_(t|r)x|(cohpsk|fdmdv|fsk|ldpc|ofdm)_.*)' \
			-executable -exec install -D -m755 -t "$ROOT/usr/bin" {} +
		mv "$ROOT/usr/bin/ch" "$ROOT/usr/bin/c2ch"
	]])
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libcodec2.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libcodec2.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- One second of 8 kHz noise through the 3200 and 1300 bit/s modes,
		-- and the LPCNet modes are linked in.
		main = [[
			export LD_LIBRARY_PATH="$PWD/build/src"
			readelf -d "$ROOT/usr/lib/libcodec2.so.1.3" | grep -q 'NEEDED.*\[liblpcnetfreedv\.so'
			w="$(mktemp -d "$PWD/codec2-test.XXXXXX")"
			head -c 16000 /dev/urandom > "$w/in.raw"
			for mode in 3200 1300; do
				"$ROOT/usr/bin/c2enc" "$mode" "$w/in.raw" "$w/$mode.c2"
				test -s "$w/$mode.c2"
				"$ROOT/usr/bin/c2dec" "$mode" "$w/$mode.c2" "$w/$mode.raw"
				test -s "$w/$mode.raw"
			done
			# its usage lists the 2020 modes only when built with LPCNet
			{ "$ROOT/usr/bin/freedv_tx" 2>&1 || true; } | grep -q '|2020|2020B'
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/codec2/codec2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion codec2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
