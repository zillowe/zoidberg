local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "558e6e9d14cabb5f70d9c0de973c6f862daf2ed903516883ffeb21b515d711a41ec41fdad71a48cb80c170c6d46cfe107c0f9a454bbf56773c8010c9720fa3fb"
local major = version:match("^(%d+)")

-- The extensions GNOME ships with GNOME Shell, as Arch Linux builds them:
-- every extension (-Dextension_set=all: Apps Menu, Places Status
-- Indicator, Window List, Launch New Instance, Auto Move Windows, Drive
-- Menu, Native Window Placement, Screenshot Window Sizer, Status Icons,
-- System Monitor, User Themes, Windows Navigator, Workspace Indicator, Light
-- Style) and the GNOME Classic session built from them (-Dclassic_mode=true:
-- its Wayland session file, shell mode and gnome-session definition).
-- The Apps Menu extension reads menus through gnome-menus and System Monitor
-- uses libgtop: optional, as in Arch. Upstream's tests (the extension
-- metadata and schemas) run in test().

metadata({
	name = "gnome-shell-extensions",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Extensions for GNOME shell, including classic mode",
	website = "https://gitlab.gnome.org/GNOME/gnome-shell-extensions",
	git = "https://gitlab.gnome.org/GNOME/gnome-shell-extensions",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Florian Müllner and the GNOME Shell Extensions contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-shell-extensions",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-shell-extension-common", pacman = "gnome-shell-extensions" },
	},
	tags = { "javascript", "gnome", "desktop", "shell", "extensions" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-shell-extensions/"
					.. major
					.. "/gnome-shell-extensions-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-shell-extensions/"
					.. major
					.. "/gnome-shell-extensions-"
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
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/dconf",
			"zoi:@main/gnome/gnome-shell",
		},
		optional = {
			-- The Apps Menu extension.
			"zoi:@main/gnome/gnome-menus",
			-- The System Monitor extension.
			"zoi:@main/gnome/libgtop",
		},
	},
})

local src = "gnome-shell-extensions-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dextension_set=all",
			"-Dclassic_mode=true",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged
	-- extensions and the GNOME Classic session.
	sh.run([[
		meson test -C build --print-errorlogs
		d="$ROOT/usr/share/gnome-shell/extensions"
		for e in apps-menu auto-move-windows drive-menu launch-new-instance \
			light-style native-window-placement places-menu screenshot-window-sizer \
			status-icons system-monitor user-theme window-list windowsNavigator \
			workspace-indicator; do
			test -f "$d/$e@gnome-shell-extensions.gcampax.github.com/metadata.json"
		done
		grep -q "\"$MAJOR\"" "$d/apps-menu@gnome-shell-extensions.gcampax.github.com/metadata.json"
		test -f "$ROOT/usr/share/wayland-sessions/gnome-classic.desktop"
		test -f "$ROOT/usr/share/gnome-shell/modes/classic.json"
		test -f "$ROOT/usr/share/gnome-session/sessions/gnome-classic.session"
	]], { MAJOR = major })
	return true
end
