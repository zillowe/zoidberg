local version = ZOI.VERSION or "50.1.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by kramo, which needs a checkout).
local sha512 =
	"c8f46f1b7aa7324d3bf50d57a16d6dd3260fe1a717201e326b11ed1757416bc0fa45feb5a846eb731b2481ee10cadacc342ef8538050d60086940f13d4f9dd94"
local series = version:match("^(%d+)")
-- Arch Linux's patches (from upstream merge requests).
local patches = {
	"showtime-new-window.patch",
	"showtime-multiple-open.patch",
	"showtime-subsequent-playback.patch",
	"showtime-fullscreen-control.patch",
	"showtime-double-click.patch",
}

-- Showtime, GNOME's video player, as Arch Linux builds it: a Python
-- application (PyGObject) that plays with GStreamer through gst-python and
-- the GTK 4 sink (gst-plugin-gtk4), with its modules byte-compiled as Arch
-- Linux does, and Arch Linux's five patches (a new window on activation,
-- autoplay only for a single video, playback of files opened later, window
-- controls hidden in full screen, double-click handling). Formats beyond the
-- base and good plugins come from the optional libav, bad and ugly plugin
-- sets.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/showtime/" .. series .. "/showtime-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/showtime/" .. series .. "/showtime-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "showtime",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Watch without distraction",
	website = "https://apps.gnome.org/Showtime/",
	git = "https://gitlab.gnome.org/GNOME/showtime",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "kramo and the Showtime contributors",
		website = "https://gitlab.gnome.org/GNOME/showtime",
	},
	bins = { "showtime" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "showtime", pacman = "showtime", apt = "showtime" },
	},
	tags = { "python", "gtk", "video", "player", "desktop", "gnome" },
	sources = sources,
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@core/python",
			"zoi:@main/gstreamer/gst-plugin-gtk4",
			"zoi:@main/graphene",
			"zoi:@main/gstreamer/gst-python",
			"zoi:@main/python/pygobject",
			"zoi:@main/gstreamer/gst-plugins-bad:libs",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer/gst-plugins-good",
			"zoi:@main/gstreamer",
		},
		optional = {
			"zoi:@main/gstreamer/gst-libav: extra media codecs",
			"zoi:@main/gstreamer/gst-plugins-bad: extra media codecs",
			"zoi:@main/gstreamer/gst-plugins-ugly: extra media codecs",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "showtime-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run([[
		python3 -m compileall -d /usr/lib "$ROOT/usr/lib"
		python3 -O -m compileall -d /usr/lib "$ROOT/usr/lib"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry, AppStream
	-- and schema checks), then the staged files.
	meson.test("build")
	sh.run(
		[[
		test -x "$ROOT/usr/bin/showtime"
		site=$(echo "$ROOT"/usr/lib/python3*/site-packages)
		test -f "$site/showtime/main.py"
		ls "$site"/showtime/__pycache__/*.pyc >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Showtime.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Showtime.metainfo.xml"
	]]
	)
	return true
end
