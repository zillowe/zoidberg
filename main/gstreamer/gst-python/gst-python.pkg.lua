local version = ZOI.VERSION or "1.28.10"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512, python-gstreamer1) and its sha256 upstream's checksum file, and
-- the release is also checked against its signature. Arch Linux builds the
-- signed tag of the GStreamer monorepo instead.
local sha512 =
	"159c2d91f95c85d0c4b365afd83cb1ca2ccb5ebd182a1a2a06e757cfa854fda4cd86c569f4e9f0fc159e8f9a4be472b4d465964b3dcd5022224554c975af5d72"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- GStreamer's Python bindings, built from their own release tarball as
-- Arch Linux builds the gst-python subproject of the monorepo: the PyGObject
-- overrides for Gst, GstPbutils, GstVideo, GstAudio, GstApp and GstAnalytics
-- (with their C helper modules) and the python plugin loader that runs
-- GStreamer elements written in Python. GNOME Music and Showtime use it.
-- Keep the version in step with main/gstreamer.

metadata({
	name = "gst-python",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multimedia graph framework - python plugin",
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
	replaces = { "@main/gst-python<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-gstreamer1", pacman = "gst-python", apt = "python3-gst-1.0" },
	},
	tags = { "python", "c", "gstreamer", "bindings", "multimedia" },
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gst-python/gst-python-" .. version .. ".tar.xz",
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/python/pycairo",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/typing-extensions",
			"zoi:@main/gstreamer/gst-plugins-bad:libs",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/python/pygobject",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/typing-extensions",
		},
	},
})

local src = "gst-python-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dplugin=enabled", "-Dtests=enabled" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (the overrides, the plugin loader, appsink and
	-- analytics), then the staged overrides imported by Python.
	meson.test("build")
	sh.run([[
		test -e "$ROOT/usr/lib/gstreamer-1.0/libgstpython.so"
		readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstpython.so" | grep -q 'libgstreamer-1.0'
		site=$(echo "$ROOT"/usr/lib/python3*/site-packages)
		test -f "$site/gi/overrides/Gst.py"
		ls "$site"/gi/overrides/_gi_gst*.so >/dev/null
		python3 -c '
import sys
sys.path.insert(0, sys.argv[1])
import gi.overrides
gi.overrides.__path__.insert(0, sys.argv[1] + "/gi/overrides")
gi.require_version("Gst", "1.0")
from gi.repository import Gst
Gst.init(None)
assert Gst.Fraction(30, 1).num == 30
' "$site"
	]])
	return true
end
