local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"65781e95f54e2e4e5989166d8484fbc1f415f63306fbfc4a73fabbbb909a04376da6cc94e16ac976d9cb6ee16eb593fa22e00eba70acb3d316dcf96d113d1644"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's bad plugins, built from their own release tarball as Arch
-- Linux builds the gst-plugins-bad subproject, with the GPL plugins (DTS,
-- FAAD, mpeg2enc, mplex, resindvd, x265), VA-API, Vulkan (with Vulkan
-- Video), OpenGL, Wayland, KMS, V4L2 stateless codecs, WebRTC (libnice,
-- libsrtp, DTLS with OpenSSL, the bundled usrsctp), the WebRTC audio
-- processing, Bluetooth codecs (SBC, aptX, LDAC, LC3), AV1 (aom, SVT-AV1),
-- HEVC (libde265, x265), H.264 (OpenH264), AAC encoding (FAAC), JPEG 2000,
-- JPEG XS (SVT-JPEG-XS), AMR-WB encoding (VisualOn's, core/vo-amrwbenc;
-- off in Arch Linux, which does not package the library), OpenEXR, WebP, SRT, RIST, RTMP (librtmp), curl,
-- neon, DASH, HLS, Smooth Streaming, teletext (zvbi), LV2, LADSPA (with liblrdf), FluidSynth, WildMidi,
-- OpenAL, sndfile, SoundTouch, spandsp, chromaprint, zbar, zxing,
-- libmicrodns, libdc1394, AVTP, ass subtitles, bs2b, GSM, ModPlug, OpenMPT,
-- Musepack, Game Music Emu, the QR overlay, SVG (librsvg), colour
-- management (lcms2), the analytics and TTML overlays and NVIDIA's codecs
-- (loaded at run time), and the introspection data and translations.
-- Split as Arch Linux splits it, more simply:
--   libs: the libraries (codecparsers, mpegts, webrtc, play, va, vulkan,
--         ...), their typelibs, encoding profiles and gst-transcoder
--         [gst-plugins-bad-libs]
--   main: the plugins [gst-plugins-bad]
--   gtk:  the GTK 3 Wayland sink, libgstgtkwayland (in Arch Linux's
--         gst-plugin-gtk, with @main/gstreamer/gst-plugins-good:gtk's sink)
--   opencv: the OpenCV plugin (face detection, motion cells, background
--         segmentation, ...) and libgstopencv with its headers
--         [gst-plugin-opencv], on @main/opencv
--   onnx: the ONNX inference element (onnxinference), on @main/onnxruntime
--         [gst-plugin-onnx]
--   dev:  the headers, .so links, pkg-config files and GIR files
-- The only Qt plugin here, qt6d3d11, is for Windows (Direct3D 11).
-- SVT-JPEG-XS is on although Arch Linux turns it off (it does not package
-- the library; main/svt-jpeg-xs follows the AUR).
-- Left off, as Zoidberg lacks what they need: WPE
-- (wpewebkit), FDK AAC (whose licence Zoidberg does not
-- take), SVT-HEVC (archived upstream), TensorFlow Lite, the AMD HIP and Intel MSDK/QSV plugins
-- (Arch Linux ships them as their own packages, built from the same tree;
-- they can follow as gst-plugin-* recipes), and,
-- as in Arch Linux, AJA, AMF, Flite, Google Cloud Storage, IQA, iSAC,
-- LCEVC, MPEG-H, NVIDIA nvCOMP and DeepStream, OpenNI2, TinyALSA, the
-- VisualOn AAC encoder and the Windows, macOS and Android plugins.
-- Not built: the documentation (hotdoc). Upstream's unit tests run under
-- Xvfb, as Arch Linux's check() (with Arch's patch, patches/, that turns
-- off the ones it finds broken; the GstValidate ones need gst-devtools, not
-- packaged, and skip); test() also runs pipelines through the built
-- plugins.

