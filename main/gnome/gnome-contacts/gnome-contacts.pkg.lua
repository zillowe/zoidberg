local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by Niels De Graef, which needs a
-- checkout).
local sha512 =
	"0919d28c9888e6dc5fe0e2900d225bed4e62304f38c83ab45663b94e360b798116a2bcd51d9b21e8e8a6910486e62d974d3515618becaf93ca26187bad14616a"
local series = version:match("^(%d+)")

-- GNOME Contacts, as Arch Linux builds gnome-contacts: contacts from
-- Evolution Data Server aggregated with folks, GNOME Online Accounts,
-- avatars loaded with glycin and taken with the camera through the portal
-- (libportal, GStreamer with the GTK 4 sink and PipeWire source), QR codes
-- to share contacts (qrencode), the GNOME Shell search provider and the man
-- page (DocBook XSL).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-contacts/" .. series .. "/gnome-contacts-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-contacts/" .. series .. "/gnome-contacts-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}

metadata({
	name = "gnome-contacts",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Contacts Manager for GNOME",
	website = "https://apps.gnome.org/Contacts/",
	git = "https://gitlab.gnome.org/GNOME/gnome-contacts",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Niels De Graef and the GNOME Contacts contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-contacts",
	},
	bins = { "gnome-contacts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-contacts", pacman = "gnome-contacts", apt = "gnome-contacts" },
	},
	tags = { "vala", "gtk", "contacts", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/qrencode",
					"zoi:@core/vala",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/evolution-data-server:dev",
					"zoi:@main/gnome/folks:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgee:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libportal:dev",
					"zoi:@main/libportal:gtk4",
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
			"zoi:@core/gcc:libgcc",
			"zoi:@core/qrencode",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/glycin",
			"zoi:@main/glycin:gtk4",
			"zoi:@main/gnome/evolution-data-server",
			"zoi:@main/gnome/folks",
			"zoi:@main/gnome/gnome-online-accounts",
			"zoi:@main/gnome/gnome-online-accounts:libgoa",
			"zoi:@main/gstreamer/gst-plugin-gtk4",
			"zoi:@main/gnome/libgee",
			"zoi:@main/gstreamer/gst-plugins-base",
			"zoi:@main/gstreamer",
			"zoi:@main/libportal",
			"zoi:@main/libportal:gtk4",
			"zoi:@main/pango",
			"zoi:@main/pipewire:gst-plugin",
		},
	},
})

local src = "gnome-contacts-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcamera=true",
			"-Dgoa=true",
			"-Dmanpage=true",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the vCard and contact model
	-- tests and the desktop entry and AppStream checks), then the staged
	-- files.
	meson.test("build")
	sh.run(
		[[
		bin="$ROOT/usr/bin/gnome-contacts"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libfolks'
		readelf -d "$bin" | grep -q 'libqrencode'
		readelf -d "$bin" | grep -q 'libgoa-1.0'
		test -x "$ROOT/usr/lib/gnome-contacts-search-provider"
		test -f "$ROOT/usr/share/man/man1/gnome-contacts.1"
		test -f "$ROOT/usr/share/applications/org.gnome.Contacts.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Contacts.metainfo.xml"
		test -f "$ROOT/usr/share/gnome-shell/search-providers/org.gnome.Contacts.search-provider.ini"
	]]
	)
	return true
end
