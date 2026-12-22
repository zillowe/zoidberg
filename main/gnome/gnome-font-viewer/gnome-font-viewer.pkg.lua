local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"402c8f7af3ea013edd6729c7af86bb2d392240cc23b54f98b470c86fa4ce7f179a3ca827ba895d37a9910380b11f279e51ed0b410fa2e7932a7063022cb07998"
local series = version:match("^(%d+)")

-- GNOME Fonts, as Arch Linux builds gnome-font-viewer: the font viewer and
-- installer (HarfBuzz shaping, FriBidi, fontconfig) and the font
-- thumbnailer the file manager uses.

metadata({
	name = "gnome-font-viewer",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A font viewer utility for GNOME",
	website = "https://apps.gnome.org/FontViewer/",
	git = "https://gitlab.gnome.org/GNOME/gnome-font-viewer",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cosimo Cecchi and the GNOME Fonts contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-font-viewer",
	},
	bins = { "gnome-font-viewer", "gnome-thumbnail-font" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-font-viewer", pacman = "gnome-font-viewer", apt = "gnome-font-viewer" },
	},
	tags = { "c", "gtk", "fonts", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-font-viewer/"
					.. series
					.. "/gnome-font-viewer-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-font-viewer/"
					.. series
					.. "/gnome-font-viewer-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fontconfig",
			"zoi:@core/freetype2",
			"zoi:@core/fribidi",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/harfbuzz",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/cairo",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-font-viewer-" .. version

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
	-- Upstream's tests (as Arch Linux's check(): the AppStream check), then
	-- the staged files.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/bin/gnome-font-viewer"
		readelf -d "$ROOT/usr/bin/gnome-font-viewer" | grep -q 'libadwaita-1'
		readelf -d "$ROOT/usr/bin/gnome-font-viewer" | grep -q 'libharfbuzz'
		test -x "$ROOT/usr/bin/gnome-thumbnail-font"
		grep -q '^Exec=gnome-thumbnail-font ' \
			"$ROOT/usr/share/thumbnailers/gnome-font-viewer.thumbnailer"
		desktop-file-validate "$ROOT/usr/share/applications/org.gnome.font-viewer.desktop"
		test -f "$ROOT/usr/share/dbus-1/services/org.gnome.font-viewer.service"
		test -f "$ROOT/usr/share/metainfo/org.gnome.font-viewer.metainfo.xml"
	]])
	return true
end
