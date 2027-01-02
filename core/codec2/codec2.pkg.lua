local version = ZOI.VERSION or "2.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by hash. Upstream signs
-- nothing.
local sha512 =
	"32e1fede65c80836e173f42380b84941be46d31f9ed8007bd680f3c1243955bb72fc666f699c03e032c3407d7c0b5079654c418789e830c4075ae9e8ce975d78"

-- Codec 2, the low-bitrate speech codec of digital voice radio, and the
-- FreeDV data modes for HF radio (HF_DATA, which upstream asks distributions
-- to build), as Arch Linux builds it: CMake, no RPATH, the codec and modem
-- programs installed from the build tree, ch renamed c2ch. core/ffmpeg links
-- it (--enable-libcodec2), as Fedora's ffmpeg does. Upstream's tests of the
-- speech codec run; those of the data modes need Octave. Split:
--   main: libcodec2.so.2.0 and the programs (c2enc, c2dec, ofdm_mod, ...)
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "codec2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low-bitrate speech codec for digital voice radio, with FreeDV's HF data modes",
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
		main = { "c2enc", "c2dec", "c2sim", "c2ch", "freedv_data_raw_tx", "freedv_data_raw_rx" },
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
			libs = { "libcodec2.so.2.0" },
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
					"zoi:@core/ninja",
					-- upstream's tests
					"zoi:@core/python",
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
					"zoi:@core/codec2",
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
			"-DHF_DATA=ON",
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
			-regex '.*/(c2(demo|dec|enc|sim)|ch|(freedv|ldpc|ofdm)_.*)' \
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
		-- Upstream's tests of the speech codec, in a build of their own: with
		-- HF_DATA they need Octave. (Not its checks of the code's format, of
		-- the PDF manual and of an installed copy.) Then one second of 8 kHz
		-- noise through the 3200 and 1300 bit/s modes of the staged programs.
		main = [[
			cmake -S "$SRC" -B build-tests -G Ninja -DCMAKE_BUILD_TYPE=Release -DUNITTEST=ON
			cmake --build build-tests
			ctest --test-dir build-tests --output-on-failure -E 'clang_format|codec2_doc|test_install'
			export LD_LIBRARY_PATH="$PWD/build/src"
			test -e "$ROOT/usr/lib/libcodec2.so.2.0"
			w="$(mktemp -d "$PWD/codec2-test.XXXXXX")"
			head -c 16000 /dev/urandom > "$w/in.raw"
			for mode in 3200 1300; do
				"$ROOT/usr/bin/c2enc" "$mode" "$w/in.raw" "$w/$mode.c2"
				test -s "$w/$mode.c2"
				"$ROOT/usr/bin/c2dec" "$mode" "$w/$mode.c2" "$w/$mode.raw"
				test -s "$w/$mode.raw"
			done
			test -x "$ROOT/usr/bin/freedv_data_raw_tx"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/codec2/codec2.h"
			test -f "$ROOT/usr/include/codec2/freedv_api.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion codec2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
