local version = ZOI.VERSION or "1.12.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the git tag, which needs a checkout).
local sha512 =
	"8a58732b7152b9ce551f484b8ed5d98c329108728234d895471323bd19251507af9dc47521273c3238a52fe6f2541ede9e1c13f0fbed50632e0890aea4dbc7ba"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's OpenVPN plugin, as Arch Linux builds it: the VPN
-- service (with the nm-openvpn user from its sysusers file and its
-- tmpfiles file), the libnm plugin, and the GTK 3 and GTK 4 editors
-- (--with-gtk4) and authentication dialog. The service runs OpenVPN
-- (@main/openvpn). Upstream has no tests beyond its build checks;
-- test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Arch's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (networkmanager-vpn-plugin-openvpn)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (networkmanager-openvpn)

metadata({
	name = "openvpn",
	repo = "core/networkmanager",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for OpenVPN",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-openvpn",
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
	replaces = { "@main/networkmanager-openvpn<=1.12.5" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-openvpn-service.name" },
			hints = { dnf = "NetworkManager-openvpn", pacman = "networkmanager-vpn-plugin-openvpn", apt = "network-manager-openvpn" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-openvpn-editor.so" },
			hints = { dnf = "NetworkManager-openvpn-gnome", pacman = "networkmanager-openvpn", apt = "network-manager-openvpn-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "openvpn", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-openvpn/" .. series .. "/NetworkManager-openvpn-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-openvpn/" .. series .. "/NetworkManager-openvpn-" .. version .. ".tar.xz",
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
					"zoi:@main/openvpn",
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
					"zoi:@main/openvpn",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libnma:gtk4",
					"zoi:@core/networkmanager/openvpn",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk3: GUI support (GTK 3)",
				},
			},
		},
	},
})

local src = "NetworkManager-openvpn-" .. version
-- The VPN service's files (Arch's networkmanager-vpn-plugin-openvpn);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-openvpn.so",
	"usr/lib/nm-openvpn-service*",
	"usr/lib/sysusers.d",
	"usr/lib/tmpfiles.d",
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-openvpn-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.openvpn" "$ROOT/usr/lib/NetworkManager/VPN/nm-openvpn-service.name"
			test -x "$ROOT/usr/lib/nm-openvpn-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-openvpn-service.conf"
			test ! -e "$ROOT/usr/lib/nm-openvpn-auth-dialog"
			grep -q 'nm-openvpn' "$ROOT/usr/lib/sysusers.d/nm-openvpn-sysusers.conf"
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-openvpn.so" | grep -q 'libnm\.so'
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-openvpn-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-openvpn-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-openvpn-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
