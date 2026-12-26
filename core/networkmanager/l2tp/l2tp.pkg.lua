local version = ZOI.VERSION or "1.52.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file and Gentoo's Manifest (sha512). Upstream signs
-- nothing; Arch Linux builds the git tag.
local sha512 =
	"73974778001fbe3cb34d8a413a19664a4b4e2b4e0b1af171e74fd8a868c0b2d062c85e36f648264b878bce364246eb72c33cbe488cd4e6aa1279b925b649f072"

-- NetworkManager's L2TP plugin (L2TP over IPsec), as Arch Linux builds
-- it: the VPN service and its pppd plugin (for the installed ppp's
-- plugin directory) driving xl2tpd (@main/xl2tpd) and, for IPsec,
-- strongSwan or Libreswan, the libnm plugin, and the GTK 3 and GTK 4
-- editors (--with-gtk4) and authentication dialog (NSS and OpenSSL for
-- certificates). Upstream has no tests beyond its build checks; test()
-- checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Arch's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (networkmanager-vpn-plugin-l2tp)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (networkmanager-l2tp)

metadata({
	name = "l2tp",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for L2TP",
	website = "https://github.com/nm-l2tp/NetworkManager-l2tp/wiki",
	git = "https://github.com/nm-l2tp/NetworkManager-l2tp",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Douglas Kosovic and the NetworkManager-l2tp contributors",
		website = "https://github.com/nm-l2tp/NetworkManager-l2tp",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-l2tp<=1.52.6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-l2tp-service.name" },
			hints = { dnf = "NetworkManager-l2tp", pacman = "networkmanager-vpn-plugin-l2tp", apt = "network-manager-l2tp" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-l2tp-editor.so" },
			hints = { dnf = "NetworkManager-l2tp-gnome", pacman = "networkmanager-l2tp", apt = "network-manager-l2tp-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "l2tp", "ipsec", "gtk", "network" },
	sources = {
		{
			url = "https://github.com/nm-l2tp/NetworkManager-l2tp/releases/download/"
				.. version
				.. "/NetworkManager-l2tp-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/ppp",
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
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@core/ppp",
					"zoi:@main/xl2tpd",
				},
				optional = {
					"zoi:@main/strongswan: IPsec support",
					"zoi:@main/libreswan: IPsec support",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@core/openssl",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libnma:gtk4",
					"zoi:@core/networkmanager/l2tp",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk3: GUI support (GTK 3)",
				},
			},
		},
	},
})

local src = "NetworkManager-l2tp-" .. version
-- The VPN service's files (Arch's networkmanager-vpn-plugin-l2tp);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-l2tp.so",
	"usr/lib/nm-l2tp-service",
	"usr/lib/pppd",
	"usr/share/dbus-1",
	"usr/share/doc",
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
	sh.run(
		[[
		install -Dm644 "$SRC/NEWS" -t "$ROOT/usr/share/doc/networkmanager-l2tp"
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-l2tp-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.l2tp" "$ROOT/usr/lib/NetworkManager/VPN/nm-l2tp-service.name"
			test -x "$ROOT/usr/lib/nm-l2tp-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-l2tp-service.conf"
			test ! -e "$ROOT/usr/lib/nm-l2tp-auth-dialog"
			ls "$ROOT"/usr/lib/pppd/*/nm-l2tp-pppd-plugin.so >/dev/null
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-l2tp-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-l2tp-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-l2tp-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
