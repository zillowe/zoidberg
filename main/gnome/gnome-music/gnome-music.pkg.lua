local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"bdd7668b8ec7e6b7248a1bc40b29264a027359905922b2f36e9061380672d9ecdb52e5ff0e92ba21918fe61b1bd6add2a8bdee41ff32643a6d4ebcb4b75e3f20"
local series = version:match("^(%d+)")
-- Upstream commit 8fb0076e (CoreGrilo initialised at startup, so a second
-- launch does not duplicate albums), which Arch Linux cherry-picks.
local patches = {
	"8fb0076e6f0deb877235ce8386f77436f6fb4bf5.patch",
}

-- GNOME Music, as Arch Linux builds gnome-music: a Python application
-- (PyGObject) that browses the Tracker 3 index (TinySPARQL, filled by
-- LocalSearch) through Grilo and its plugins, plays with GStreamer through
-- gst-python, shows cover art with libmediaart and glycin, with the user
-- help. Formats beyond the base and good plugins come from the optional
-- libav, bad and ugly plugin sets.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-music/" .. series .. "/gnome-music-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-music/" .. series .. "/gnome-music-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-music",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Music player and management application",
	website = "https://apps.gnome.org/Music/",
	git = "https://gitlab.gnome.org/GNOME/gnome-music",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Music contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-music",
	},
	bins = { "gnome-music" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-music", pacman = "gnome-music", apt = "gnome-music" },
	},
	tags = { "python", "gtk", "music", "player", "desktop", "gnome" },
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/appstream",
					-- py3cairo.pc requires it.
					"zoi:@main/cairo:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/grilo-plugins",
					"zoi:@main/gnome/grilo:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libmediaart:dev",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/pango:dev",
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
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@core/python",
			"zoi:@main/glycin",
			"zoi:@main/glycin:gtk4",
			"zoi:@main/gnome/grilo",
			"zoi:@main/gnome/grilo-plugins",
			"zoi:@main/gnome/libmediaart",
			"zoi:@main/gnome/localsearch",
			"zoi:@main/gnome/tinysparql",
			"zoi:@main/graphene",
			"zoi:@main/gstreamer/gst-python",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer/gst-plugins-good",
			"zoi:@main/gstreamer",
			"zoi:@main/libsoup3",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
		},
		optional = {
			"zoi:@main/gstreamer/gst-libav: extra media codecs",
			"zoi:@main/gstreamer/gst-plugins-bad: extra media codecs",
			"zoi:@main/gstreamer/gst-plugins-ugly: extra media codecs",
		},
	},
})

local src = "gnome-music-" .. version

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
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry, AppStream
	-- and schema checks), then the staged files.
	meson.test("build")
	sh.run(
		[[
		test -x "$ROOT/usr/bin/gnome-music"
		site=$(echo "$ROOT"/usr/lib/python3*/site-packages)
		test -f "$site/gnomemusic/application.py"
		python3 -c 'import sys; sys.path.insert(0, sys.argv[1]); import ast, pathlib; [ast.parse(p.read_text()) for p in pathlib.Path(sys.argv[1], "gnomemusic").rglob("*.py")]' "$site"
		ls "$ROOT"/usr/share/org.gnome.Music/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Music.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Music.metainfo.xml"
		test -f "$ROOT/usr/share/help/C/gnome-music/index.page"
	]]
	)
	return true
end
