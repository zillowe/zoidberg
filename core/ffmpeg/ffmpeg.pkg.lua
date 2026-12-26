local version = ZOI.VERSION or "9.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (Gentoo checks the release's signature).
-- FFmpeg's release key is bound with SHA-1 self-signatures, which Zoi's
-- verifier refuses, so the pinned hash is the trust anchor.
local sha512 =
	"9f1578270ebe924fad8309d254b6adbef9a710d0d5a8a78628b94ef01ae0f8ce9286a780901d9aa37f663d26c685acffaa8f4c2d6ffce956a06b6a0928d2cf96"

-- The full desktop FFmpeg, configured as Arch Linux's ffmpeg (GPL version 3,
-- LTO, its Chromium patch in patches/), with every library it names that
-- core has. Nothing is detected by itself (--disable-autodetect): what Arch
-- Linux gets from autodetection (ALSA, sndio, Xlib/XCB, VA-API, VDPAU,
-- libdrm, Vulkan, NVDEC/NVENC/CUVID, V4L2 mem2mem, iconv, zlib, bzip2, xz)
-- is named too, so the build does not change with the build host.
--
-- ffplay is built and installed, as in Arch Linux (SDL2 through
-- core/sdl2-compat, which also backs the sdl2 output device). The frei0r,
-- AviSynth+ and VapourSynth hosts load core/frei0r-plugins,
-- libavisynth.so and libvapoursynth-script.so at run time, so those
-- packages are optional (Arch Linux makes VapourSynth required; nothing
-- links it).
--
-- The SVG decoder links @main/librsvg (and through it @main/cairo), as in
-- Arch Linux.
--
-- AMF (AMD's hardware encoders and scaler) builds against the MIT headers
-- of @core/amf-headers, as in Arch Linux. It loads AMD's runtime
-- (libamfrt64.so.1, the proprietary @extra/amf-amdgpu-pro) only when an AMF
-- encoder is opened, so that package is an optional dependency.
--
-- Build cycle: librsvg links @main/gdk-pixbuf2, which links @main/glycin,
-- whose HEIF loader links @main/libheif, which links this package. The
-- very first build breaks it on gdk-pixbuf2's side (see @main/glycin):
-- @main/gdk-pixbuf2's first build goes without glycin.
--
-- Build cycles with OpenAL and Chromaprint: @main/openal's alffplay
-- example and @main/chromaprint (its FFT and fpcalc) link this package,
-- and the OpenAL capture device and the chromaprint muxer link them. The
-- very first build breaks both on this side: build ffmpeg with
-- first_build = true (below: --disable-openal and --disable-chromaprint,
-- without @main/openal and @main/chromaprint in its dependencies), then
-- openal and chromaprint, then this recipe with first_build = false.
--
-- From Fedora's list (its ffmpeg-free), the libraries it adds that are
-- packaged here: ARIB captions (@main/aribb24, core/libaribcaption),
-- Codec 2, iLBC, Kernel Labs' VANC (core/libklvanc), APV encoding
-- (core/openapv), VisualOn's AMR-WB encoder and MPEG-5 EVC in its
-- Baseline profile (core/xevd, core/xeve: --enable-libxevdb and
-- --enable-libxeveb, as Fedora, not the Main profile's patented tools),
-- and from main: libcaca output, audio CD input (libcdio-paranoia), game
-- music (libgme), LC3, SOFA HRTFs (libmysofa, the sofalizer filter),
-- OpenH264, QR codes (qrencode), TwoLAME MP2 encoding, teletext (zvbi),
-- LV2 plugins (lilv), IIDC cameras (libdc1394), librtmp, speech
-- synthesis (@main/flite with all its voices, the flite filter), OpenAL
-- capture and Chromaprint fingerprints (both build cycles, above).
--
-- OpenGL output is not in Arch Linux's list either. The HTML manual stays
-- off (the man pages are built); Arch Linux's tools/qt-faststart is
-- installed.
--
-- core/alsa/plugins links it (the a52 and lavrate plugins), which is why
-- FFmpeg and all its libraries are in core. Split as Rocky Linux's
-- ffmpeg-free packages: the tools, the libraries and dev.

-- First build: while true, the build goes without @main/openal and
-- @main/chromaprint (no OpenAL capture device and no chromaprint muxer,
-- --disable-openal --disable-chromaprint; see the build cycles above).
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "ffmpeg",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "Audio and video converter, player and streaming libraries",
	website = "https://ffmpeg.org/",
	git = "https://git.ffmpeg.org/ffmpeg.git",
	-- As Arch Linux (--enable-gpl --enable-version3).
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FFmpeg developers",
		website = "https://ffmpeg.org/",
	},
	-- main: ffmpeg, ffplay, ffprobe and qt-faststart, their manual pages,
	-- presets and the API examples
	-- libs: libavcodec, libavdevice, libavfilter, libavformat, libavutil,
	-- libswresample and libswscale
	-- dev: the headers, .so links, pkg-config files and API manual pages
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ffmpeg", "ffplay", "ffprobe", "qt-faststart" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = {
			"libavcodec.so",
			"libavdevice.so",
			"libavfilter.so",
			"libavformat.so",
			"libavutil.so",
			"libswresample.so",
			"libswscale.so",
		},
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
		libs = {
			libs = { "libavcodec.so.63", "libavformat.so.63", "libavutil.so.61" },
			hints = { dnf = "ffmpeg-free", pacman = "ffmpeg", apt = "ffmpeg" },
		},
		main = {
			commands = { "ffmpeg", "ffprobe" },
			hints = { dnf = "ffmpeg-free", pacman = "ffmpeg", apt = "ffmpeg" },
		},
	},
	tags = {
		"c",
		"library",
		"cli",
		"audio",
		"video",
		"multimedia",
	},
	sources = {
		{
			url = "https://ffmpeg.org/releases/ffmpeg-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					-- headers only: AMD's AMF runtime is loaded at run time
					"zoi:@core/amf-headers",
					"zoi:@core/aom:dev",
					-- headers only: libavisynth.so is loaded at run time
					"zoi:@core/avisynthplus:dev",
					"zoi:@core/bzip2",
					"zoi:@core/codec2:dev",
					"zoi:@core/dav1d:dev",
					"zoi:@core/ffnvcodec-headers",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					-- frei0r.h only: the plugins are loaded at run time
					"zoi:@core/frei0r-plugins:dev",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/gsm:dev",
					"zoi:@core/harfbuzz",
					"zoi:@core/ilbc:dev",
					"zoi:@core/jack2:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libaribcaption:dev",
					"zoi:@core/libass:dev",
					"zoi:@core/libavc1394:dev",
					"zoi:@core/libbluray:dev",
					"zoi:@core/libbs2b:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav:dev",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libiec61883:dev",
					"zoi:@core/libklvanc:dev",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libmodplug:dev",
					"zoi:@core/libopenmpt:dev",
					"zoi:@core/libplacebo:dev",
					"zoi:@core/libraw1394:dev",
					"zoi:@core/librist:dev",
					"zoi:@core/libsoxr:dev",
					"zoi:@core/libssh",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libva",
					"zoi:@core/libvdpau",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/libvpl:dev",
					"zoi:@core/libvpx:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxml2",
					-- --enable-cuda-llvm compiles the CUDA filters with Clang
					"zoi:@core/llvm:clang",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/ocl-icd:dev",
					"zoi:@core/opencl-headers",
					"zoi:@core/openapv:dev",
					"zoi:@core/opencore-amr:dev",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/opus:dev",
					-- the manual pages (pod2man)
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/qrencode",
					"zoi:@core/rav1e:dev",
					"zoi:@core/rubberband:dev",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/snappy:dev",
					"zoi:@core/sndio:dev",
					"zoi:@core/speex:dev",
					"zoi:@core/srt:dev",
					"zoi:@core/svt-av1:dev",
					"zoi:@core/twolame:dev",
					"zoi:@core/v4l-utils:dev",
					-- headers only: libvapoursynth-script.so is loaded at
					-- run time
					"zoi:@core/vapoursynth",
					"zoi:@core/vid.stab:dev",
					"zoi:@core/vmaf:dev",
					"zoi:@core/vo-amrwbenc:dev",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/x264:dev",
					"zoi:@core/x265:dev",
					"zoi:@core/xevd:dev",
					"zoi:@core/xeve:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/xvidcore:dev",
					"zoi:@core/xz",
					"zoi:@core/zeromq",
					-- libzmq.pc requires it.
					"zoi:@main/openpgm:dev",
					"zoi:@core/zimg:dev",
					"zoi:@core/zlib",
					"zoi:@main/aribb24:dev",
					-- the SVG decoder (see the build cycle at the top)
					"zoi:@main/cairo:dev",
					"zoi:@main/flite:dev",
					"zoi:@main/libcaca:dev",
					"zoi:@main/libcdio:dev",
					"zoi:@main/libcdio-paranoia:dev",
					"zoi:@main/libdc1394:dev",
					"zoi:@main/libgme:dev",
					"zoi:@main/liblc3:dev",
					"zoi:@main/libmysofa:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/lilv:dev",
					"zoi:@main/openh264:dev",
					"zoi:@main/rtmpdump:dev",
					"zoi:@main/zvbi:dev",
					-- the chromaprint muxer and the OpenAL capture device
					-- (see the build cycles at the top)
					full_build_only(
						"zoi:@main/chromaprint:dev",
						"zoi:@main/openal:dev"
					),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/glibc",
					-- ffplay
					"zoi:@core/sdl2-compat",
				},
			},
			libs = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/aom",
					"zoi:@core/bzip2",
					"zoi:@core/codec2",
					"zoi:@core/dav1d",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/gsm",
					"zoi:@core/harfbuzz",
					"zoi:@core/ilbc",
					"zoi:@core/jack2",
					"zoi:@core/lame:libs",
					"zoi:@core/lcms2",
					"zoi:@core/libaribcaption",
					"zoi:@core/libass",
					"zoi:@core/libavc1394",
					"zoi:@core/libbluray",
					"zoi:@core/libbs2b",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav",
					"zoi:@core/libdvdread",
					"zoi:@core/libiec61883",
					"zoi:@core/libjxl",
					"zoi:@core/libklvanc",
					"zoi:@core/libmodplug",
					"zoi:@core/libopenmpt",
					"zoi:@core/libplacebo",
					"zoi:@core/libraw1394",
					"zoi:@core/librist",
					"zoi:@core/libsoxr",
					"zoi:@core/libssh",
					"zoi:@core/libtheora",
					"zoi:@core/libva",
					"zoi:@core/libvdpau",
					"zoi:@core/libvorbis",
					"zoi:@core/libvpl",
					"zoi:@core/libvpx",
					"zoi:@core/libwebp",
					"zoi:@core/libxml2",
					"zoi:@core/ocl-icd",
					"zoi:@core/openapv",
					"zoi:@core/opencore-amr",
					"zoi:@core/openjpeg2",
					"zoi:@core/opus",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/qrencode",
					"zoi:@core/rav1e",
					"zoi:@core/rubberband",
					"zoi:@core/sdl2-compat",
					"zoi:@core/snappy",
					"zoi:@core/sndio",
					"zoi:@core/speex",
					"zoi:@core/srt",
					"zoi:@core/svt-av1",
					"zoi:@core/twolame",
					"zoi:@core/v4l-utils",
					"zoi:@core/vid.stab",
					"zoi:@core/vmaf",
					"zoi:@core/vo-amrwbenc",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/x264",
					"zoi:@core/x265",
					"zoi:@core/xevd",
					"zoi:@core/xeve",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxv",
					"zoi:@core/xvidcore",
					"zoi:@core/xz",
					"zoi:@core/zeromq",
					"zoi:@core/zimg",
					"zoi:@core/zlib",
					"zoi:@main/aribb24",
					"zoi:@main/cairo",
					"zoi:@main/flite",
					"zoi:@main/libcaca",
					"zoi:@main/libcdio",
					"zoi:@main/libcdio-paranoia",
					"zoi:@main/libdc1394",
					"zoi:@main/libgme",
					"zoi:@main/liblc3",
					"zoi:@main/libmysofa",
					"zoi:@main/librsvg",
					"zoi:@main/lilv",
					"zoi:@main/openh264",
					"zoi:@main/rtmpdump",
					"zoi:@main/zvbi",
					full_build_only("zoi:@main/chromaprint", "zoi:@main/openal"),
				},
				-- loaded at run time when a filter, encoder or demuxer
				-- needs them
				optional = {
					"zoi:@core/avisynthplus: AviSynth+ script input",
					"zoi:@core/frei0r-plugins: the frei0r video effects",
					"zoi:@core/vapoursynth: VapourSynth script input",
					"zoi:@extra/amf-amdgpu-pro: AMD AMF hardware encoding (h264_amf, hevc_amf, av1_amf)",
				},
			},
			dev = {
				required = {
					"zoi:@core/ffmpeg:libs",
				},
			},
		},
	},
	test = {
		required = {
			-- the frei0r filter check
			"zoi:@core/frei0r-plugins",
		},
	},
})

