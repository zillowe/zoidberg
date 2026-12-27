local version = ZOI.VERSION or "1.2.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the git tag signed by Lubomir Rintel, which needs a
-- checkout).
local sha512 =
	"da6619ba637dd38dda6584c2bd0ed03763ceedcc573f5730517a2c1013a2e0a83d743c1ad332cd42fe658b6bcd601bd4c3bed2d54d5a64bebb16528d73a3f00b"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's PPTP plugin, as Arch Linux builds it: the VPN
-- service and its pppd plugin (for the installed ppp's plugin
-- directory) driving pptp (@core/pptpclient), the libnm plugin, and
-- the GTK 3 and GTK 4 editors (--with-gtk4) and authentication dialog.
-- Upstream has no tests beyond its build checks; test() checks the
-- staged files.
-- Split as Arch Linux splits its official VPN plugins (Arch's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (networkmanager-vpn-plugin-pptp)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (networkmanager-pptp)

metadata({
	name = "pptp",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for PPTP",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-pptp",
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
	replaces = { "@main/networkmanager-pptp<=1.2.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-pptp-service.name" },
			hints = { dnf = "NetworkManager-pptp", pacman = "networkmanager-vpn-plugin-pptp", apt = "network-manager-pptp" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-pptp-editor.so" },
			hints = { dnf = "NetworkManager-pptp-gnome", pacman = "networkmanager-pptp", apt = "network-manager-pptp-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "pptp", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-pptp/" .. series .. "/NetworkManager-pptp-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-pptp/" .. series .. "/NetworkManager-pptp-" .. version .. ".tar.xz",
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
					"zoi:@core/ppp",
					"zoi:@core/pptpclient",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/ppp",
					"zoi:@core/pptpclient",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/pptp",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-pptp-" .. version
-- The VPN service's files (Arch's networkmanager-vpn-plugin-pptp);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-pptp.so",
	"usr/lib/nm-pptp-service",
	"usr/lib/pppd",
	"usr/share/dbus-1",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			# The pppd plugin goes to the installed ppp's plugin directory.
			cd "$SRC"
			./configure --prefix=/usr --sysconfdir=/etc \
				--localstatedir=/var \
				--libexecdir=/usr/lib \
				--disable-static \
				--with-gtk4 \
				--with-pppd-plugin-dir="$(pkg-config --variable=plugindir pppd)"
		]],
			{ SRC = src }
		)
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-pptp-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.pptp" "$ROOT/usr/lib/NetworkManager/VPN/nm-pptp-service.name"
			test -x "$ROOT/usr/lib/nm-pptp-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-pptp-service.conf"
			test ! -e "$ROOT/usr/lib/nm-pptp-auth-dialog"
			ls "$ROOT"/usr/lib/pppd/*/nm-pptp-pppd-plugin.so >/dev/null
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-pptp-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-pptp-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-pptp-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
