local version = ZOI.VERSION or "1.3.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitLab release's upload; this
-- release is not on download.gnome.org); the hash matches Fedora's
-- sources file (sha512). Upstream signs nothing. The upload URL is
-- per release: update it with the version.
local sha512 =
	"f67ae6e0a5dbf13cc5be622bdb9cb2031b6eea9deef1db5a49627826149388cc59e7d670585915bb39f29c00497b4dd6c8f62b71986e11c4d21237d182358728"

-- NetworkManager's SSTP plugin, as Fedora builds it (Arch Linux's AUR
-- package builds the old 1.2 series from GitHub): the VPN service and
-- its pppd plugin (for the installed ppp's plugin directory, with
-- pppd's authentication notifier and extended TLS settings) driving
-- sstpc (@main/sstp-client), GnuTLS, safe access to the files of
-- private connections (CVE-2025-9615), the libnm plugin, and the GTK 3
-- and GTK 4 editors (--with-gtk4) and authentication dialog. Upstream
-- has no tests beyond its build checks; test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Fedora's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (NetworkManager-sstp)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (NetworkManager-sstp-gnome)

metadata({
	name = "sstp",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for SSTP",
	website = "https://gitlab.gnome.org/GNOME/network-manager-sstp",
	git = "https://gitlab.gnome.org/GNOME/network-manager-sstp",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eivind Næss and the network-manager-sstp contributors",
		website = "https://gitlab.gnome.org/GNOME/network-manager-sstp",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-sstp<=1.3.3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-sstp-service.name" },
			hints = { dnf = "NetworkManager-sstp", apt = "network-manager-sstp" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-sstp-editor.so" },
			hints = { dnf = "NetworkManager-sstp-gnome", apt = "network-manager-sstp-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "sstp", "gtk", "network" },
	sources = {
		{
			url = "https://gitlab.gnome.org/-/project/16016/uploads/3894645c43b2132b70a361a69ca60d62/NetworkManager-sstp-"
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
					"zoi:@core/gnutls",
					"zoi:@core/libsecret",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/ppp",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/sstp-client",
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
					"zoi:@core/gnutls",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/ppp",
					"zoi:@main/sstp-client",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/sstp",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-sstp-" .. version
-- The VPN service's files (Fedora's NetworkManager-sstp);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-sstp.so",
	"usr/lib/nm-sstp-service",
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
				--enable-safe-private-file-access=yes \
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-sstp-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.sstp" "$ROOT/usr/lib/NetworkManager/VPN/nm-sstp-service.name"
			test -x "$ROOT/usr/lib/nm-sstp-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-sstp-service.conf"
			test ! -e "$ROOT/usr/lib/nm-sstp-auth-dialog"
			ls "$ROOT"/usr/lib/pppd/*/nm-sstp-pppd-plugin.so >/dev/null
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-sstp-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-sstp-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-sstp-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
