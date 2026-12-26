local version = ZOI.VERSION or "1.28.10"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"054b57cb7b29b7f3cbe922327aa82ff52e6967e0fd3124fe6bd40570077d02979c907df17b370d6daf31cdcb13bbfb5fe65a30fc10cab0f23b7e939b7a2fdebb"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's ugly plugins, built from their own release tarball as Arch
-- Linux builds the gst-plugins-ugly subproject, with the GPL plugins:
-- A/52 (a52dec), CD audio (libcdio), DVD reading (libdvdread), MPEG-2
-- (libmpeg2) and H.264 encoding (x264), and the ASF, RealMedia, DVD LPCM and
-- subpicture elements. Left off as in Arch Linux: sidplay. Not built: the
-- documentation (hotdoc). Upstream's unit tests run under Xvfb, as Arch
-- Linux's check(); test() also runs pipelines through the built plugins.

metadata({
	name = "gst-plugins-ugly",
	repo = "main/gstreamer",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GStreamer ugly plugins: good quality, with licensing or patent caveats",
	website = "https://gstreamer.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/gstreamer/gstreamer",
	-- The plugins themselves are LGPL; a52dec, cdio, dvdread, mpeg2dec and
	-- x264 link GPL libraries.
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
	replaces = { "@main/gst-plugins-ugly<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gstreamer1-plugins-ugly", pacman = "gst-plugins-ugly", apt = "gstreamer1.0-plugins-ugly" },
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
			url = "https://gstreamer.freedesktop.org/src/gst-plugins-ugly/gst-plugins-ugly-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/x264:dev",
					"zoi:@main/a52dec:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libcdio:dev",
					"zoi:@main/libmpeg2:dev",
					"zoi:@main/orc:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libdvdread",
			"zoi:@core/x264",
			"zoi:@main/a52dec",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/libcdio",
			"zoi:@main/libmpeg2",
			"zoi:@main/orc",
		},
	},
	test = {
		required = {
			-- upstream's unit tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gst-plugins-ugly-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddoc=disabled",
			"-Dtests=enabled",
			"-Dglib_debug=disabled",
			"-Dgpl=enabled",
			"-Dsidplay=disabled",
			"-Dpackage-name=Zoidberg GStreamer Ugly Plugins " .. version,
			"-Dpackage-origin=https://zillowe.qzz.io/",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")

	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests, as Arch Linux's check().
	sh.run([[
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		export CK_TIMEOUT_MULTIPLIER=5 NO_AT_BRIDGE=1 GTK_A11Y=none
		xvfb-run -a -s '-nolisten local' \
			meson test -C build --no-rebuild --print-errorlogs -t "$CK_TIMEOUT_MULTIPLIER"
	]])
	-- Pipelines through the built plugins, with a private registry.
	sh.run([[
		export GST_PLUGIN_PATH_1_0="$PWD/build"
		export GST_REGISTRY_1_0="$PWD/registry.bin"
		plugins="$ROOT/usr/lib/gstreamer-1.0"
		for p in a52dec asf cdio dvdlpcmdec dvdread dvdsub mpeg2dec realmedia x264; do
			test -f "$plugins/libgst$p.so"
		done
		gst-launch-1.0 -q videotestsrc num-buffers=10 ! video/x-raw,width=64,height=48 ! x264enc ! fakesink
		gst-inspect-1.0 mpeg2dec | grep -q 'mpeg2dec'
		gst-inspect-1.0 a52dec | grep -q 'a52dec'
		rm registry.bin
	]])
	return true
end
