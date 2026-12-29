local version = ZOI.VERSION or "51.2.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the subprojects Arch Linux takes
-- from git (libgnome-volume-control and libgxdp); the hash matches Fedora's
-- sources file (sha512). Arch checks the git tag's signature; the tarball
-- itself is not signed.
local sha512 = "7219b0edbf9883bdc21898c8ce781fef4be41fbe354daa028ac5542b0e31ba717eab904ab955df1cd6443bdbf384881d07ef18a21541087ed0b46f3cbc2196d1"
local major = version:match("^(%d+)")

-- GNOME Settings, as Arch Linux builds it: every panel (Wi-Fi, network and
-- VPN through NetworkManager and libnma, mobile broadband through
-- ModemManager, Bluetooth, displays, sound (gvc on PipeWire's pulse
-- server), power (UPower, power-profiles-daemon), multitasking,
-- appearance and backgrounds (gnome-desktop's libgnome-bg), notifications,
-- search, online accounts, sharing (gnome-remote-desktop, gnome-user-share
-- and SSH, optional), privacy and location services (geoclue), wellbeing
-- and parental controls (malcontent), applications (Flatpak and Snap
-- permissions), printers (CUPS through cups-pk-helper and smbclient),
-- colour (colord and colord-gtk), keyboard and input sources (IBus,
-- tecla for layout previews), mouse and Wacom tablets, accessibility,
-- users (AccountsService, libpwquality, Kerberos enterprise logins), the
-- System panel (about, date and time, region and language, remote login,
-- users, device security through fwupd), the manual page and the
-- keyboard shortcut descriptions other GNOME modules install into.
-- Upstream's tests run on an Xvfb display and a session bus with
-- python-dbusmock's mock services, as Arch Linux's check(); test() also
-- checks the staged files.
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:        GNOME Settings [gnome-control-center]
--   keybindings: the keybinding ITS rules, directory and pkg-config file
--                [gnome-keybindings]

metadata({
	name = "gnome-control-center",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GNOME's main interface to configure various aspects of the desktop",
	long_description = [[
Settings is where GNOME is set up.

- Wi-Fi, networks and Bluetooth
- Displays, sound and power
- Mouse, touchpad, keyboard and printers
- Appearance, notifications and search
- Users, online accounts, privacy and accessibility
]],
	website = "https://apps.gnome.org/Settings/",
	git = "https://gitlab.gnome.org/GNOME/gnome-control-center",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-control-center",
	},
	sub_packages = { "main", "keybindings" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gnome-control-center" },
		keybindings = {},
	},
	sub_provides = {
		main = {},
		keybindings = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "gnome-control-center" },
			hints = {
				dnf = "gnome-control-center",
				pacman = "gnome-control-center",
				apt = "gnome-control-center",
			},
		},
	},
	tags = { "c", "gnome", "desktop", "settings", "gtk4" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-control-center/"
					.. major
					.. "/gnome-control-center-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-control-center/"
					.. major
					.. "/gnome-control-center-"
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
					"zoi:@core/docbook/xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/json-glib:dev",
					"zoi:@core/krb5",
					"zoi:@core/libgudev",
					"zoi:@core/libpwquality",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/modemmanager",
					"zoi:@core/networkmanager",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@main/accountsservice:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/blueprint-compiler",
					"zoi:@main/gnome/colord-gtk:dev",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gnome-bluetooth-3.0:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gnome-online-accounts:dev",
					"zoi:@main/gnome/gnome-settings-daemon:dev",
					"zoi:@main/gnome/gsound:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgtop:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/gnome/tecla",
					"zoi:@main/graphene:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/libwacom",
					"zoi:@main/malcontent:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/samba:smbclient",
					"zoi:@main/udisks2",
					"zoi:@main/upower:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/krb5",
					"zoi:@core/libgudev",
					"zoi:@core/libpwquality",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:glib2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sound-theme-freedesktop",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxi",
					"zoi:@main/accountsservice",
					"zoi:@main/bolt",
					"zoi:@main/cairo",
					"zoi:@main/colord:libs",
					"zoi:@main/cups/pk-helper",
					"zoi:@main/cups:libs",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/colord-gtk",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gnome-bluetooth-3.0",
					"zoi:@main/gnome/gnome-color-manager",
					"zoi:@main/gnome/gnome-control-center:keybindings",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gnome-online-accounts",
					"zoi:@main/gnome/gnome-online-accounts:libgoa",
					"zoi:@main/gnome/gnome-settings-daemon",
					"zoi:@main/gnome/gnome-shell",
					"zoi:@main/gnome/gsound",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/libgtop",
					"zoi:@main/gnome/libnma:gtk4",
					"zoi:@main/gnome/tecla",
					"zoi:@main/graphene",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/gstreamer/gst-plugins-good",
					"zoi:@main/ibus:libibus",
					"zoi:@main/libepoxy",
					"zoi:@main/libsoup3",
					"zoi:@main/libwacom",
					"zoi:@main/malcontent:libmalcontent",
					"zoi:@main/pango",
					"zoi:@main/samba:smbclient",
					"zoi:@main/udisks2",
					"zoi:@main/upower",
				},
				optional = {
					-- The device security panel.
					"zoi:@main/fwupd",
					-- Screen sharing.
					"zoi:@main/gnome/gnome-remote-desktop",
					-- WebDAV file sharing.
					"zoi:@main/gnome/gnome-user-share",
					-- Application permission control.
					"zoi:@main/malcontent",
					"zoi:@core/networkmanager",
					-- Remote login.
					"zoi:@core/openssh",
					"zoi:@main/power-profiles-daemon",
				},
			},
			keybindings = {},
		},
	},
	test = {
		required = {
			-- upstream's tests (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/python-dbusmock",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gnome-control-center-" .. version
local keybindings_files = {
	"usr/share/gettext/its/gnome-keybindings.*",
	"usr/share/gnome-control-center/keybindings",
	"usr/share/pkgconfig/gnome-keybindings.pc",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocumentation=true",
			"-Dlocation-services=enabled",
			"-Dmalcontent=true",
			"-Dtests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(keybindings_files)
	else
		files.keep(keybindings_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged
		-- program, its panels' desktop entries, the search provider, the
		-- polkit helpers and the manual page. The build environment runs
		-- no hooks, so its schemas are not compiled.
		main = [[
			export GSETTINGS_SCHEMA_DIR="$PWD/schemas"
			mkdir "$GSETTINGS_SCHEMA_DIR"
			glib-compile-schemas --targetdir="$GSETTINGS_SCHEMA_DIR" /usr/share/glib-2.0/schemas
			GTK_A11Y=none dbus-run-session xvfb-run -a -s '-nolisten local +iglx -noreset' \
				meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/gnome-control-center"
			test "$(ls "$ROOT"/usr/share/applications/gnome-*-panel.desktop | wc -l)" -ge 15
			test -f "$ROOT/usr/share/applications/org.gnome.Settings.desktop"
			test -x "$ROOT/usr/lib/gnome-control-center-search-provider"
			ls "$ROOT"/usr/share/polkit-1/actions/org.gnome.controlcenter.*.policy >/dev/null
			readelf -d "$ROOT/usr/bin/gnome-control-center" | grep -q 'libmalcontent-0'
			readelf -d "$ROOT/usr/bin/gnome-control-center" | grep -q 'libnma-gtk4'
			ls "$ROOT"/usr/share/man/man1/gnome-control-center.1* >/dev/null
		]],
		keybindings = [[
			test -f "$ROOT/usr/share/pkgconfig/gnome-keybindings.pc"
			ls "$ROOT"/usr/share/gnome-control-center/keybindings/*.xml >/dev/null
			ls "$ROOT"/usr/share/gettext/its/gnome-keybindings.its >/dev/null
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
