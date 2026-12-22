local version = ZOI.VERSION or "14.9.0.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of commit 85cc370, the sox_ng-14.9.0.1 tag; the hash
-- matches Fedora's sources file (sha512; Arch Linux builds 14.8.0.1 from
-- git, whose checksum is not a tarball's). Upstream signs nothing. A new
-- version needs its tag's commit here too.
local commit = "85cc370cd163c475171e6bb926777f1f83e2dcf5"
local sha512 =
	"376b09bb3d3a47c2b07f2519ce0eb857ec31c84799a640712e36b54adeb8ec453e9687e350e9929a7f5f95fffd8b4f3392c833b213c54aa7f950a1de3b413132"

-- SoX, the Swiss Army knife of sound processing, from SoX_ng (the
-- maintained fork that Arch Linux and Fedora ship as sox), configured as
-- Arch Linux does (--enable-replace: the classic sox, soxi, play and rec
-- names, libsox and sox.h beside the _ng ones; ffmpeg, from core/ffmpeg,
-- decodes formats SoX cannot), with Fedora's choices on top: the optional
-- formats built as plugins loaded at run time (--with-dyn-default), Opus
-- writing through @main/libopusenc and the system libebur128 instead of
-- the bundled copy (Fedora's configure workaround). Formats and devices:
-- ALSA, PulseAudio, libao, sndio, OSS, FLAC, Ogg Vorbis, Opus, WavPack,
-- libsndfile's, MP3 (libmad and LAME, loaded at run time; TwoLAME for MP2),
-- AMR-NB/WB (core/opencore-amr), GSM and LPC-10, with libmagic, PNG
-- spectrograms, FFTW, SpeexDSP, LADSPA, Dolby B and MP3 files' ID3 tags
-- (@main/libid3tag, as Arch Linux). @main/mlt's sox module links it. Upstream's tests run in test(). Split:
--   main: sox, soxi, play, rec (and their _ng names), libsox_ng.so.5,
--         the format plugins and the manual pages
--   dev:  sox.h, sox_ng.h, the .so links and the pkg-config file

metadata({
	name = "sox",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Swiss Army knife of sound processing tools (SoX_ng)",
	website = "https://codeberg.org/sox_ng/sox_ng",
	git = "https://codeberg.org/sox_ng/sox_ng",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Bagwell, Lance Norskog, Martin Guy and the SoX and SoX_ng contributors",
		website = "https://codeberg.org/sox_ng/sox_ng",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "play", "play_ng", "rec", "rec_ng", "sox", "sox_ng", "soxi", "soxi_ng" },
		dev = {},
	},
	sub_provides = {
		main = { "libsox_ng.so" },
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
			libs = { "libsox_ng.so.5" },
			hints = { dnf = "sox", pacman = "sox", apt = "sox" },
		},
	},
	tags = { "c", "cli", "audio", "converter", "effects" },
	sources = {
		{
			url = "https://codeberg.org/sox_ng/sox_ng/archive/" .. commit .. ".tar.gz",
			name = "sox_ng-" .. version .. ".tar.gz",
			sha512 = sha512,
			-- Codeberg names the top directory after the repository
			extract = "sox-src",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/fftw:dev",
					"zoi:@core/file",
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/gsm:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libtool",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/opencore-amr:dev",
					"zoi:@core/opus:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sndio:dev",
					"zoi:@core/speexdsp:dev",
					"zoi:@core/twolame:dev",
					"zoi:@core/zlib",
					"zoi:@main/libao:dev",
					"zoi:@main/libebur128:dev",
					"zoi:@main/libid3tag:dev",
					"zoi:@main/libmad:dev",
					"zoi:@main/libopusenc:dev",
					"zoi:@main/opusfile:dev",
					"zoi:@main/wavpack:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/fftw:libs",
					"zoi:@core/file",
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
					"zoi:@core/gsm",
					"zoi:@core/libogg",
					"zoi:@core/libpng",
					"zoi:@core/libsndfile",
					"zoi:@core/libtool",
					"zoi:@core/libvorbis",
					"zoi:@core/opencore-amr",
					"zoi:@core/opus",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sndio",
					"zoi:@core/speexdsp",
					"zoi:@core/twolame",
					"zoi:@core/zlib",
					"zoi:@main/libao",
					"zoi:@main/libebur128",
					"zoi:@main/libid3tag",
					"zoi:@main/libopusenc",
					"zoi:@main/opusfile",
					"zoi:@main/wavpack",
				},
				-- loaded at run time when needed
				optional = {
					"zoi:@core/ffmpeg: decoding formats SoX has no handler for",
					"zoi:@core/lame:libs: MP3 encoding",
					"zoi:@main/libmad: MP3 decoding",
				},
			},
			dev = {
				required = {
					"zoi:@main/sox",
				},
			},
		},
	},
	test = {
		required = {
			-- upstream's tests compute with bc
			"zoi:@core/bc",
		},
	},
})

local src = "sox_ng-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			mv sox-src/*/ "$SRC"
			rmdir sox-src
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			# Fedora's workaround: configure misspells the variable that
			# selects the system libebur128.
			export found_libebur128=yes
			./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
				--disable-static --enable-replace --with-dyn-default \
				--with-distro=Zoidberg --with-ffmpeg --with-id3tag
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libsox.so", "usr/lib/libsox_ng.so", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libsox.so", "usr/lib/libsox_ng.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite (formats, effects, conversions).
		sh.run(
			[[
			export LD_LIBRARY_PATH="$PWD/$SRC/src/.libs"
			make -C "$SRC" check
		]],
			{ SRC = src }
		)
		-- The installed sox with its plugins: a tone through FLAC, Ogg
		-- Vorbis, Opus and WavPack. (sox reads its plugins from the first
		-- LD_LIBRARY_PATH entry when that is a .libs directory, as in its
		-- build tree.)
		sh.run([[
			w="$(mktemp -d "$PWD/sox-test.XXXXXX")"
			ln -s "$ROOT/usr/lib/sox_ng" "$w/.libs"
			export LD_LIBRARY_PATH="$w/.libs:$ROOT/usr/lib"
			"$ROOT/usr/bin/sox" -n -r 48000 -c 2 "$w/tone.wav" synth 1 sine 440
			for ext in flac ogg opus wv; do
				"$ROOT/usr/bin/sox" "$w/tone.wav" "$w/tone.$ext"
				"$ROOT/usr/bin/soxi" -D "$w/tone.$ext" | grep -q '^1\.0'
			done
			"$ROOT/usr/bin/sox" -h | grep -q 'AUDIO FILE FORMATS:.* opus'
			rm -rf "$w"
		]])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/sox.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sox
		]])
	end
	return true
end