metadata({
	name = "gst-plugins-bad",
	repo = "main/gstreamer",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "GStreamer bad plugins: elements that need more quality, testing or documentation",
	website = "https://gstreamer.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/gstreamer/gstreamer",
	-- The plugins are LGPL; the GPL ones link GPL libraries.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GStreamer developers",
		website = "https://gstreamer.freedesktop.org/",
	},
	sub_packages = { "main", "libs", "dev", "gtk", "opencv", "onnx" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		libs = { "gst-transcoder-1.0" },
		dev = {},
		gtk = {},
		opencv = {},
		onnx = {},
	},
	sub_provides = {
		main = {},
		libs = {
			"libgstcodecparsers-1.0.so",
			"libgstmpegts-1.0.so",
			"libgstplay-1.0.so",
			"libgstva-1.0.so",
			"libgstvulkan-1.0.so",
			"libgstwebrtc-1.0.so",
		},
		dev = {},
		gtk = {},
		opencv = { "libgstopencv-1.0.so" },
		onnx = {},
	},
	replaces = { "@main/gst-plugins-bad<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = {
				dnf = "gstreamer1-plugins-bad-free",
				pacman = "gst-plugins-bad",
				apt = "gstreamer1.0-plugins-bad",
			},
		},
		libs = {
			libs = { "libgstcodecparsers-1.0.so.0", "libgstwebrtc-1.0.so.0" },
			hints = {
				dnf = "gstreamer1-plugins-bad-free-libs",
				pacman = "gst-plugins-bad-libs",
				apt = "libgstreamer-plugins-bad1.0-0",
			},
		},
	},
	tags = {
		"c",
		"plugin",
		"library",
		"multimedia",
		"audio",
		"video",
		"gstreamer",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-plugins-bad/gst-plugins-bad-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/aom:dev",
					"zoi:@core/bluez:dev",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/glslang",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gsm:dev",
					"zoi:@core/json-glib:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libass:dev",
					"zoi:@core/libavtp:dev",
					"zoi:@core/libbs2b:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav:dev",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libgudev",
					"zoi:@core/libmodplug:dev",
					"zoi:@core/libopenmpt:dev",
					"zoi:@core/librist:dev",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libssh2",
					"zoi:@core/libusb",
					"zoi:@core/libva",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/nasm",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/qrencode",
					"zoi:@core/shaderc",
					"zoi:@core/srt:dev",
					"zoi:@core/svt-av1:dev",
					"zoi:@core/vmaf:dev",
					"zoi:@core/vo-amrwbenc:dev",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/x265:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/chromaprint:dev",
					"zoi:@main/faad2:dev",
					"zoi:@main/fluidsynth:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/opencv:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					-- opusenc, rtpbin, udpsink, splitmuxsink and nicesrc for the tests
					"zoi:@main/gstreamer/gst-plugins-base",
					"zoi:@main/gstreamer/gst-plugins-good",
					"zoi:@main/libnice:gst-plugin",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libdc1394:dev",
					"zoi:@main/libdca:dev",
					"zoi:@main/faac:dev",
					"zoi:@main/libde265:dev",
					"zoi:@main/libfreeaptx:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libgme:dev",
					"zoi:@main/liblc3:dev",
					"zoi:@main/libldac:dev",
					"zoi:@main/liblrdf:dev",
					"zoi:@main/libmicrodns:dev",
					"zoi:@main/libmpcdec:dev",
					"zoi:@main/libnice:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/libsrtp:dev",
					"zoi:@main/lilv:dev",
					"zoi:@main/lv2",
					"zoi:@main/mesa",
					"zoi:@main/mjpegtools:dev",
					"zoi:@main/neon:dev",
					"zoi:@main/openal:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/onnxruntime:dev",
					"zoi:@main/openh264:dev",
					"zoi:@main/orc:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/rtmpdump:dev",
					"zoi:@main/sbc:dev",
					"zoi:@main/soundtouch:dev",
					"zoi:@main/spandsp:dev",
					"zoi:@main/svt-jpeg-xs:dev",
					"zoi:@main/webrtc-audio-processing-1:dev",
					"zoi:@main/wildmidi:dev",
					"zoi:@main/zbar:dev",
					"zoi:@main/zvbi:dev",
					"zoi:@main/zxing-cpp:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				-- The libraries the plugins link (Zoi also finds these from the
				-- built plugins).
				required = {
					"zoi:@core/aom",
					"zoi:@core/bluez:libs",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gsm",
					"zoi:@core/json-glib",
					"zoi:@core/lcms2",
					"zoi:@core/libass",
					"zoi:@core/libavtp",
					"zoi:@core/libbs2b",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav",
					"zoi:@core/libdvdread",
					"zoi:@core/libgudev",
					"zoi:@core/libmodplug",
					"zoi:@core/libopenmpt",
					"zoi:@core/librist",
					"zoi:@core/libsndfile",
					"zoi:@core/libssh2",
					"zoi:@core/libusb",
					"zoi:@core/libva",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/libxml2",
					"zoi:@core/nettle",
					"zoi:@core/openjpeg2",
					"zoi:@core/openssl",
					"zoi:@core/opus",
					"zoi:@core/qrencode",
					"zoi:@core/srt",
					"zoi:@core/svt-av1",
					"zoi:@core/vmaf",
					"zoi:@core/vo-amrwbenc",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/x265",
					"zoi:@main/cairo",
					"zoi:@main/chromaprint",
					"zoi:@main/faad2",
					"zoi:@main/fluidsynth",
					"zoi:@main/gstreamer/gst-plugins-bad:libs",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libdc1394",
					"zoi:@main/libdca",
					"zoi:@main/faac",
					"zoi:@main/libde265",
					"zoi:@main/libfreeaptx",
					"zoi:@main/libglvnd",
					"zoi:@main/libgme",
					"zoi:@main/liblc3",
					"zoi:@main/libldac",
					"zoi:@main/liblrdf",
					"zoi:@main/libmicrodns",
					"zoi:@main/libmpcdec",
					"zoi:@main/libnice",
					"zoi:@main/librsvg",
					"zoi:@main/libsrtp",
					"zoi:@main/lilv",
					"zoi:@main/mesa",
					"zoi:@main/mjpegtools",
					"zoi:@main/neon",
					"zoi:@main/openal",
					"zoi:@main/openexr",
					"zoi:@main/openh264",
					"zoi:@main/orc",
					"zoi:@main/pango",
					"zoi:@main/rtmpdump",
					"zoi:@main/sbc",
					"zoi:@main/soundtouch",
					"zoi:@main/spandsp",
					"zoi:@main/svt-jpeg-xs",
					"zoi:@main/webrtc-audio-processing-1",
					"zoi:@main/wildmidi",
					"zoi:@main/zbar",
					"zoi:@main/zvbi",
					"zoi:@main/zxing-cpp",
				},
			},
			libs = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/libva",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libglvnd",
					"zoi:@main/libnice",
					"zoi:@main/orc",
				},
			},
			dev = {
				required = {
					"zoi:@main/gstreamer/gst-plugins-bad:libs",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
			gtk = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gstreamer/gst-plugins-bad:libs",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
				},
			},
			opencv = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/opencv",
				},
			},
			onnx = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-bad:libs",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/onnxruntime",
				},
			},
		},
	},
	test = {
		required = {
			-- upstream's unit tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gst-plugins-bad-" .. version
local plugins = "usr/lib/gstreamer-1.0"
local gtk_files = { "usr/lib/gstreamer-1.0/libgstgtkwayland.so" }
-- Arch Linux's gst-plugin-opencv.
local opencv_files = {
	"usr/include/gstreamer-1.0/gst/opencv",
	"usr/lib/libgstopencv-1.0.so*",
	"usr/lib/gstreamer-1.0/libgstopencv.so",
}
-- Arch Linux's gst-plugin-onnx.
local onnx_files = { "usr/lib/gstreamer-1.0/libgstonnx.so" }
local dev_files = {
	"usr/include",
	"usr/lib/libgst*-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			# Arch Linux's patch: the tests it disables as broken.
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-HACK-meson-Disable-broken-tests.patch"
			# Upstream's fix, not in 1.28: two webrtcbin tests did not wait for
			# their second answer and failed now and then.
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-tests-webrtcbin-Wait-for-both-get-stats-promises.patch"
			# A test makes a string of its data's path with a macro, and GCC
			# defines linux as 1: that word is in the build directory's name.
			sed -i "s|^  '-DDASH_MPD_DATADIR='|  '-Ulinux',\n&|" "$SRC/tests/check/meson.build"
			grep -q "'-Ulinux'" "$SRC/tests/check/meson.build"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddoc=disabled",
			"-Dexamples=disabled",
			"-Dtests=enabled",
			"-Dglib_debug=disabled",
			"-Dgpl=enabled",
			"-Dintrospection=enabled",
			"-Dhls-crypto=nettle",
			"-Dsctp-internal-usrsctp=enabled",
			"-Dgtk3=enabled",
			-- Windows only.
			"-Dqt6d3d11=disabled",
			"-Dopenh264=enabled",
			"-Dfaac=enabled",
			"-Drtmp=enabled",
			"-Dneon=enabled",
			"-Dteletext=enabled",
			"-Dsvtjpegxs=enabled",
			"-Dvoamrwbenc=enabled",
			"-Dopencv=enabled",
			"-Donnx=enabled",
			-- Not packaged.
			"-Dwpe=disabled",
			"-Dwpe2=disabled",
			"-Dfdkaac=disabled",
			"-Dsvthevcenc=disabled",
			"-Dtflite=disabled",
			"-Dtflite-edgetpu=disabled",
			"-Dhip=disabled",
			"-Dmsdk=disabled",
			"-Dqsv=disabled",
			"-Dmpeghdec=disabled",
			"-Dlcevcdecoder=disabled",
			"-Dlcevcencoder=disabled",
			-- Off in Arch Linux too.
			"-Daja=disabled",
			"-Damfcodec=disabled",
			"-Dcuda-nvmm=disabled",
			"-Ddirectfb=disabled",
			"-Dflite=disabled",
			"-Dgs=disabled",
			"-Diqa=disabled",
			"-Disac=disabled",
			"-Dmagicleap=disabled",
			"-Dnvcomp=disabled",
			"-Dnvdswrapper=disabled",
			"-Dopenni2=disabled",
			"-Dtinyalsa=disabled",
			"-Dvoaacenc=disabled",
			-- Other systems.
			"-Dandroidmedia=disabled",
			"-Dapplemedia=disabled",
			"-Dasio=disabled",
			"-Dd3dvideosink=disabled",
			"-Dd3d11=disabled",
			"-Dd3d12=disabled",
			"-Ddirectshow=disabled",
			"-Ddirectsound=disabled",
			"-Ddwrite=disabled",
			"-Dmediafoundation=disabled",
			"-Dopensles=disabled",
			"-Dwasapi=disabled",
			"-Dwasapi2=disabled",
			"-Dwebview2=disabled",
			"-Dwic=disabled",
			"-Dwin32ipc=disabled",
			"-Dwinks=disabled",
			"-Dwinscreencap=disabled",
			"-Dpackage-name=Zoidberg GStreamer Bad Plugins " .. version,
			"-Dpackage-origin=https://zillowe.qzz.io/",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ plugins, "usr/share/gstreamer-1.0/presets" })
		files.remove(gtk_files)
		files.remove({ "usr/lib/gstreamer-1.0/libgstopencv.so" })
		files.remove(onnx_files)
	elseif sub == "gtk" then
		files.keep(gtk_files)
	elseif sub == "opencv" then
		files.keep(opencv_files)
	elseif sub == "onnx" then
		files.keep(onnx_files)
	elseif sub == "libs" then
		files.remove({ plugins, "usr/share/gstreamer-1.0/presets" })
		files.remove(dev_files)
		files.remove({ "usr/lib/libgstopencv-1.0.so.*" })
	elseif sub == "dev" then
		files.keep(dev_files)
		files.remove({ "usr/include/gstreamer-1.0/gst/opencv", "usr/lib/libgstopencv-1.0.so" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Pipelines through the built plugins, with a private registry.
	local env = [[
		export GST_PLUGIN_PATH_1_0="$PWD/build"
		export GST_REGISTRY_1_0="$PWD/registry-$SUB.bin"
	]]
	local checks = {
		main = env .. [[
			for p in webrtc srtp dtls sctp va vulkan dash hls aom svtav1 x265 de265 lv2 ladspa sbc ldac lc3 openaptx zbar zxing openh264 faac rtmp neonhttpsrc teletext svtjpegxs voamrwbenc; do
				test -f "$ROOT/usr/lib/gstreamer-1.0/libgst$p.so"
			done
			gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=48 ! x265enc ! h265parse ! fakesink
			gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=128,height=128 ! svtav1enc ! av1parse ! fakesink
			gst-launch-1.0 -q audiotestsrc num-buffers=20 ! audioconvert ! sbcenc ! sbcdec ! fakesink
			gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=48 ! openh264enc ! h264parse ! openh264dec ! fakesink
			gst-launch-1.0 -q audiotestsrc num-buffers=20 ! audioconvert ! faac ! aacparse ! fakesink
			gst-launch-1.0 -q audiotestsrc num-buffers=20 ! audioconvert ! audioresample ! audio/x-raw,rate=16000,channels=1 ! voamrwbenc ! fakesink
			gst-launch-1.0 -q videotestsrc num-buffers=2 ! video/x-raw,width=64,height=64,format=I420 ! svtjpegxsenc ! svtjpegxsdec ! fakesink
			gst-inspect-1.0 rtmpsink | grep -q 'rtmpsink'
			gst-inspect-1.0 neonhttpsrc | grep -q 'neonhttpsrc'
			gst-inspect-1.0 teletextdec | grep -q 'teletextdec'
			gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=48 ! x265enc ! h265parse ! mpegtsmux ! tsdemux ! fakesink
			gst-inspect-1.0 webrtcbin | grep -q 'webrtcbin'
			rm -f "registry-$SUB.bin"
			test ! -e "$ROOT/usr/lib/gstreamer-1.0/libgstgtkwayland.so"
			test ! -e "$ROOT/usr/lib/gstreamer-1.0/libgstonnx.so"
		]],
		-- The plugin links ONNX Runtime and registers its inference element.
		onnx = env .. [[
			so="$ROOT/usr/lib/gstreamer-1.0/libgstonnx.so"
			readelf -d "$so" | grep -q 'NEEDED.*\[libonnxruntime\.so'
			gst-inspect-1.0 onnx | grep -q 'onnxinference'
			rm -f "registry-$SUB.bin"
		]],
		-- The sink needs a Wayland display to run: the plugin links GTK 3
		-- and libgstwayland, and registers gtkwaylandsink.
		gtk = [[
			so="$ROOT/usr/lib/gstreamer-1.0/libgstgtkwayland.so"
			readelf -d "$so" | grep -qF '[libgtk-3.so.0]'
			readelf -d "$so" | grep -qF '[libgstwayland-1.0.so.0]'
			grep -aqF gtkwaylandsink "$so"
		]],
		-- The plugin links OpenCV and registers its elements.
		opencv = env .. [[
			so="$ROOT/usr/lib/gstreamer-1.0/libgstopencv.so"
			readelf -d "$so" | grep -q 'NEEDED.*\[libopencv_tracking\.so'
			test -e "$ROOT/usr/lib/libgstopencv-1.0.so.0"
			test -f "$ROOT/usr/include/gstreamer-1.0/gst/opencv/gstopencvvideofilter.h"
			export LD_LIBRARY_PATH="$PWD/build/gst-libs/gst/opencv"
			gst-inspect-1.0 opencv | grep -q 'facedetect'
			gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=48 ! videoconvert ! cvsmooth ! videoconvert ! fakesink
			rm -f "registry-$SUB.bin"
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libgstcodecparsers-1.0.so.0"
			test -e "$ROOT/usr/lib/libgstwebrtc-1.0.so.0"
			test -f "$ROOT/usr/lib/girepository-1.0/GstWebRTC-1.0.typelib"
			test ! -e "$ROOT/usr/lib/gstreamer-1.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gstreamer-1.0/gst/webrtc/webrtc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gstreamer-webrtc-1.0)" = "$VER"
		]],
	}
	if sub == "main" then
		-- Upstream's unit tests, as Arch Linux's check().
		sh.run([[
			export XDG_RUNTIME_DIR="$PWD/runtime-dir"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			export CK_TIMEOUT_MULTIPLIER=5 NO_AT_BRIDGE=1 GTK_A11Y=none
			xvfb-run -a -s '-nolisten local' \
				meson test -C build --no-rebuild --print-errorlogs -t "$CK_TIMEOUT_MULTIPLIER"
		]])
	end
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version, SUB = sub })
	end
	return true
end
