local version = ZOI.VERSION or "0.164.3108"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- x264 has no releases: this is the snapshot Alpine Linux packages (API
-- 164, revision 3108), VideoLAN's GitLab archive of that commit. The hash
-- matches Alpine Linux's APKBUILD (sha512).
local commit = "31e19f92f00c7003fa115047ce50978bc98c3a0d"
local sha512 =
	"707ff486677a1b5502d6d8faa588e7a03b0dee45491c5cba89341be4be23d3f2e48272c3b11d54cfc7be1b8bf4a3dfc3c3bb6d9643a6b5a2ed77539c85ecf294"

-- As Arch Linux builds it: shared library, PIC, LTO, the x264 program and
-- its bash completion, without AviSynth input. Arch Linux follows the
-- stable branch's head (API 165); the snapshot here is the newest one with
-- a published hash. MP4 output goes through L-SMASH (main/l-smash, as
-- Arch Linux), besides raw H.264, FLV and Matroska. Alpine Linux's patch
-- (patches/) gives version.sh the revision without a git tree.
-- core/ffmpeg links it (--enable-libx264).

metadata({
	name = "x264",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "H.264/AVC video encoder",
	website = "https://www.videolan.org/developers/x264.html",
	git = "https://code.videolan.org/videolan/x264.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the x264 authors",
		website = "https://www.videolan.org/developers/x264.html",
	},
	-- main: libx264.so.164 and the x264 program
	-- dev: the headers, libx264.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "x264" },
		dev = {},
	},
	sub_provides = {
		main = { "libx264.so" },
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
			commands = { "x264" },
			hints = { pacman = "x264", apt = "x264" },
		},
	},
	tags = { "c", "library", "cli", "video", "codec", "h264" },
	sources = {
		{
			url = "https://code.videolan.org/videolan/x264/-/archive/" .. commit .. "/x264-" .. commit .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/l-smash:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/l-smash",
				},
			},
			dev = {
				required = {
					"zoi:@core/x264",
				},
			},
		},
	},
})

local src = "x264-" .. commit

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export pkgver="$VER"
			./configure --prefix=/usr --enable-shared --enable-pic --enable-lto --disable-avs
			make -j"$(nproc)"
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (Arch Linux's install targets), then each
	-- sub-package keeps its files.
	sh.run(
		[[make -C "$SRC" DESTDIR="$ROOT" BASHCOMPLETIONSDIR=/usr/share/bash-completion/completions install-cli install-lib-shared install-bashcompletion]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep({ "usr/lib/libx264.so.*", "usr/bin", "usr/share/bash-completion" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libx264.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged x264 reports its revision and encodes two grey 64x64
		-- frames to an H.264 stream.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/x264" --version | grep -qF "r${VER##*.}"
			w="$(mktemp -d "$PWD/x264-test.XXXXXX")"
			head -c 12288 /dev/zero | tr '\0' '\200' > "$w/in.yuv"
			"$ROOT/usr/bin/x264" --input-res 64x64 --frames 2 -o "$w/out.264" "$w/in.yuv"
			test -s "$w/out.264"
			# MP4 output through L-SMASH.
			"$ROOT/usr/bin/x264" --input-res 64x64 --frames 2 -o "$w/out.mp4" "$w/in.yuv"
			head -c 12 "$w/out.mp4" | grep -aq 'ftyp'
			readelf -d "$ROOT/usr/bin/x264" | grep -q 'NEEDED.*liblsmash'
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/x264.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" x264
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
