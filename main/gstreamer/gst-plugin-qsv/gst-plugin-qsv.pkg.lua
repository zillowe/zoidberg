local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- gst-plugins-bad's release tarball, as @main/gstreamer/gst-plugins-bad (keep the two
-- at the same version); the hash matches Gentoo's Manifest, and the release
-- is also checked against its signature. Arch Linux builds the signed tag of
-- the GStreamer monorepo instead.
local sha512 =
	"65781e95f54e2e4e5989166d8484fbc1f415f63306fbfc4a73fabbbb909a04376da6cc94e16ac976d9cb6ee16eb593fa22e00eba70acb3d316dcf96d113d1644"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's Intel Quick Sync Video plugin (qsvh264dec, qsvh265enc, ...:
-- H.264, H.265, VP9, AV1 and JPEG decoders and encoders on Intel GPUs), the
-- gst-plugin-qsv package Arch Linux builds from the gst-plugins-bad
-- subproject. Only this plugin is built here, from gst-plugins-bad's
-- tarball (every other feature off); it links gst-plugins-bad's VA and
-- codec parser libraries from @main/gstreamer/gst-plugins-bad:libs. The plugin
-- carries its own oneVPL dispatcher (sys/qsv/libmfx, MIT), which loads the
-- GPU runtime (@main/vpl-gpu-rt, for Tiger Lake and newer, optional as in
-- Arch Linux) at run time; without one the plugin registers no elements.
-- Arch's other optional runtime, intel-media-sdk for older GPUs, is
-- discontinued and not packaged.

metadata({
	name = "gst-plugin-qsv",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GStreamer Intel Quick Sync Video plugin",
	website = "https://gstreamer.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/gstreamer/gstreamer",
	-- The plugin is LGPL, its bundled oneVPL dispatcher MIT.
	license = "LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GStreamer developers",
		website = "https://gstreamer.freedesktop.org/",
	},
	replaces = { "@main/gst-plugin-qsv<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/gstreamer-1.0/libgstqsv.so" },
		hints = { pacman = "gst-plugin-qsv" },
	},
	tags = { "c++", "plugin", "multimedia", "video", "gstreamer", "intel", "hardware-acceleration" },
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
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					-- gst-plugins-bad's VA library, which the plugin's VA
					-- allocator uses (libva-drm, libdrm).
					"zoi:@core/libdrm",
					"zoi:@core/libva",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libva",
			-- libgstva-1.0 and libgstcodecparsers-1.0, of the same version.
			"zoi:@main/gstreamer/gst-plugins-bad:libs",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
		},
		optional = {
			"zoi:@main/vpl-gpu-rt: runtime for Tiger Lake and newer GPUs",
		},
	},
	test = {
		required = {
			-- gst-inspect-1.0 loads the staged plugin with them.
			"zoi:@main/gstreamer/gst-plugins-bad:libs",
			"zoi:@main/gstreamer",
		},
	},
})

local src = "gst-plugins-bad-" .. version
local plugin = "usr/lib/gstreamer-1.0/libgstqsv.so"

function build()
	-- Every automatic feature off and only qsv on (it pulls in the VA
	-- library on Linux); the rest of the tree's libraries are built but not
	-- shipped.
	once.run("built", function()
		sh.run(
			[[
			meson setup "$SRC" build \
				--prefix=/usr \
				--libdir=lib \
				--libexecdir=lib \
				--buildtype=plain \
				--auto-features=disabled \
				--wrap-mode=nodownload \
				-Db_pie=true \
				-Dqsv=enabled \
				-Ddoc=disabled \
				-Dexamples=disabled \
				-Dtests=disabled \
				-Dintrospection=disabled \
				-Dnls=disabled \
				-Dorc=disabled \
				-Dglib_debug=disabled
			meson compile -C build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run([[meson install -C build --destdir "$ROOT"]])
	files.keep({ plugin })
	zlicense(src .. "/COPYING")
end

function test()
	-- The plugin links gst-plugins-bad's VA library (not libvpl: its
	-- dispatcher is built in) and loads without an Intel GPU (it then
	-- registers no elements).
	sh.run(
		[[
		so="$ROOT/]] .. plugin .. [["
		readelf -d "$so" | grep -qF '[libgstva-1.0.so.0]'
		readelf -d "$so" | grep -qF '[libgstcodecparsers-1.0.so.0]'
		if readelf -d "$so" | grep -q 'libvpl'; then exit 1; fi
		GST_REGISTRY_1_0="$PWD/registry-qsv.bin" gst-inspect-1.0 "$so" | grep -q 'qsv'
		rm -f registry-qsv.bin
	]]
	)
	return true
end
