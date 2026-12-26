local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"55c6bd3bba5d0e49f48386b9ed2b875d13443bd98cc94e812e7685bdba97609477b6782a7bf21b278a61f3ca6dca31a21643cac684e58839427c4e6651edacf1"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's base plugins, built from their own release tarball as Arch
-- Linux builds the gst-plugins-base subproject (OpenGL with EGL and GLX on
-- X11, Wayland and GBM, Graphene in the OpenGL plugin, iso-codes, ORC, X11
-- sinks, the introspection data and translations), split as Arch Linux
-- splits it:
--   libs: the libraries (app, audio, video, pbutils, gl, rtp, rtsp, ...),
--         the plugins they need nothing else for, the OpenGL and X11
--         sinks, and gst-play, gst-discoverer and gst-device-monitor
--         [gst-plugins-base-libs]
--   main: the plugins with external codecs and libraries: ALSA,
--         cdparanoia, libvisual, Ogg, Opus, Pango, Theora and Vorbis
--         [gst-plugins-base]
--   dev:  the headers, .so links, pkg-config files and GIR files
-- libvisual (@main/libvisual) is on, as in Fedora (Arch Linux dropped
-- the library); its element wraps whatever libvisual actors are
-- installed. Left off: Tremor (off in Arch Linux too), the Qt 5
-- examples, the documentation (hotdoc). Upstream's unit tests run under
-- Xvfb, as Arch Linux's check() (with Arch's patch, patches/, that turns
-- off the ones it finds broken); test() also runs pipelines through the
-- staged plugins.

metadata({
	name = "gst-plugins-base",
	repo = "main/gstreamer",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "GStreamer base libraries and plugins",
	website = "https://gstreamer.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/gstreamer/gstreamer",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GStreamer developers",
		website = "https://gstreamer.freedesktop.org/",
	},
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		libs = { "gst-device-monitor-1.0", "gst-discoverer-1.0", "gst-play-1.0" },
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = {
			"libgstallocators-1.0.so",
			"libgstapp-1.0.so",
			"libgstaudio-1.0.so",
			"libgstfft-1.0.so",
			"libgstgl-1.0.so",
			"libgstpbutils-1.0.so",
			"libgstriff-1.0.so",
			"libgstrtp-1.0.so",
			"libgstrtsp-1.0.so",
			"libgstsdp-1.0.so",
			"libgsttag-1.0.so",
			"libgstvideo-1.0.so",
		},
		dev = {},
	},
	replaces = { "@main/gst-plugins-base<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "gstreamer1-plugins-base", pacman = "gst-plugins-base", apt = "gstreamer1.0-plugins-base" },
		},
		libs = {
			libs = { "libgstvideo-1.0.so.0", "libgstaudio-1.0.so.0", "libgstpbutils-1.0.so.0" },
			hints = {
				dnf = "gstreamer1-plugins-base",
				pacman = "gst-plugins-base-libs",
				apt = "libgstreamer-plugins-base1.0-0",
			},
		},
	},
	tags = {
		"c",
		"library",
		"multimedia",
		"audio",
		"video",
		"gstreamer",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-plugins-base/gst-plugins-base-" .. version .. ".tar.xz",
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtheora:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/opus:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/cdparanoia:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/iso-codes",
					"zoi:@main/libglvnd",
					"zoi:@main/libvisual:dev",
					"zoi:@main/mesa",
					"zoi:@main/orc:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libogg",
					"zoi:@core/libtheora",
					"zoi:@core/libvorbis",
					"zoi:@core/opus",
					"zoi:@main/cairo",
					"zoi:@main/cdparanoia",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libvisual",
					"zoi:@main/pango",
				},
			},
			libs = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libgudev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxv",
					"zoi:@core/zlib",
					"zoi:@main/graphene",
					"zoi:@main/gstreamer",
					"zoi:@main/iso-codes",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/orc",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/orc:dev",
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

local src = "gst-plugins-base-" .. version
local plugins = "usr/lib/gstreamer-1.0"
-- Arch Linux's gst-plugins-base: the plugins with external libraries.
local main_files = {
	plugins .. "/libgstalsa.so",
	plugins .. "/libgstcdparanoia.so",
	plugins .. "/libgstlibvisual.so",
	plugins .. "/libgstogg.so",
	plugins .. "/libgstopus.so",
	plugins .. "/libgstpango.so",
	plugins .. "/libgsttheora.so",
	plugins .. "/libgstvorbis.so",
}
local dev_files = {
	"usr/include",
	"usr/lib/libgst*-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	plugins .. "/include",
}

