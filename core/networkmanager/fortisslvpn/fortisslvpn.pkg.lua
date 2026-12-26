local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Gentoo's Manifest (sha512).
-- GNOME publishes no signature for it (Arch Linux builds the 1.4.0
-- tag's commit from git).
local sha512 =
	"94e96f204262825f3d525c96b5f135b31d9a3bb382bd2baf3fafdceb08768321331d4bd4f6af8879a8818e3bad854cdf057c9915e0ac9aee09d17e83b9d12d54"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's Fortinet SSL VPN plugin, as Arch Linux builds it:
-- the VPN service, its pinentry helper and its pppd plugin (for the
-- installed ppp's plugin directory) driving openfortivpn
-- (@main/openfortivpn), the libnm plugin, and the GTK 3 and GTK 4
-- editors (--with-gtk4) and authentication dialog, with the three
-- upstream commits Arch Linux cherry-picks for pppd 2.5 (patches/, as
-- Gentoo carries them for the tarball). As Gentoo, the AppStream file
-- goes to /usr/share/metainfo, and the service's state directory comes
-- from a tmpfiles file instead of the package. The patches change the
-- build system, so autoreconf runs. Upstream has no tests beyond its
-- build checks; test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Debian's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (network-manager-fortisslvpn)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (network-manager-fortisslvpn-gnome)

metadata({
	name = "fortisslvpn",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for Fortinet SSLVPN",
	website = "https://networkmanager.dev/docs/vpn/",
	git = "https://gitlab.gnome.org/GNOME/NetworkManager-fortisslvpn",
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
	replaces = { "@main/networkmanager-fortisslvpn<=1.4.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-fortisslvpn-service.name" },
			hints = { dnf = "NetworkManager-fortisslvpn", pacman = "networkmanager-fortisslvpn", apt = "network-manager-fortisslvpn" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-fortisslvpn-editor.so" },
			hints = { dnf = "NetworkManager-fortisslvpn-gnome", pacman = "networkmanager-fortisslvpn", apt = "network-manager-fortisslvpn-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "fortinet", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/NetworkManager-fortisslvpn/" .. series .. "/NetworkManager-fortisslvpn-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/NetworkManager-fortisslvpn/" .. series .. "/NetworkManager-fortisslvpn-" .. version .. ".tar.xz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libsecret",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/patch",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/ppp",
					"zoi:@main/openfortivpn",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@core/networkmanager/fortisslvpn",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
					"zoi:@main/gnome/libnma:gtk3: GUI support (GTK 3)",
				},
			},
		},
	},
})

local src = "NetworkManager-fortisslvpn-" .. version
-- The VPN service's files (Debian's network-manager-fortisslvpn);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-fortisslvpn.so",
	"usr/lib/nm-fortisslvpn-service",
	"usr/lib/nm-fortisslvpn-pinentry",
	"usr/lib/pppd",
	"usr/lib/tmpfiles.d",
	"usr/share/dbus-1",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-pppd-2.5.0-support.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-pppd-2.5.0-configure.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0003-pppd-2.5.0-compatibility.patch"
			sed -i 's|/appdata|/metainfo|g' Makefile.am
			autoreconf -fvi
		]],
			{ SRC = src }
		)
	end)
end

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
		# The service's state directory, as a tmpfiles entry.
		rm -r "$ROOT/var"
		install -d "$ROOT/usr/lib/tmpfiles.d"
		echo 'd /var/lib/NetworkManager-fortisslvpn 0700 - - -' \
			> "$ROOT/usr/lib/tmpfiles.d/networkmanager-fortisslvpn.conf"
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-fortisslvpn-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.fortisslvpn" "$ROOT/usr/lib/NetworkManager/VPN/nm-fortisslvpn-service.name"
			test -x "$ROOT/usr/lib/nm-fortisslvpn-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-fortisslvpn-service.conf"
			test ! -e "$ROOT/usr/lib/nm-fortisslvpn-auth-dialog"
			ls "$ROOT"/usr/lib/pppd/*/nm-fortisslvpn-pppd-plugin.so >/dev/null
			test -x "$ROOT/usr/lib/nm-fortisslvpn-pinentry"
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-fortisslvpn-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-fortisslvpn-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-fortisslvpn-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
			ls "$ROOT"/usr/share/metainfo/*.xml >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
