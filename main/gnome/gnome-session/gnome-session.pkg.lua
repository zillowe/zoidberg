local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "b3360cadae6ca773eeeaeebad78e6e25dddd5e3e1ce11628227eaa3955db7b2a0be2e25368fc86a7a75883552d88f0c090e2561abc276b0c88e3fc428345fe37"
local major = version:match("^(%d+)")

-- The GNOME session manager, as Arch Linux builds it: gnome-session with
-- its systemd user targets (the session runs as systemd user units), the
-- GNOME Wayland session file, the gnome-session-inhibit, -quit and -ctl
-- tools, the portal configuration for GNOME sessions (gnome-portals.conf),
-- the default MIME application list (gnome-mimeapps.list, Arch's
-- gnome-mimeapps), the D-Bus interface documentation (DocBook) and the
-- manual pages (xmlto). Upstream's tests run in test() as Arch
-- Linux runs them. The secrets service comes from gnome-keyring (optional,
-- as in Arch).

metadata({
	name = "gnome-session",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The GNOME Session Handler",
	website = "https://gitlab.gnome.org/GNOME/gnome-session",
	git = "https://gitlab.gnome.org/GNOME/gnome-session",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-session",
	},
	bins = { "gnome-session", "gnome-session-inhibit", "gnome-session-quit" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gnome-session" },
		hints = { dnf = "gnome-session", pacman = "gnome-session", apt = "gnome-session-bin" },
	},
	tags = { "c", "gnome", "desktop", "session", "systemd" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-session/"
					.. major
					.. "/gnome-session-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-session/"
					.. major
					.. "/gnome-session-"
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/xmlto",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gnome-desktop",
			"zoi:@main/gnome/xdg-desktop-portal-gnome",
			"zoi:@main/gsettings-desktop-schemas",
		},
		optional = {
			-- The secrets service.
			"zoi:@main/gnome/gnome-keyring",
		},
	},
})

local src = "gnome-session-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocbook=true", "-Dman=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged session
	-- manager, its targets and the GNOME session definition.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/bin/gnome-session"
		test -x "$ROOT/usr/lib/gnome-session-ctl"
		test -f "$ROOT/usr/share/gnome-session/sessions/gnome.session"
		test -f "$ROOT/usr/share/wayland-sessions/gnome.desktop"
		test -f "$ROOT/usr/lib/systemd/user/gnome-session.target"
		test -f "$ROOT/usr/share/applications/gnome-mimeapps.list"
		test -f "$ROOT/usr/share/xdg-desktop-portal/gnome-portals.conf"
		ls "$ROOT"/usr/share/man/man1/gnome-session.1* >/dev/null
		ls "$ROOT"/usr/share/doc/gnome-session/html/*.html >/dev/null
	]])
	return true
end
