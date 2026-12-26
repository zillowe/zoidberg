local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Gentoo's Manifest (sha512).
-- GNOME publishes no signature for it (Arch Linux builds the git tag
-- signed by Lubomir Rintel, which needs a checkout).
local sha512 =
	"c802f79bfe5186448c8a3295740df84769d22900c27c8318b3c3c6927f8cb80dd08a45a9e100c8ba9e9b1774f5814b6b1cd668231dcfb89ab7661f9e08f153f9"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's vpnc plugin (Cisco VPN concentrators), as Arch Linux
-- builds it: the VPN service, the libnm plugin, and the GTK 3 and GTK 4
-- editors (--with-gtk4) and authentication dialog. The service runs
-- vpnc (@main/vpnc). Upstream has no tests beyond its build checks;
-- test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Arch's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (networkmanager-vpn-plugin-vpnc)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (networkmanager-vpnc)

metadata({
	name = "vpnc",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for vpnc",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-vpnc",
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
	replaces = { "@main/networkmanager-vpnc<=1.4.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-vpnc-service.name" },
			hints = { dnf = "NetworkManager-vpnc", pacman = "networkmanager-vpn-plugin-vpnc", apt = "network-manager-vpnc" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-vpnc-editor.so" },
			hints = { dnf = "NetworkManager-vpnc-gnome", pacman = "networkmanager-vpnc", apt = "network-manager-vpnc-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "ipsec", "cisco", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-vpnc/" .. series .. "/NetworkManager-vpnc-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-vpnc/" .. series .. "/NetworkManager-vpnc-" .. version .. ".tar.xz",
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
					"zoi:@core/libsecret",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/vpnc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/vpnc",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/vpnc",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-vpnc-" .. version
-- The VPN service's files (Arch's networkmanager-vpn-plugin-vpnc);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-vpnc.so",
	"usr/lib/nm-vpnc-service*",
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-vpnc-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.vpnc" "$ROOT/usr/lib/NetworkManager/VPN/nm-vpnc-service.name"
			test -x "$ROOT/usr/lib/nm-vpnc-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-vpnc-service.conf"
			test ! -e "$ROOT/usr/lib/nm-vpnc-auth-dialog"
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-vpnc.so" | grep -q 'libnm\.so'
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-vpnc-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-vpnc-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-vpnc-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
