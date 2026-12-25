local version = ZOI.VERSION or "1.28.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest, and the
-- release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"e281b9d27e65894a68a74935c6fbc6ba35ffccfea8b69bddc72d08cd9624eb495f5acbc7a7a5810f12d996798fac5d18ab5780710df40f6c34c5f189ff94ed92"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's core, built from its own release tarball as Arch Linux builds
-- the gstreamer subproject of the monorepo: GObject introspection data,
-- libunwind and libdw backtraces, the bash completion, the translations,
-- the Rust PTP helper, without GLib's debug infrastructure, and upstream's
-- tests. Arch has meson set the PTP helper's capabilities; here they are
-- set by the hooks below, as Arch Linux's gstreamer.install does. Not built:
-- the documentation (hotdoc, not packaged).
--   main: libgstreamer, libgstbase, libgstcheck, libgstcontroller,
--         libgstnet, the core elements and tracers, the gst-* tools, the
--         plugin scanner and helpers, and the typelibs
--   dev:  the headers, .so links, pkg-config files, GIR files, the m4 and
--         CMake modules

metadata({
	name = "gstreamer",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multimedia graph framework: core library, elements and tools",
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
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"gst-inspect-1.0",
			"gst-launch-1.0",
			"gst-stats-1.0",
			"gst-tester-1.0",
			"gst-typefind-1.0",
		},
		dev = {},
	},
	sub_provides = {
		main = {
			"libgstbase-1.0.so",
			"libgstcheck-1.0.so",
			"libgstcontroller-1.0.so",
			"libgstnet-1.0.so",
			"libgstreamer-1.0.so",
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
		main = {
			libs = { "libgstreamer-1.0.so.0", "libgstbase-1.0.so.0" },
			commands = { "gst-launch-1.0", "gst-inspect-1.0" },
			hints = { dnf = "gstreamer1", pacman = "gstreamer", apt = "libgstreamer1.0-0" },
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
			url = "https://gstreamer.freedesktop.org/src/gstreamer/gstreamer-" .. version .. ".tar.xz",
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
					"zoi:@core/elfutils",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/libcap",
					"zoi:@core/libunwind",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- the PTP helper is written in Rust
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcap",
					"zoi:@core/libunwind",
				},
				optional = {
					"zoi:@core/python: gst-plugins-doc-cache-generator",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gstreamer",
				},
			},
		},
	},
})

-- As Arch Linux's gstreamer.install: the PTP helper binds the PTP ports and
-- sets up multicast without running as root.
local ptp_helper = "/usr/lib/gstreamer-1.0/gst-ptp-helper"
local ptp_caps = "[ ! -e " .. ptp_helper .. " ] || setcap cap_net_bind_service,cap_net_admin+ep " .. ptp_helper
hooks({
	post_install = { ptp_caps },
	post_upgrade = { ptp_caps },
})

local src = "gstreamer-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgst*-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/aclocal",
	"usr/share/cmake",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbenchmarks=disabled",
			"-Dexamples=disabled",
			"-Ddoc=disabled",
			"-Ddbghelp=disabled",
			"-Dglib_debug=disabled",
			"-Dintrospection=enabled",
			"-Dptp-helper=enabled",
			"-Dptp-helper-permissions=none",
			"-Dtests=enabled",
			"-Dpackage-name=Zoidberg GStreamer " .. version,
			"-Dpackage-origin=https://zillowe.qzz.io/",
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
		-- Upstream's tests (as Arch Linux's check(), with its timeout
		-- multiplier), then a pipeline through the staged tools and core
		-- elements.
		main = [[
			export XDG_RUNTIME_DIR="$PWD/runtime-dir"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			CK_TIMEOUT_MULTIPLIER=5 meson test -C build --no-rebuild --print-errorlogs -t 5
			rm -r "$XDG_RUNTIME_DIR"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export GST_PLUGIN_SYSTEM_PATH_1_0="$ROOT/usr/lib/gstreamer-1.0"
			export GST_PLUGIN_SCANNER_1_0="$ROOT/usr/lib/gstreamer-1.0/gst-plugin-scanner"
			export GST_REGISTRY_1_0="$PWD/registry.bin"
			"$ROOT/usr/bin/gst-launch-1.0" -q fakesrc num-buffers=10 ! queue ! fakesink
			"$ROOT/usr/bin/gst-inspect-1.0" coreelements | grep -q 'filesrc'
			"$ROOT/usr/bin/gst-inspect-1.0" --version | grep -q "$VER"
			test -x "$ROOT/usr/lib/gstreamer-1.0/gst-ptp-helper"
			test -f "$ROOT/usr/lib/girepository-1.0/Gst-1.0.typelib"
			rm -f registry.bin
		]],
		dev = [[
			test -f "$ROOT/usr/include/gstreamer-1.0/gst/gst.h"
			test -f "$ROOT/usr/share/gir-1.0/Gst-1.0.gir"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gstreamer-1.0)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
