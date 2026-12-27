local version = ZOI.VERSION or "49.6.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag, unsigned). The tarball carries the
-- gi-types submodule that Arch Linux checks out.
local sha512 =
	"a21b338a1035a7b75dfa5a45bf70152ea10702ad2e9b0c30895dda07e470194049e6bb2f5b20484e59b0548b59ccec35eba83688fc895394abc373f3db679001"
local series = version:match("^(%d+)")
-- TypeScript 7 removed baseUrl and the node10 module resolution that 49.6.1's
-- tsconfig.json uses. This patch (ours) switches to bundler resolution and
-- maps the gi-types module names with paths relative to tsconfig.json. Arch
-- Linux's TypeScript 6 patch keeps both and only silences the deprecation;
-- upstream's own fix (35361382) moved to the @girs npm packages, which an
-- offline build cannot fetch.
local patches = {
	"0001-tsconfig-Build-with-TypeScript-7.patch",
	"0002-Expect-errors-where-TypeScript-7-reports-them.patch",
}

-- Decibels, GNOME's audio player, as Arch Linux builds it: a GJS
-- application written in TypeScript (compiled at build time with TypeScript 7)
-- that plays with GStreamer (the base and good plugins; libav, bad and ugly
-- for more formats are optional), with Arch Linux's decibels launcher link.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/decibels/" .. series .. "/decibels-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/decibels/" .. series .. "/decibels-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "decibels",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Play audio files",
	website = "https://apps.gnome.org/Decibels/",
	git = "https://gitlab.gnome.org/GNOME/decibels",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Angelo Verlain, David Keller and the Decibels contributors",
		website = "https://gitlab.gnome.org/GNOME/decibels",
	},
	bins = { "decibels", "org.gnome.Decibels" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "decibels", pacman = "decibels", apt = "decibels" },
	},
	tags = { "typescript", "gjs", "gtk", "audio", "player", "desktop", "gnome" },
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
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gjs:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/typescript",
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
			"zoi:@main/gnome/gjs",
			"zoi:@main/graphene",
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
})

local src = "decibels-" .. version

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
	sh.run([[ln -s org.gnome.Decibels "$ROOT/usr/bin/decibels"]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry, AppStream
	-- and schema checks), then the staged files.
	meson.test("build")
	sh.run(
		[[
		test -x "$ROOT/usr/bin/org.gnome.Decibels"
		test "$(readlink "$ROOT/usr/bin/decibels")" = org.gnome.Decibels
		ls "$ROOT"/usr/share/org.gnome.Decibels/*.gresource >/dev/null
		test -f "$ROOT/usr/share/applications/org.gnome.Decibels.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Decibels.metainfo.xml"
	]]
	)
	return true
end
