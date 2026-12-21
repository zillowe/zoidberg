local version = ZOI.VERSION or "3.36.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"333f0ee7dcef19ceb960af2dfcf3ff50dd4a0b2f7eace04dea8f258a28df433b397caeafd47667565f0ade11b4de384886234f54ebc50d5284774fb40aca78de"
local series = version:match("^(%d+%.%d+)")

-- GNOME Color Manager, as Arch Linux builds gnome-color-manager: the colour
-- profile viewer (gcm-viewer), importer, picker and inspector for colord,
-- their man pages (docbook2man) and the user help. Upstream's self-test
-- opens GTK 3 windows, so it runs under Xvfb on a session bus, as Arch
-- Linux's check(); test() also checks the staged files.

metadata({
	name = "gnome-color-manager",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Color profile manager for the GNOME desktop",
	website = "https://gitlab.gnome.org/GNOME/gnome-color-manager",
	git = "https://gitlab.gnome.org/GNOME/gnome-color-manager",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the GNOME Color Manager contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-color-manager",
	},
	bins = { "gcm-import", "gcm-inspect", "gcm-picker", "gcm-viewer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-color-manager", pacman = "gnome-color-manager", apt = "gnome-color-manager" },
	},
	tags = { "c", "gtk", "color", "icc", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-color-manager/"
					.. series
					.. "/gnome-color-manager-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-color-manager/"
					.. series
					.. "/gnome-color-manager-"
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
					"zoi:@core/docbook-sgml",
					"zoi:@core/docbook-utils",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/lcms2:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl/sgmls",
					"zoi:@core/pkgconf",
					"zoi:@main/colord:dev",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/lcms2",
			"zoi:@main/cairo",
			"zoi:@main/colord",
			"zoi:@main/colord:libs",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- the self-test's session bus and display (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gnome-color-manager-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's self-test, as Arch Linux's check().
	sh.run([[
		dbus-run-session xvfb-run -a -s '-nolisten local' \
			meson test -C build --print-errorlogs
	]])
	sh.run([[
		for b in gcm-import gcm-inspect gcm-picker gcm-viewer; do
			test -x "$ROOT/usr/bin/$b"
			test -f "$ROOT/usr/share/man/man1/$b.1"
		done
		readelf -d "$ROOT/usr/bin/gcm-viewer" | grep -q 'libcolord'
		readelf -d "$ROOT/usr/bin/gcm-viewer" | grep -q 'liblcms2'
		for d in org.gnome.ColorProfileViewer gcm-picker gcm-import; do
			desktop-file-validate "$ROOT/usr/share/applications/$d.desktop"
		done
		test -f "$ROOT/usr/share/help/C/gnome-color-manager/color-import-linux.page"
	]])
	return true
end
