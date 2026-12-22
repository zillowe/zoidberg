local version = ZOI.VERSION or "51.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the libgnome-volume-control (gvc)
-- subproject Arch Linux takes from git; the hash matches Fedora's sources
-- file (sha512). GNOME publishes no signature for it (Arch builds the git
-- tag, unsigned).
local sha512 = "2e697359bcc875c6912d4a55ee41a402320cdea470e3ba64c3355ed4656e4862e38ab899bb19eab15ffc9735bc531a16d90d409df4d765b2a17c774bcc4258ca"
local major = version:match("^(%d+)")

-- The GNOME settings daemon, as Arch Linux builds it: every plugin
-- (accessibility settings, colour management through colord, date and time
-- with geoclue and geocode-glib, housekeeping, keyboard, media keys with the
-- volume control on PulseAudio/PipeWire and ALSA, power management through
-- UPower, printer notifications through CUPS, rfkill, screen sharing,
-- sharing, smartcard (p11-kit and GCR 4), sound, USB protection talking to
-- usbguard over D-Bus, WWAN through ModemManager, Xsettings for Xwayland
-- clients), with the systemd user units and
-- the Xwayland session script; the volume control library comes from the
-- gvc subproject (static). Upstream's tests (python-dbusmock) run in test()
-- as Arch Linux runs them.
--   main: the daemons, units, schemas, udev rules and translations
--   dev:  the header and pkg-config file other GNOME modules build against

metadata({
	name = "gnome-settings-daemon",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNOME Settings Daemon",
	website = "https://gitlab.gnome.org/GNOME/gnome-settings-daemon",
	git = "https://gitlab.gnome.org/GNOME/gnome-settings-daemon",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-settings-daemon",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		dev = {},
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
			hints = {
				dnf = "gnome-settings-daemon",
				pacman = "gnome-settings-daemon",
				apt = "gnome-settings-daemon",
			},
		},
	},
	tags = { "c", "daemon", "gnome", "desktop", "settings" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-settings-daemon/"
					.. major
					.. "/gnome-settings-daemon-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-settings-daemon/"
					.. major
					.. "/gnome-settings-daemon-"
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/docbook-xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libcanberra",
					"zoi:@core/libgudev",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/modemmanager",
					"zoi:@core/networkmanager",
					"zoi:@core/ninja",
					"zoi:@core/p11-kit",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/geoclue:dev",
					"zoi:@main/geocode-glib:dev",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libgweather-4:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libnotify:dev",
					"zoi:@main/upower:dev",
					-- The USB protection plugin's D-Bus interface.
					"zoi:@main/usbguard:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/python-dbusmock",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/bash",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libcanberra",
					"zoi:@core/libgudev",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/p11-kit",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:glib2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxfixes",
					"zoi:@main/colord:libs",
					"zoi:@main/cups:libs",
					"zoi:@main/dconf",
					"zoi:@main/geoclue",
					"zoi:@main/geocode-glib",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libgweather-4",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/libnotify",
					-- A PulseAudio server: PipeWire's pulse service on
					-- ZoiOS (Arch's pulse-native-provider).
					"zoi:@main/pipewire",
					"zoi:@main/upower",
				},
				optional = {
					"zoi:@main/usbguard",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gnome-settings-daemon",
				},
			},
		},
	},
})

local src = "gnome-settings-daemon-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (python-dbusmock), as Arch Linux runs them,
		-- then the staged plugins and their user units.
		main = [[
			meson test -C build --print-errorlogs
			for p in a11y-settings color datetime housekeeping keyboard \
				media-keys power print-notifications rfkill screensaver-proxy \
				sharing smartcard sound usb-protection wwan xsettings; do
				test -x "$ROOT/usr/lib/gsd-$p"
			done
			ls "$ROOT"/usr/lib/systemd/user/org.gnome.SettingsDaemon.*.target >/dev/null
			test -f "$ROOT/usr/lib/systemd/user/org.gnome.SettingsDaemon.UsbProtection.service"
			ls "$ROOT"/usr/share/glib-2.0/schemas/org.gnome.settings-daemon.*.xml >/dev/null
			test -f "$ROOT/etc/xdg/Xwayland-session.d/00-xrdb"
		]],
		dev = [[
			ls "$ROOT"/usr/include/gnome-settings-daemon-*/gnome-settings-daemon/gsd-enums.h >/dev/null
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-settings-daemon)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