local src = "ffmpeg-" .. version

-- Arch Linux's configure options, then what Arch Linux gets from
-- autodetection.
local configure_flags = {
	"--prefix=/usr",
	"--disable-debug",
	"--disable-static",
	"--disable-stripping",
	"--enable-shared",
	"--enable-gpl",
	"--enable-version3",
	"--enable-lto",
	"--disable-autodetect",
	"--disable-htmlpages",
	-- Arch Linux's list
	"--enable-amf",
	"--enable-avisynth",
	"--enable-cuda-llvm",
	"--enable-fontconfig",
	"--enable-frei0r",
	"--enable-gmp",
	"--enable-gnutls",
	"--enable-ladspa",
	"--enable-lcms2",
	"--enable-libaom",
	"--enable-libass",
	"--enable-libbluray",
	"--enable-libbs2b",
	"--enable-libdav1d",
	"--enable-libdrm",
	"--enable-libdvdnav",
	"--enable-libdvdread",
	"--enable-libfreetype",
	"--enable-libfribidi",
	"--enable-libgsm",
	"--enable-libharfbuzz",
	"--enable-libiec61883",
	"--enable-libjack",
	"--enable-libjxl",
	"--enable-libmodplug",
	"--enable-libmp3lame",
	"--enable-libopencore_amrnb",
	"--enable-libopencore_amrwb",
	"--enable-libopenjpeg",
	"--enable-libopenmpt",
	"--enable-libopus",
	"--enable-libplacebo",
	"--enable-libpulse",
	"--enable-librav1e",
	"--enable-librist",
	"--enable-librsvg",
	"--enable-librubberband",
	"--enable-libsnappy",
	"--enable-libsoxr",
	"--enable-libspeex",
	"--enable-libsrt",
	"--enable-libssh",
	"--enable-libsvtav1",
	"--enable-libtheora",
	"--enable-libv4l2",
	"--enable-libvidstab",
	"--enable-libvmaf",
	"--enable-libvorbis",
	"--enable-libvpl",
	"--enable-libvpx",
	"--enable-libwebp",
	"--enable-libx264",
	"--enable-libx265",
	"--enable-libxcb",
	"--enable-libxml2",
	"--enable-libxvid",
	"--enable-libzimg",
	"--enable-libzmq",
	"--enable-nvdec",
	"--enable-nvenc",
	"--enable-opencl",
	"--enable-vapoursynth",
	"--enable-vulkan",
	"--disable-decoder=magicyuv",
	-- from Fedora's list
	"--enable-libaribb24",
	"--enable-libaribcaption",
	"--enable-libcodec2",
	"--enable-libilbc",
	"--enable-libklvanc",
	"--enable-liboapv",
	"--enable-libvo-amrwbenc",
	"--enable-libxevdb",
	"--enable-libxeveb",
	"--enable-libcaca",
	"--enable-libcdio",
	"--enable-libdc1394",
	"--enable-libgme",
	"--enable-liblc3",
	"--enable-libmysofa",
	"--enable-libopenh264",
	"--enable-libqrencode",
	"--enable-librtmp",
	"--enable-libtwolame",
	"--enable-libzvbi",
	"--enable-lv2",
	"--enable-libflite",
	first_build and "--disable-openal" or "--enable-openal",
	first_build and "--disable-chromaprint" or "--enable-chromaprint",
	-- what Arch Linux's build autodetects
	"--enable-alsa",
	"--enable-bzlib",
	"--enable-cuvid",
	"--enable-ffnvcodec",
	"--enable-iconv",
	"--enable-libxcb-shape",
	"--enable-libxcb-shm",
	"--enable-libxcb-xfixes",
	"--enable-lzma",
	"--enable-pthreads",
	"--enable-sdl2",
	"--enable-sndio",
	"--enable-v4l2-m2m",
	"--enable-vaapi",
	"--enable-vdpau",
	"--enable-xlib",
	"--enable-zlib",
}

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patch: an accessor Chromium uses.
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- configure leaves the manual pages out when it does not find
		-- pod2man, which is in Perl's script directory.
		sh.run(
			[[
			export PATH="$PATH:/usr/bin/core_perl"
			cd "$SRC"
			./configure ]] .. sh.words(configure_flags) .. [[

			make -j"$(nproc)"
			make tools/qt-faststart
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them); no libtool archives.
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install install-man
		install -D -m755 "$SRC/tools/qt-faststart" "$ROOT/usr/bin/qt-faststart"
	]],
		{ SRC = src }
	)
	if sub == "libs" then
		files.keep({ "usr/lib/lib*.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/share/man/man3" })
	elseif sub == "main" then
		files.remove({ "usr/lib/lib*.so.*", "usr/include", "usr/lib/pkgconfig", "usr/lib/lib*.so", "usr/share/man/man3" })
	end

	zlicense(src .. "/COPYING.GPLv3")
	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's SIMD checks (no samples needed), once.
	if sub == "libs" then
		sh.run([[make -C "$SRC" fate-checkasm]], { SRC = src })
	end
	local checks = {
		-- The external libraries are linked (Vulkan and the NVIDIA and
		-- OpenCL drivers are loaded at run time instead).
		libs = [[
			for lib in libaom libdav1d libx264 libx265 libvpx libSvtAv1Enc librav1e libjxl libopus \
				libvorbisenc libmp3lame libva libvdpau libplacebo libass libzimg libsoxr libsrt \
				librist libdvdnav libv4l2 libpulse libxcb libvpl libbluray libSDL2-2.0 librsvg-2 \
				libaribb24 libaribcaption libcodec2 libilbc libklvanc liboapv libvo-amrwbenc \
				libxevdb libxeveb libcaca libcdio_paranoia libdc1394 libgme liblc3 libmysofa \
				libopenh264 libqrencode librtmp libtwolame libzvbi liblilv-0 libflite; do
				readelf -d "$ROOT"/usr/lib/lib*.so.* | grep -q "NEEDED.*\[$lib\.so" \
					|| { echo "not linked: $lib" >&2; exit 1; }
			done
			if [ "$FIRST_BUILD" = 0 ]; then
				for lib in libopenal libchromaprint; do
					readelf -d "$ROOT"/usr/lib/lib*.so.* | grep -q "NEEDED.*\[$lib\.so" \
						|| { echo "not linked: $lib" >&2; exit 1; }
				done
			fi
		]],
		main = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/libavcodec:$PWD/$SRC/libavdevice:$PWD/$SRC/libavfilter:$PWD/$SRC/libavformat:$PWD/$SRC/libavutil:$PWD/$SRC/libswresample:$PWD/$SRC/libswscale"
			ff="$ROOT/usr/bin/ffmpeg"
			"$ff" -hide_banner -version | grep -F "$VER"
			# The built-in AC-3 encoder (alsa-plugins' a52) and resampler work.
			"$ff" -hide_banner -f lavfi -i sine=duration=1 -ar 48000 -c:a ac3 -f null -
			# One encode per external video and audio encoder, and the dav1d
			# decoder on the AV1 output.
			w="$(mktemp -d "$PWD/ffmpeg-test.XXXXXX")"
			src_v="testsrc=size=128x128:rate=5:duration=1"
			for enc in libx264 libx265 libvpx-vp9 libsvtav1 librav1e libaom-av1 libtheora libxvid; do
				"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -pix_fmt yuv420p -c:v "$enc" -f matroska "$w/$enc.mkv"
				test -s "$w/$enc.mkv"
			done
			"$ff" -hide_banner -loglevel error -c:v libdav1d -i "$w/libaom-av1.mkv" -f null -
			# APV and EVC (Baseline) encode to their raw formats, and EVC
			# decodes with XEVD. No B-frames: with them FFmpeg's wrapper of
			# XEVE writes nothing for so few frames.
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -pix_fmt yuv422p10le -c:v liboapv -f apv "$w/out.apv"
			test -s "$w/out.apv"
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -pix_fmt yuv420p -c:v libxeve -bf 0 -f evc "$w/out.evc"
			test -s "$w/out.evc"
			"$ff" -hide_banner -loglevel error -c:v libxevd -i "$w/out.evc" -f null -
			"$ff" -hide_banner -decoders | grep -q ' libaribcaption '
			"$ff" -hide_banner -decoders | grep -q ' libaribb24 '
			for enc in libopus:48000 libvorbis:48000 libmp3lame:44100 libspeex:16000; do
				"$ff" -hide_banner -loglevel error -f lavfi -i sine=duration=1 -ar "${enc#*:}" -c:a "${enc%%:*}" -f matroska "$w/${enc%%:*}.mka"
				test -s "$w/${enc%%:*}.mka"
			done
			# The speech encoders from Fedora's list, and Codec 2 and iLBC
			# decode their own output.
			# (each to its own raw format).
			for enc in libcodec2:8000:codec2 libilbc:8000:ilbc libvo_amrwbenc:16000:amr; do
				set -- $(echo "$enc" | tr : ' ')
				"$ff" -hide_banner -loglevel error -f lavfi -i sine=duration=1 -ar "$2" -c:a "$1" -f "$3" "$w/$1.$3"
				test -s "$w/$1.$3"
			done
			"$ff" -hide_banner -loglevel error -c:a libcodec2 -i "$w/libcodec2.codec2" -f null -
			"$ff" -hide_banner -loglevel error -c:a libilbc -i "$w/libilbc.ilbc" -f null -
			# LC3, TwoLAME and OpenH264 encode (OpenH264 also decodes); the
			# other libraries' components are registered.
			"$ff" -hide_banner -loglevel error -f lavfi -i sine=duration=1 -ar 48000 -c:a liblc3 -f lc3 "$w/out.lc3"
			"$ff" -hide_banner -loglevel error -c:a liblc3 -i "$w/out.lc3" -f null -
			"$ff" -hide_banner -loglevel error -f lavfi -i sine=duration=1 -ar 48000 -c:a libtwolame -f mp2 "$w/out.mp2"
			test -s "$w/out.mp2"
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -pix_fmt yuv420p -c:v libopenh264 -f h264 "$w/out.h264"
			"$ff" -hide_banner -loglevel error -c:v libopenh264 -i "$w/out.h264" -f null -
			"$ff" -hide_banner -loglevel error -f lavfi -i "qrencodesrc=text=Zoi" -frames:v 1 -f null -
			"$ff" -hide_banner -filters | grep -q ' sofalizer '
			"$ff" -hide_banner -filters | grep -q ' lv2 '
			"$ff" -hide_banner -decoders | grep -q ' libzvbi_teletextdec '
			"$ff" -hide_banner -demuxers | grep -q ' libgme '
			"$ff" -hide_banner -devices | grep -q ' caca '
			"$ff" -hide_banner -devices | grep -q ' libcdio '
			"$ff" -hide_banner -devices | grep -q ' libdc1394 '
			if [ "$FIRST_BUILD" = 0 ]; then
				"$ff" -hide_banner -devices | grep -q ' openal '
			fi
			# Flite speaks through the flite filter source, and the
			# chromaprint muxer fingerprints a tone.
			"$ff" -hide_banner -loglevel error -f lavfi -i "flite=text=Zoi speaks:voice=slt" -f null -
			if [ "$FIRST_BUILD" = 0 ]; then
				"$ff" -hide_banner -loglevel error -f lavfi -i sine=duration=5 -ar 44100 -f chromaprint -fp_format base64 "$w/fp.txt"
				test -s "$w/fp.txt"
			fi
			"$ff" -hide_banner -protocols | grep -qx '  *rtmpe'
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -frames:v 1 -c:v libjxl "$w/frame.jxl"
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -frames:v 1 -c:v libwebp "$w/frame.webp"
			# librsvg decodes an SVG image.
			"$ff" -hide_banner -decoders | grep -q ' librsvg '
			printf '%s\n' '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><rect width="16" height="16" fill="red"/></svg>' > "$w/red.svg"
			"$ff" -hide_banner -loglevel error -c:v librsvg -i "$w/red.svg" -frames:v 1 -f null -
			"$ff" -hide_banner -filters | grep -q ' libplacebo '
			"$ff" -hide_banner -filters | grep -q ' zscale '
			"$ff" -hide_banner -devices | grep -q 'v4l2'
			# The hosts that load their libraries at run time are built in,
			# and the frei0r host runs a plugin from core/frei0r-plugins.
			"$ff" -hide_banner -protocols | grep -qx '  *bluray'
			"$ff" -hide_banner -demuxers | grep -q ' avisynth '
			"$ff" -hide_banner -demuxers | grep -q ' vapoursynth '
			# AMF's encoders are built in (they need AMD's runtime to run).
			"$ff" -hide_banner -encoders | grep -q ' h264_amf '
			"$ff" -hide_banner -encoders | grep -q ' hevc_amf '
			"$ff" -hide_banner -filters | grep -q ' frei0r '
			"$ff" -hide_banner -loglevel error -f lavfi -i "$src_v" -vf frei0r=filter_name=brightness:filter_params=0.6 -f null -
			rm -rf "$w"
			"$ROOT/usr/bin/qt-faststart" 2>&1 | grep -qi 'usage'
			"$ROOT/usr/bin/ffplay" -hide_banner -version | grep -F "$VER"
			readelf -d "$ROOT/usr/bin/ffplay" | grep -q 'NEEDED.*\[libSDL2-2\.0\.so'
			test -f "$ROOT/usr/share/man/man1/ffplay.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libavcodec/avcodec.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libavcodec libavformat libswresample
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			SRC = src,
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
