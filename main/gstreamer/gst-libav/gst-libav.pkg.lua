local version = ZOI.VERSION or "1.28.10"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"ee83a00a7684dc67e656ad3a464c7cbe55074293457d916e9e3da9e3042de4c1ed9210008af7b899d939e62113db5b8015ed3b04a34bca949214b8f74aad9562"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's FFmpeg plugin (the av* decoders, encoders, muxers and
-- demuxers), built from its own release tarball against @core/ffmpeg, as
-- Arch Linux builds the gst-libav subproject. Not built: the documentation
-- (hotdoc). Upstream's unit tests run under Xvfb, as Arch Linux's check()
-- (with Arch's patch, patches/, that turns off a broken one); test() also
-- runs pipelines through the built plugin.

metadata({
	name = "gst-libav",
	repo = "main/gstreamer",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GStreamer plugin for FFmpeg's codecs and formats",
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
	replaces = { "@main/gst-libav<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gstreamer1-plugin-libav", pacman = "gst-libav", apt = "gstreamer1.0-libav" },
	},
	tags = {
		"c",
		"plugin",
		"multimedia",
		"audio",
		"video",
		"gstreamer",
		"ffmpeg",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-libav/gst-libav-" .. version .. ".tar.xz",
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
		},
	},
	test = {
		required = {
			-- upstream's unit tests' display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gst-libav-" .. version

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
			"-Dtests=enabled",
			"-Dpackage-name=Zoidberg GStreamer FFmpeg Plugin " .. version,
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
	-- An encode and decode through FFmpeg's elements, with a private
	-- registry.
	sh.run([[
		export GST_PLUGIN_PATH_1_0="$PWD/build"
		export GST_REGISTRY_1_0="$PWD/registry.bin"
		test -f "$ROOT/usr/lib/gstreamer-1.0/libgstlibav.so"
		gst-inspect-1.0 libav | grep -q 'avdec_'
		gst-launch-1.0 -q videotestsrc num-buffers=10 ! video/x-raw,width=64,height=48 ! avenc_mpeg4 ! avdec_mpeg4 ! fakesink
		rm registry.bin
	]])
	return true
end
