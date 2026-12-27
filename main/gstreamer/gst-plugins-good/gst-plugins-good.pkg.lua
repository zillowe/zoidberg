local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"ef83022affea46c2dc28707c7123f1673d17908a3db760b6705944fd4a89b03f8135d74462d9623940968cc7c461b1ca8ef6981eab7139c3284d061b24790fab"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's good plugins, built from their own release tarball as Arch
-- Linux builds the gst-plugins-good subproject: FLAC, LAME, mpg123,
-- TwoLAME, Speex, WavPack, VP8/VP9, AMR (opencore-amr), DV and FireWire,
-- JACK, PulseAudio, Video4Linux2 (with libv4l2 and gudev), the X11 screen
-- source, Cairo, GdkPixbuf, Shout2, TagLib, HLS decryption with Nettle,
-- the libsoup HTTP elements (libsoup is loaded at run time), ORC, the
-- ASCII-art sinks aasink (main/aalib) and cacasink (main/libcaca), the
-- GTK 3 sink and the Qt 5 and Qt 6 QML elements (their X11, Wayland and
-- EGL support detected, as Arch Linux). Split as Arch Linux splits them
-- (Arch's package names in brackets):
--   main:  the plugins [gst-plugins-good]
--   gtk:   the GTK 3 sink, libgstgtk (Arch's gst-plugin-gtk also has
--          gst-plugins-bad's GTK Wayland sink, here @main/gstreamer/gst-plugins-bad:gtk)
--   qmlgl: the Qt 5 QML elements, libgstqmlgl [gst-plugin-qmlgl]
--   qml6:  the Qt 6 QML elements, libgstqml6 [gst-plugin-qml6]
-- Left off: the Raspberry Pi camera, the documentation (hotdoc).
-- Upstream's unit tests run under Xvfb, as Arch Linux's check() (with
-- Arch's patch, patches/, that turns off the ones it finds broken); test()
-- also runs pipelines through the built plugins.

metadata({
	name = "gst-plugins-good",
	repo = "main/gstreamer",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "GStreamer good plugins: well-supported elements under the LGPL",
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
	sub_packages = { "main", "gtk", "qmlgl", "qml6" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk = {},
		qmlgl = {},
		qml6 = {},
	},
	replaces = { "@main/gst-plugins-good<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "gstreamer1-plugins-good", pacman = "gst-plugins-good", apt = "gstreamer1.0-plugins-good" },
		},
		gtk = {
			hints = { dnf = "gstreamer1-plugins-good-gtk", pacman = "gst-plugin-gtk", apt = "gstreamer1.0-gtk3" },
		},
		qmlgl = {
			hints = { dnf = "gstreamer1-plugins-good-qt", pacman = "gst-plugin-qmlgl", apt = "gstreamer1.0-qt5" },
		},
		qml6 = {
			hints = { dnf = "gstreamer1-plugins-good-qt6", pacman = "gst-plugin-qml6", apt = "gstreamer1.0-qt6" },
		},
	},
	tags = {
		"c",
		"plugin",
		"multimedia",
		"audio",
		"video",
		"gstreamer",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-plugins-good/gst-plugins-good-" .. version .. ".tar.xz",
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
					"zoi:@core/bzip2",
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/jack2:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/libavc1394:dev",
					"zoi:@core/libgudev",
					"zoi:@core/libiec61883:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libraw1394:dev",
					"zoi:@core/libvpx:dev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/mpg123:dev",
					"zoi:@core/nasm",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/opencore-amr:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/speex:dev",
					"zoi:@core/twolame:dev",
					"zoi:@core/v4l-utils:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/aalib:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libcaca:dev",
					"zoi:@main/libdv:dev",
					"zoi:@main/libshout:dev",
					"zoi:@main/orc:dev",
					"zoi:@main/kde/qt5/base:dev",
					"zoi:@main/kde/qt5/declarative:dev",
					"zoi:@main/kde/qt5/wayland:dev",
					"zoi:@main/kde/qt5/x11extras:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					-- qsb, which compiles the Qt 6 elements' shaders
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/wayland:dev",
					"zoi:@main/taglib:dev",
					"zoi:@main/wavpack:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libavc1394",
					"zoi:@core/libgudev",
					"zoi:@core/libiec61883",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libraw1394",
					"zoi:@core/libvpx",
					"zoi:@core/libxml2",
					"zoi:@core/mpg123:libs",
					"zoi:@core/nettle",
					"zoi:@core/opencore-amr",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/speex",
					"zoi:@core/twolame",
					"zoi:@core/v4l-utils",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxtst",
					"zoi:@core/zlib",
					"zoi:@main/aalib",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libcaca",
					"zoi:@main/libdv",
					"zoi:@main/libshout",
					"zoi:@main/orc",
					"zoi:@main/taglib",
					"zoi:@main/wavpack",
				},
				optional = {
					"zoi:@core/jack2: the JACK source and sink",
					"zoi:@main/libsoup3: the HTTP source and sink (souphttpsrc), and HLS and DASH streams",
					"zoi:@main/gstreamer/gst-plugins-good:gtk: the GTK 3 sink (gtksink, gtkglsink)",
					"zoi:@main/gstreamer/gst-plugins-good:qmlgl: the Qt 5 QML elements",
					"zoi:@main/gstreamer/gst-plugins-good:qml6: the Qt 6 QML elements",
				},
			},
			gtk = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
				},
			},
			qmlgl = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/kde/qt5/declarative",
					"zoi:@main/kde/qt5/wayland",
					"zoi:@main/kde/qt5/x11extras",
					"zoi:@main/libglvnd",
				},
			},
			qml6 = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/wayland",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	test = {
		required = {
			-- the Vorbis elements of upstream's RTP test
			"zoi:@main/gstreamer/gst-plugins-base",
			-- upstream's unit tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gst-plugins-good-" .. version
local plugin_files = {
	gtk = { "usr/lib/gstreamer-1.0/libgstgtk.so" },
	qmlgl = { "usr/lib/gstreamer-1.0/libgstqmlgl.so" },
	qml6 = { "usr/lib/gstreamer-1.0/libgstqml6.so" },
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
			"-Daalib=enabled",
			"-Dlibcaca=enabled",
			"-Dgtk3=enabled",
			"-Dqt5=enabled",
			"-Dqt6=enabled",
			"-Dqt-egl=auto",
			"-Dqt-wayland=auto",
			"-Dqt-x11=auto",
			"-Drpicamsrc=disabled",
			"-Ddirectsound=disabled",
			"-Dosxaudio=disabled",
			"-Dosxvideo=disabled",
			"-Dwaveform=disabled",
			"-Dhls-crypto=nettle",
			"-Dpackage-name=Zoidberg GStreamer Good Plugins " .. version,
			"-Dpackage-origin=https://zillowe.qzz.io/",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if plugin_files[sub] then
		files.keep(plugin_files[sub])
	else
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The toolkit elements need a display to run: their plugins link the
	-- toolkit, and the element factories are listed in the built plugin.
	local toolkit = {
		gtk = { plugin = "gtk", lib = "libgtk-3.so.0", element = "gtksink" },
		qmlgl = { plugin = "qmlgl", lib = "libQt5Quick.so.5", element = "qmlglsink" },
		qml6 = { plugin = "qml6", lib = "libQt6Quick.so.6", element = "qml6glsink" },
	}
	local t = toolkit[sub]
	if t then
		sh.run(
			[[
			so="$ROOT/usr/lib/gstreamer-1.0/libgst$PLUGIN.so"
			readelf -d "$so" | grep -qF "[$LIB]"
			grep -aqF "$ELEMENT" "$so"
		]],
			{ PLUGIN = t.plugin, LIB = t.lib, ELEMENT = t.element }
		)
		return true
	end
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
	-- Pipelines through the built plugins, with a private registry; the
	-- core and base elements come from the installed packages.
	sh.run([[
		export GST_PLUGIN_PATH_1_0="$PWD/build"
		export GST_REGISTRY_1_0="$PWD/registry.bin"
		plugins="$ROOT/usr/lib/gstreamer-1.0"
		for p in flac lame mpg123 matroska isomp4 vpx wavpack video4linux2 pulseaudio jack soup; do
			test -f "$plugins/libgst$p.so"
		done
		# FLAC, WavPack, MP3 and Matroska/VP8 round trips.
		gst-launch-1.0 -q audiotestsrc num-buffers=50 ! audioconvert ! flacenc ! flacparse ! flacdec ! fakesink
		gst-launch-1.0 -q audiotestsrc num-buffers=50 ! audioconvert ! wavpackenc ! wavpackdec ! fakesink
		gst-launch-1.0 -q audiotestsrc num-buffers=50 ! audioconvert ! lamemp3enc ! mpegaudioparse ! mpg123audiodec ! fakesink
		gst-launch-1.0 -q videotestsrc num-buffers=10 ! video/x-raw,width=64,height=48 ! vp8enc ! matroskamux ! filesink location=t.mkv
		gst-launch-1.0 -q filesrc location=t.mkv ! matroskademux ! vp8dec ! fakesink
		rm t.mkv registry.bin
		# The ASCII-art sinks link their libraries.
		readelf -d "$plugins/libgstaasink.so" | grep -q 'NEEDED.*libaa\.so'
		readelf -d "$plugins/libgstcacasink.so" | grep -q 'NEEDED.*libcaca\.so'
		test ! -e "$plugins/libgstgtk.so"
	]])
	return true
end
