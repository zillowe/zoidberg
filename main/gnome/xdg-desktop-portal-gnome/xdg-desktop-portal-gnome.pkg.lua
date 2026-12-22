local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the libgxdp subproject Arch Linux
-- takes from git; the hash matches Fedora's sources file (sha512). Arch
-- checks the git tag's signature; the tarball itself is not signed.
local sha512 = "f86b26237d085b85d5833c9fbd22fe214f73ab574ad8f9f2f7a87f3e187663ffed508c4abcf81ebdca28dae68833f7a1b722399fffb1573f8fdf462bd218523b"
local major = version:match("^(%d+)")

-- The GNOME backend for xdg-desktop-portal, as Arch Linux builds it: the
-- account, app chooser, background and autostart, clipboard, dynamic
-- launcher, email, file chooser (Files' dialog), global shortcuts, input
-- capture, notification, print (with previews through Papers, optional),
-- remote desktop and screen cast (mutter), screenshot, settings,
-- wallpaper, USB, lockdown and access portals, with the systemd user unit
-- (gnome-session's gnome-portals.conf makes it GNOME's default portal, with
-- xdg-desktop-portal-gtk filling in the rest, as Arch). Upstream's tests run
-- in test().

metadata({
	name = "xdg-desktop-portal-gnome",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Backend implementation for xdg-desktop-portal for the GNOME desktop environment",
	website = "https://gitlab.gnome.org/GNOME/xdg-desktop-portal-gnome",
	git = "https://gitlab.gnome.org/GNOME/xdg-desktop-portal-gnome",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/xdg-desktop-portal-gnome",
	},
	bins = {},
	provides = { "xdg-desktop-portal-impl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "xdg-desktop-portal-gnome",
			pacman = "xdg-desktop-portal-gnome",
			apt = "xdg-desktop-portal-gnome",
		},
	},
	tags = { "c", "gnome", "portal", "flatpak", "desktop" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/xdg-desktop-portal-gnome/"
					.. major
					.. "/xdg-desktop-portal-gnome-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/xdg-desktop-portal-gnome/"
					.. major
					.. "/xdg-desktop-portal-gnome-"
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/graphene:dev",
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
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gnome-desktop",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			-- The file chooser.
			"zoi:@main/gnome/nautilus",
			"zoi:@main/graphene",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/xdg-desktop-portal",
			"zoi:@main/xdg-desktop-portal-gtk",
		},
		optional = {
			-- Print previews.
			"zoi:@main/gnome/papers",
		},
	},
})

local src = "xdg-desktop-portal-gnome-" .. version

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
	-- Upstream's tests, as Arch Linux runs them, then the staged backend,
	-- its portal description, D-Bus service and unit.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/lib/xdg-desktop-portal-gnome"
		test -f "$ROOT/usr/share/xdg-desktop-portal/portals/gnome.portal"
		test -f "$ROOT/usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.gnome.service"
		test -f "$ROOT/usr/lib/systemd/user/xdg-desktop-portal-gnome.service"
		grep -q 'org.freedesktop.impl.portal.FileChooser' "$ROOT/usr/share/xdg-desktop-portal/portals/gnome.portal"
	]])
	return true
end
