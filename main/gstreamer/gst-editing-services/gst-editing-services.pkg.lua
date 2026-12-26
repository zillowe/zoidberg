local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"e28b5a723fb522e083b9921d7a3ff54f81c153870681ff9dc453ea1cc0c18c8c460ddee2185da0ddde30321312f3c9d9e3932f4d08dc56c7b37035814f646c5b"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer Editing Services, built from its own release tarball as Arch
-- Linux builds the gst-editing-services subproject: libges, the nle and
-- ges plugins, ges-launch and its bash completion, the introspection data,
-- the deprecated xptv formatter and the PyGObject overrides (GES.py); as
-- Arch Linux, it depends on @main/gstreamer/gst-python, whose plugin loader runs the
-- Python formatters (gesotioformatter.py, which that package installs).
-- Left off: GstValidate integration (gst-devtools, not packaged yet) and
-- the documentation (hotdoc). Upstream's unit tests run under Xvfb, as
-- Arch Linux's check() (with Arch's patch, patches/, that drops the Python
-- ones); test() also renders a timeline with ges-launch. Split:
--   main: libges, the plugins, ges-launch, the typelib and the Python
--         overrides
--   dev:  the headers, .so link, pkg-config file and GIR

metadata({
	name = "gst-editing-services",
	repo = "main/gstreamer",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GStreamer Editing Services: library for non-linear audio and video editing",
	website = "https://gstreamer.freedesktop.org/modules/gst-editing-services.html",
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
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ges-launch-1.0" },
		dev = {},
	},
	sub_provides = {
		main = { "libges-1.0.so" },
		dev = {},
	},
	replaces = { "@main/gst-editing-services<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libges-1.0.so.0" },
			commands = { "ges-launch-1.0" },
			hints = {
				dnf = "gstreamer1-editing-services",
				pacman = "gst-editing-services",
				apt = "libges-1.0-0",
			},
		},
	},
	tags = {
		"c",
		"library",
		"multimedia",
		"video",
		"editing",
		"gstreamer",
	},
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-editing-services/gst-editing-services-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The Python overrides.
					"zoi:@core/python",
					-- The tests ask its .pc file for the plugins' folder.
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/python/pygobject",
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
					"zoi:@core/libxml2",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					-- The Python formatters and overrides, as Arch Linux.
					"zoi:@core/python",
					"zoi:@main/gstreamer/gst-python",
					"zoi:@main/python/pygobject",
				},
				optional = {
					"zoi:@main/gstreamer/gst-plugins-good: the usual demuxers and encoders for real projects",
				},
			},
			dev = {
				required = {
					"zoi:@main/gstreamer/gst-editing-services",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
		},
	},
	test = {
		required = {
			-- upstream's unit tests' elements (such as fakevideosink)
			"zoi:@main/gstreamer/gst-plugins-bad",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-good",
			-- and display (Arch Linux's checkdepends)
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gst-editing-services-" .. version
local dev_files = { "usr/include", "usr/lib/libges-1.0.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" }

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
			"-Dintrospection=enabled",
			"-Dtools=enabled",
			"-Dbash-completion=enabled",
			"-Dxptv=enabled",
			"-Dpython=enabled",
			"-Dvalidate=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- ges-launch renders a one-second test clip through the built nle
		-- and ges plugins (private registry) into fake sinks.
		main = [[
			test -e "$ROOT/usr/lib/libges-1.0.so.0"
			test -f "$ROOT/usr/lib/girepository-1.0/GES-1.0.typelib"
			ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/GES.py >/dev/null
			export GST_PLUGIN_PATH_1_0="$PWD/build/plugins"
			export GST_REGISTRY_1_0="$PWD/registry.bin"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			gst-inspect-1.0 nlecomposition | grep -q 'nlecomposition'
			"$ROOT/usr/bin/ges-launch-1.0" --videosink=fakesink --audiosink=fakesink +test-clip blue duration=1.0
			rm -f registry.bin
		]],
		dev = [[
			test -f "$ROOT/usr/include/gstreamer-1.0/ges/ges.h"
			test -f "$ROOT/usr/share/gir-1.0/GES-1.0.gir"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gst-editing-services-1.0)" = "$VER"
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
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
