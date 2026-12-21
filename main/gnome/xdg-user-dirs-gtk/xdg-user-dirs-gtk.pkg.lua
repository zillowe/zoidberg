local version = ZOI.VERSION or "0.16"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "e491931b53480fcf067eb4077a1c547b196f27bf37d3ab56cf6849345c24b66af1d2d58c0b4818c144ad062cab47cbff951f547f27b5b574fde19c0d1eacfd19"

-- The GTK companion of xdg-user-dirs, as Arch Linux builds it: at login
-- (an autostart entry) it creates the user's standard folders and, after a
-- language change, offers to rename them to the new locale; Files bookmarks
-- them. With Arch Linux's patch showing the autostart entry in more
-- desktops (patches/0001). Upstream's tests run in test().

metadata({
	name = "xdg-user-dirs-gtk",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Creates user dirs and asks to relocalize them",
	website = "https://gitlab.gnome.org/GNOME/xdg-user-dirs-gtk",
	git = "https://gitlab.gnome.org/GNOME/xdg-user-dirs-gtk",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Larsson and the GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/xdg-user-dirs-gtk",
	},
	bins = { "xdg-user-dirs-gtk-update" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xdg-user-dirs-gtk-update" },
		hints = { dnf = "xdg-user-dirs-gtk", pacman = "xdg-user-dirs-gtk", apt = "xdg-user-dirs-gtk" },
	},
	tags = { "c", "gnome", "desktop", "xdg" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/xdg-user-dirs-gtk/"
					.. version
					.. "/xdg-user-dirs-gtk-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/xdg-user-dirs-gtk/"
					.. version
					.. "/xdg-user-dirs-gtk-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-desktop-Show-in-more-environments.patch" },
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/xdg-user-dirs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/xdg-user-dirs",
		},
	},
})

local src = "xdg-user-dirs-gtk-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../0001-desktop-Show-in-more-environments.patch]], { SRC = src })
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
	-- Upstream's tests, then the staged program and its autostart entry.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/bin/xdg-user-dirs-gtk-update"
		grep -q '^OnlyShowIn=GNOME;' "$ROOT/etc/xdg/autostart/user-dirs-update-gtk.desktop"
	]])
	return true
end