function prepare()
	-- Arch Linux's patch: the tests it disables as broken.
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-HACK-meson-Disable-broken-tests.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddoc=disabled",
			"-Dexamples=disabled",
			"-Dtests=enabled",
			"-Dglib_debug=disabled",
			"-Dgl-graphene=enabled",
			"-Dlibvisual=enabled",
			"-Dtremor=disabled",
			"-Dqt5=disabled",
			"-Dintrospection=enabled",
			"-Dpackage-name=Zoidberg GStreamer Base Plugins " .. version,
			"-Dpackage-origin=https://zillowe.qzz.io/",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep(main_files)
	elseif sub == "libs" then
		files.remove(main_files)
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The staged plugins, found through a private registry; the core
	-- elements come from the installed gstreamer.
	local env = [[
		export LD_LIBRARY_PATH="$PWD/build/gst-libs/gst/allocators:$PWD/build/gst-libs/gst/app:$PWD/build/gst-libs/gst/audio:$PWD/build/gst-libs/gst/fft:$PWD/build/gst-libs/gst/gl:$PWD/build/gst-libs/gst/pbutils:$PWD/build/gst-libs/gst/riff:$PWD/build/gst-libs/gst/rtp:$PWD/build/gst-libs/gst/rtsp:$PWD/build/gst-libs/gst/sdp:$PWD/build/gst-libs/gst/tag:$PWD/build/gst-libs/gst/video"
		export GST_PLUGIN_PATH_1_0="$PWD/build"
		export GST_REGISTRY_1_0="$PWD/registry-$SUB.bin"
	]]
	local checks = {
		-- Vorbis in Ogg and Theora round trips.
		main = env .. [[
			for p in alsa cdparanoia libvisual ogg opus pango theora vorbis; do
				test -f "$ROOT/usr/lib/gstreamer-1.0/libgst$p.so"
			done
			gst-launch-1.0 -q audiotestsrc num-buffers=50 ! audioconvert ! vorbisenc ! oggmux ! filesink location=t.ogg
			gst-launch-1.0 -q filesrc location=t.ogg ! oggdemux ! vorbisdec ! audioconvert ! fakesink
			gst-launch-1.0 -q videotestsrc num-buffers=10 ! videoconvert ! theoraenc ! oggmux ! filesink location=t.ogv
			gst-launch-1.0 -q filesrc location=t.ogv ! oggdemux ! theoradec ! fakesink
			gst-launch-1.0 -q audiotestsrc num-buffers=20 ! audioconvert ! audioresample ! opusenc ! opusdec ! fakesink
			readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstlibvisual.so" | grep -q 'NEEDED.*\[libvisual-0\.4\.so'
			rm t.ogg t.ogv "registry-$SUB.bin"
		]],
		libs = env .. [[
			test -e "$ROOT/usr/lib/libgstvideo-1.0.so.0"
			test -e "$ROOT/usr/lib/libgstgl-1.0.so.0"
			readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstopengl.so" | grep -q 'libgraphene'
			test -f "$ROOT/usr/lib/girepository-1.0/GstVideo-1.0.typelib"
			test ! -e "$ROOT/usr/lib/gstreamer-1.0/libgstvorbis.so"
			gst-launch-1.0 -q videotestsrc num-buffers=10 ! videoconvertscale ! video/x-raw,width=64,height=48 ! videorate ! fakesink
			gst-launch-1.0 -q audiotestsrc num-buffers=10 ! audioconvert ! audioresample ! volume volume=0.5 ! fakesink
			gst-inspect-1.0 playbin | grep -q 'playbin'
			gst-inspect-1.0 opengl | grep -q 'glimagesink'
			rm -f "registry-$SUB.bin"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gstreamer-1.0/gst/video/video.h"
			test -f "$ROOT/usr/lib/gstreamer-1.0/include/gst/gl/gstglconfig.h"
			test -f "$ROOT/usr/share/gir-1.0/GstVideo-1.0.gir"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gstreamer-video-1.0)" = "$VER"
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
