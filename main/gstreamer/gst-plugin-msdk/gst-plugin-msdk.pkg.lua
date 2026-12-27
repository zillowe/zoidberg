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

-- GStreamer's Intel Media SDK plugin (msdkh264dec, msdkh265enc, msdkvpp,
-- ...: decoders, encoders and video post-processing on Intel GPUs), the
-- gst-plugin-msdk package Arch Linux builds from the gst-plugins-bad
-- subproject, on oneVPL (-Dmfx_api=oneVPL, with @core/libvpl's dispatcher)
-- instead of the discontinued Media SDK. Only this plugin is built here,
-- from gst-plugins-bad's tarball (every other feature off); it links
-- gst-plugins-bad's VA library from @main/gstreamer/gst-plugins-bad:libs, libgudev
-- for device lookup and libdrm. libvpl loads the GPU runtime
-- (@main/vpl-gpu-rt, for Tiger Lake and newer) at run time; without one
-- the plugin registers no elements.

metadata({
	name = "gst-plugin-msdk",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GStreamer Intel Media SDK (oneVPL) plugin",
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
	replaces = { "@main/gst-plugin-msdk<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/gstreamer-1.0/libgstmsdk.so" },
		hints = { pacman = "gst-plugin-msdk" },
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
					"zoi:@core/libgudev",
					-- the oneVPL dispatcher and API headers
					"zoi:@core/libvpl:dev",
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
			"zoi:@core/libdrm",
			"zoi:@core/libgudev",
			"zoi:@core/libva",
			"zoi:@core/libvpl",
			-- libgstva-1.0, of the same version.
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
local plugin = "usr/lib/gstreamer-1.0/libgstmsdk.so"

function build()
	-- Every automatic feature off and only msdk on, with kms, without which
	-- meson.build forgets libdrm and leaves msdk out; on oneVPL (it pulls in
	-- the VA library on Linux); the rest of the tree's libraries are built but not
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
				-Dmsdk=enabled \
				-Dmfx_api=oneVPL \
				-Dkms=enabled \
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
	-- The plugin links gst-plugins-bad's VA library and libvpl's
	-- dispatcher, and loads without an Intel GPU (it then registers no
	-- elements).
	sh.run(
		[[
		so="$ROOT/]] .. plugin .. [["
		readelf -d "$so" | grep -qF '[libgstva-1.0.so.0]'
		readelf -d "$so" | grep -qF '[libvpl.so.2]'
		GST_REGISTRY_1_0="$PWD/registry-msdk.bin" gst-inspect-1.0 "$so" | grep -q 'msdk'
		rm -f registry-msdk.bin
	]]
	)
	return true
end
