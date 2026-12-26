local version = ZOI.VERSION or "1.2.31"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it.
local sha512 =
	"f4d810f3453a06c37bbd5cbdc89e9b623acd8bd0ea8dfb197c0b1df747857a364c45b27914f5037adc79450894bd8e17a5fa0c7eb4c3469e990a639c91a0b746"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's Libreswan plugin (IKEv1/IKEv2 IPsec), built as
-- Arch Linux's (AUR) networkmanager-libreswan: the VPN service and its
-- helper (libnl), the libnm plugin, the GTK 3 editor and the
-- authentication dialog. Differences from the AUR package: the GTK 4
-- editor is built too (--with-gtk4, as Fedora), for GNOME Settings, and
-- the service goes to /usr/lib like Arch's official VPN plugins (the
-- AUR uses /usr/lib/NetworkManager). The service runs Libreswan
-- (@main/libreswan). Upstream's tests need a running NetworkManager;
-- test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Fedora's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (NetworkManager-libreswan)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (NetworkManager-libreswan-gnome)

metadata({
	name = "libreswan",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for Libreswan",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-libreswan",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NetworkManager contributors",
		website = "https://networkmanager.dev/",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-libreswan<=1.2.31" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-libreswan-service.name" },
			hints = { dnf = "NetworkManager-libreswan", apt = "network-manager-libreswan" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-libreswan-editor.so" },
			hints = { dnf = "NetworkManager-libreswan-gnome", apt = "network-manager-libreswan-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "ipsec", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-libreswan/" .. series .. "/NetworkManager-libreswan-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-libreswan/" .. series .. "/NetworkManager-libreswan-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/intltool",
					"zoi:@core/libnl",
					"zoi:@core/libsecret",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libnma:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libnl",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/libreswan",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/libreswan",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-libreswan-" .. version
-- The VPN service's files (Fedora's NetworkManager-libreswan);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-libreswan.so",
	"usr/lib/nm-libreswan-service*",
	"usr/share/dbus-1",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--disable-static",
			"--with-gtk4",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src, { "dbusservicedir=/usr/share/dbus-1/system.d" })
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.keep(plugin_files)
	elseif sub == "gnome" then
		files.remove(plugin_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-libreswan-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.libreswan" "$ROOT/usr/lib/NetworkManager/VPN/nm-libreswan-service.name"
			test -x "$ROOT/usr/lib/nm-libreswan-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-libreswan-service.conf"
			test ! -e "$ROOT/usr/lib/nm-libreswan-auth-dialog"
			test -x "$ROOT/usr/lib/nm-libreswan-service-helper"
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-libreswan-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-libreswan-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-libreswan-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
