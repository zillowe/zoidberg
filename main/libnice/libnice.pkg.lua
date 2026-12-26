local version = ZOI.VERSION or "0.1.24"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"ab4be35b2bcf19b303e4d3fcde9f5b8423169e921ae3453018966b22e8467d81d86494980b41d738f3ed9c7da383a6a2281f61fff9a726b9af4451712ba85d17"

-- As Arch Linux builds it: GnuTLS for the crypto, UPnP port mapping
-- through gupnp-igd (@main/gupnp-igd, with Arch's patch for gupnp-igd 1.6,
-- patches/), the GObject introspection data, the gtk-doc API reference,
-- the GStreamer nice elements, without GLib's debug infrastructure, and
-- upstream's tests. Split:
--   main:       libnice, the typelib and stunbdc and stund
--   gst-plugin: the nicesrc and nicesink GStreamer elements (optional in
--               Arch Linux)
--   dev:        the headers, .so link, pkg-config file and GIR
--   docs:       the gtk-doc API reference

metadata({
	name = "libnice",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GLib implementation of Interactive Connectivity Establishment (ICE)",
	website = "https://libnice.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/libnice/libnice",
	license = "MPL-1.1 OR LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Collabora, Nokia and the libnice contributors",
		website = "https://libnice.freedesktop.org/",
	},
	sub_packages = { "main", "gst-plugin", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "stunbdc", "stund" },
		["gst-plugin"] = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libnice.so" },
		["gst-plugin"] = {},
		dev = {},
		docs = {},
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
			libs = { "libnice.so.10" },
			hints = { dnf = "libnice", pacman = "libnice", apt = "libnice10" },
		},
	},
	tags = {
		"c",
		"library",
		"networking",
		"ice",
		"webrtc",
	},
	sources = {
		{
			url = "https://libnice.freedesktop.org/releases/libnice-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- dot, for the documentation's graphs.
					"zoi:@main/graphviz",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/gupnp-igd:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@main/gupnp-igd",
				},
			},
			["gst-plugin"] = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/libnice",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gupnp-igd:dev",
					"zoi:@main/libnice",
				},
			},
			docs = {},
		},
	},
})

local src = "libnice-" .. version
local gst_files = { "usr/lib/gstreamer-1.0" }
local dev_files = { "usr/include", "usr/lib/libnice.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" }
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Update-for-gupnp-igd-1.6.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcrypto-library=gnutls",
			"-Dexamples=disabled",
			"-Dglib_debug=disabled",
			"-Dgstreamer=enabled",
			"-Dgtk_doc=enabled",
			"-Dgupnp=enabled",
			"-Dintrospection=enabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(gst_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "gst-plugin" then
		files.keep(gst_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library and typelib.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libnice.so.10"
			readelf -d "$ROOT/usr/lib/libnice.so.10" | grep -q 'libgupnp-igd-1\.6'
			test -f "$ROOT/usr/lib/girepository-1.0/Nice-0.1.typelib"
		]],
		["gst-plugin"] = [[
			test -f "$ROOT/usr/lib/gstreamer-1.0/libgstnice.so"
			GST_PLUGIN_PATH_1_0="$PWD/build/gst" GST_REGISTRY_1_0="$PWD/registry.bin" \
				gst-inspect-1.0 nicesrc | grep -q 'nicesrc'
			rm -f registry.bin
		]],
		dev = [[
			test -f "$ROOT/usr/include/nice/agent.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion nice)" = "$VER"
		]],
		docs = [[
			test -d "$ROOT/usr/share/gtk-doc/html/libnice"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
