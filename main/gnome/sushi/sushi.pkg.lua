local version = ZOI.VERSION or "51.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "00fcc24e94a402db0bcfa12748cab58fa6297d6dc9f57bd6c89b9805b9c14d7f4249fdce0652fac5c866bc2c19882c9531d5655284f11a9be56fb44366598764"
local major = version:match("^(%d+)")

-- GNOME's quick previewer for Files (the space bar in Files), as Arch Linux
-- builds it: a gjs program with its C helper library showing images
-- (glycin), audio and video (GStreamer), documents (Papers' libraries),
-- fonts (FreeType, HarfBuzz, FriBidi), text and source code (GtkSourceView)
-- and HTML (WebKitGTK 6.0, through its web process extension). OpenDocument previews through LibreOffice are
-- optional, as in Arch (LibreOffice is not packaged). Upstream's tests run
-- in test() as Arch Linux runs them.

metadata({
	name = "sushi",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A quick previewer for Nautilus",
	website = "https://gitlab.gnome.org/GNOME/sushi",
	git = "https://gitlab.gnome.org/GNOME/sushi",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cosimo Cecchi and the Sushi contributors",
		website = "https://gitlab.gnome.org/GNOME/sushi",
	},
	bins = { "sushi" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sushi" },
		hints = { dnf = "sushi", pacman = "sushi", apt = "gnome-sushi" },
	},
	tags = { "javascript", "gnome", "previewer", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/sushi/" .. major .. "/sushi-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/sushi/" .. major .. "/sushi-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/papers:dev",
					"zoi:@main/gnome/webkitgtk:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/freetype2",
			"zoi:@core/fribidi",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/harfbuzz",
			"zoi:@core/xorg/libx11",
			"zoi:@main/cairo",
			"zoi:@main/glycin",
			"zoi:@main/glycin:gtk4",
			"zoi:@main/gnome/gjs",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/gtksourceview5",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/papers",
			"zoi:@main/gnome/webkitgtk",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/pango",
		},
	},
})

local src = "sushi-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged program,
	-- its helper library and D-Bus service.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/bin/sushi"
		ls "$ROOT"/usr/lib/sushi/libsushi*.so* >/dev/null
		ls "$ROOT"/usr/lib/sushi/girepository-1.0/Sushi-*.typelib >/dev/null
		ls "$ROOT"/usr/share/dbus-1/services/org.gnome.NautilusPreviewer.service >/dev/null
	]])
	return true
end
