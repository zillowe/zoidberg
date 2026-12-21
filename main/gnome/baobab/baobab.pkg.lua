local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no tarball
-- signature (Arch Linux builds the git tag signed by Maximiliano Sandoval,
-- which needs a checkout).
local sha512 =
	"0318c2fc68aa54502f1500b35f44a6378341af189afda3b82e5231f67e079e6c7bd6dcb820254042d69cf211cbcd5db3ce694d61246a2d315dcc500ffa33c4f0"
local series = version:match("^(%d+)")

-- Disk Usage Analyzer (baobab), as Arch Linux builds it: Vala, GTK 4 and
-- libadwaita, the user help, and Arch Linux's patch that starts a scan's
-- root results empty (upstream issue #134).

metadata({
	name = "baobab",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A graphical directory tree analyzer",
	website = "https://apps.gnome.org/Baobab/",
	git = "https://gitlab.gnome.org/GNOME/baobab",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fabio Marzocca, Paolo Borelli and the Disk Usage Analyzer contributors",
		website = "https://gitlab.gnome.org/GNOME/baobab",
	},
	bins = { "baobab" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "baobab", pacman = "baobab", apt = "baobab" },
	},
	tags = { "vala", "gtk", "disk-usage", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/baobab/" .. series .. "/baobab-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/baobab/" .. series .. "/baobab-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-Scanner-Initialize-root-results-as-empty.patch" },
	},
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
					"zoi:@core/vala",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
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
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/graphene",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/librsvg",
			"zoi:@main/pango",
		},
	},
})

local src = "baobab-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Scanner-Initialize-root-results-as-empty.patch"]],
			{ SRC = src }
		)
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
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry and
	-- AppStream checks), then the staged files.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/bin/baobab"
		readelf -d "$ROOT/usr/bin/baobab" | grep -q 'libadwaita-1'
		test -f "$ROOT/usr/share/applications/org.gnome.baobab.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.baobab.metainfo.xml"
		test -f "$ROOT/usr/share/dbus-1/services/org.gnome.baobab.service"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/baobab/index.page"
	]])
	return true
end
