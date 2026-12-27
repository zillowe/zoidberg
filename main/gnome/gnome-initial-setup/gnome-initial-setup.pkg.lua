local version = ZOI.VERSION or "51.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "26e446e1e687027515a5acbcbed852fda8c5782565a83d45260e008a8c72652fad40cd5bff648c7146df35f41a051df6b5ccd320cacc2c9b02816f635438d347"
local major = version:match("^(%d+)")

-- GNOME's first-boot setup, as Arch Linux builds it: on a system without
-- users GDM starts it in its own session (a dynamic gnome-initial-setup
-- user, from usr/lib/sysusers.d, and a GNOME Shell mode) to pick the
-- language, keyboard layout (IBus input methods, tecla previews), Wi-Fi
-- (NetworkManager, libnma), privacy and location services (geoclue),
-- time zone (libgweather, geocode-glib), online accounts, the first user
-- account with its password (AccountsService, libpwquality, Kerberos
-- enterprise logins) and parental controls (malcontent's ui); after the
-- first login it runs again in the user's session for the per-user pages.
-- As Arch Linux, without WebKitGTK (-Dwebkitgtk=disabled: the privacy
-- policy page links out instead of embedding the policy). Upstream's tests
-- run in test() as Arch Linux runs them.

metadata({
	name = "gnome-initial-setup",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Helps you to set up your OS when you boot for the first time",
	website = "https://gitlab.gnome.org/GNOME/gnome-initial-setup",
	git = "https://gitlab.gnome.org/GNOME/gnome-initial-setup",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-initial-setup",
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
		hints = {
			dnf = "gnome-initial-setup",
			pacman = "gnome-initial-setup",
			apt = "gnome-initial-setup",
		},
	},
	tags = { "c", "gnome", "desktop", "setup", "first-boot" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-initial-setup/"
					.. major
					.. "/gnome-initial-setup-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-initial-setup/"
					.. major
					.. "/gnome-initial-setup-"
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
					"zoi:@core/json-glib:dev",
					"zoi:@core/krb5",
					"zoi:@core/libpwquality",
					"zoi:@core/libsecret",
					"zoi:@core/meson",
					"zoi:@core/networkmanager",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/accountsservice:dev",
					-- malcontent-ui-1.pc requires appstream.pc and flatpak.pc
					-- privately. malcontent:dev cannot depend on flatpak:dev,
					-- which depends on malcontent:dev itself.
					"zoi:@main/appstream:dev",
					"zoi:@main/flatpak:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/geoclue:dev",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/gdm:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/malcontent:dev",
					"zoi:@main/pango:dev",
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
			"zoi:@core/harfbuzz",
			"zoi:@core/json-glib",
			"zoi:@core/krb5",
			"zoi:@core/libpwquality",
			"zoi:@core/libsecret",
			"zoi:@core/networkmanager:libs",
			"zoi:@core/polkit",
			"zoi:@main/accountsservice",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/geoclue",
			"zoi:@main/geocode-glib",
			"zoi:@main/gnome/gdm",
			"zoi:@main/gnome/gdm:libgdm",
			"zoi:@main/gnome/gnome-control-center",
			"zoi:@main/gnome/gnome-desktop",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/libgweather-4",
			"zoi:@main/gnome/libnma:gtk4",
			"zoi:@main/gnome/tecla",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/ibus:libibus",
			"zoi:@main/malcontent",
			"zoi:@main/malcontent:libmalcontent",
			"zoi:@main/malcontent:ui",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-initial-setup-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dwebkitgtk=disabled",
			"-Dparental_controls=enabled",
			"-Dibus=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged setup
	-- program, its session, shell mode, user and the first-login pieces.
	sh.run([[
		meson test -C build --print-errorlogs
		test -x "$ROOT/usr/lib/gnome-initial-setup"
		test -x "$ROOT/usr/lib/gnome-initial-setup-copy-worker"
		test -f "$ROOT/usr/share/gnome-session/sessions/gnome-initial-setup.session"
		test -f "$ROOT/usr/share/gnome-shell/modes/initial-setup.json"
		test -f "$ROOT/usr/lib/sysusers.d/gnome-initial-setup.conf"
		ls "$ROOT"/usr/share/polkit-1/rules.d/20-gnome-initial-setup.rules >/dev/null
		readelf -d "$ROOT/usr/lib/gnome-initial-setup" | grep -q 'libmalcontent-ui-1'
		if readelf -d "$ROOT/usr/lib/gnome-initial-setup" | grep -q 'libwebkitgtk'; then
			exit 1
		fi
	]])
	return true
end
