local version = ZOI.VERSION or "1.2.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the git tag signed by David Woodhouse, which needs a
-- checkout).
local sha512 =
	"c61f5edee04475b013afbb91ba11e102cf4c925a0b2e16477473e0de9528d793121c1324f2c4d5ae03e0c8fb00dd9de444130c22e681f7a3408bc9a179ad7509"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's OpenConnect plugin (Cisco AnyConnect, GlobalProtect,
-- Pulse, Fortinet, F5 and Array SSL VPNs), as Arch Linux builds it: the
-- VPN service on libopenconnect (@main/openconnect), with the
-- nm-openconnect user Arch adds through a sysusers file, the libnm
-- plugin, and the GTK 3 and GTK 4 editors (--with-gtk4) and the
-- authentication dialog, which shows web (SAML) logins with WebKitGTK
-- for GTK 3 and keeps secrets through GCR 3 and libsecret. Upstream has
-- no tests beyond its build checks; test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Arch's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (networkmanager-vpn-plugin-openconnect)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (networkmanager-openconnect)

metadata({
	name = "openconnect",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for OpenConnect",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-openconnect",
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
	replaces = { "@main/networkmanager-openconnect<=1.2.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-openconnect-service.name" },
			hints = { dnf = "NetworkManager-openconnect", pacman = "networkmanager-vpn-plugin-openconnect", apt = "network-manager-openconnect" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-openconnect-editor.so" },
			hints = { dnf = "NetworkManager-openconnect-gnome", pacman = "networkmanager-openconnect", apt = "network-manager-openconnect-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "anyconnect", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-openconnect/" .. series .. "/NetworkManager-openconnect-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-openconnect/" .. series .. "/NetworkManager-openconnect-" .. version .. ".tar.xz",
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
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gcr:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/gnome/webkitgtk:gtk3-dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/openconnect:dev",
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
					"zoi:@main/openconnect",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@main/gnome/gcr",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@main/gnome/webkitgtk:gtk3",
					"zoi:@main/libsoup3",
					"zoi:@core/networkmanager/openconnect",
					"zoi:@main/openconnect",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-openconnect-" .. version
-- The VPN service's files (Arch's networkmanager-vpn-plugin-openconnect);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-openconnect.so",
	"usr/lib/nm-openconnect-service*",
	"usr/lib/sysusers.d",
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
	sh.run(
		[[
		# As Arch Linux: the service's user.
		install -d "$ROOT/usr/lib/sysusers.d"
		echo 'u! nm-openconnect - "NetworkManager OpenConnect"' \
			> "$ROOT/usr/lib/sysusers.d/networkmanager-openconnect.conf"
	]],
		{ SRC = src }
	)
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-openconnect-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.openconnect" "$ROOT/usr/lib/NetworkManager/VPN/nm-openconnect-service.name"
			test -x "$ROOT/usr/lib/nm-openconnect-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-openconnect-service.conf"
			test ! -e "$ROOT/usr/lib/nm-openconnect-auth-dialog"
			readelf -d "$ROOT/usr/lib/nm-openconnect-service-openconnect-helper" >/dev/null
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-openconnect-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-openconnect-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-openconnect-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
			readelf -d "$ROOT/usr/lib/nm-openconnect-auth-dialog" | grep -q 'libwebkit2gtk-4\.1'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
