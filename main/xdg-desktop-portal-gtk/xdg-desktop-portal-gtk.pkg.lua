local version = ZOI.VERSION or "1.15.3"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Alpine Linux's APKBUILD and Fedora's sources file (sha512). Upstream
-- signs nothing (Arch Linux builds the git tag).
local sha512 =
	"38a94ace605f95af74a2edd4cf9f52124b1f0e46612a3484d1fb51289ee27015077fa9f4cc75cfa48792101500ce8e0d62761d71ef4d4791837599352e2a81a0"

-- The GTK 3 implementation of the desktop portals (file chooser, app
-- chooser, print, notifications, settings, lockdown, ...), the fallback
-- backend of both desktops, as Arch Linux builds it, with the
-- gtk-portals.conf Arch Linux adds so xdg-desktop-portal 1.18 and later
-- picks it when no desktop-specific configuration applies. The wallpaper
-- portal stays off, as in Arch Linux (it needs gnome-desktop). Evince
-- previews print jobs when installed (GNOME layer).

metadata({
	name = "xdg-desktop-portal-gtk",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A backend implementation for xdg-desktop-portal using GTK",
	website = "https://github.com/flatpak/xdg-desktop-portal-gtk",
	git = "https://github.com/flatpak/xdg-desktop-portal-gtk",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The xdg-desktop-portal-gtk contributors",
		website = "https://github.com/flatpak/xdg-desktop-portal-gtk",
	},
	provides = { "xdg-desktop-portal-impl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "xdg-desktop-portal-gtk", pacman = "xdg-desktop-portal-gtk", apt = "xdg-desktop-portal-gtk" },
	},
	tags = { "c", "dbus", "desktop", "portal", "gtk" },
	sources = {
		{
			url = "https://github.com/flatpak/xdg-desktop-portal-gtk/releases/download/"
				.. version
				.. "/xdg-desktop-portal-gtk-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/xdg-desktop-portal",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fontconfig",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/xdg-desktop-portal",
		},
	},
})

local src = "xdg-desktop-portal-gtk-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dwallpaper=disabled",
			"-Dsettings=enabled",
			"-Dappchooser=enabled",
			"-Dlockdown=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	-- As Arch Linux: the fallback portals.conf, so xdg-desktop-portal picks
	-- this backend when no desktop-specific one is configured.
	sh.run([[
		install -Dm644 /dev/stdin "$ROOT/usr/share/xdg-desktop-portal/gtk-portals.conf" <<'END'
[preferred]
default=gtk
END
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged backend.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/lib/xdg-desktop-portal-gtk"
		readelf -d "$ROOT/usr/lib/xdg-desktop-portal-gtk" | grep -q 'libgtk-3'
		grep -q '^Interfaces=.*org.freedesktop.impl.portal.FileChooser' \
			"$ROOT/usr/share/xdg-desktop-portal/portals/gtk.portal"
		grep -q '^default=gtk$' "$ROOT/usr/share/xdg-desktop-portal/gtk-portals.conf"
		test -f "$ROOT/usr/lib/systemd/user/xdg-desktop-portal-gtk.service"
		test -f "$ROOT/usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.gtk.service"
	]])
	return true
end
