local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's GitLab archive of the v1.4.0 tag as Debian imports it (its
-- orig tarball, by its upstream maintainer, from the tag GNOME's GitLab
-- has signed); the hash matches Debian's .dsc (sha256). Upstream
-- publishes no release tarball for 1.4.0 (download.gnome.org stops at
-- 1.2.0); Arch Linux has only an AUR git package and Fedora still
-- builds 1.2.0 with these fixes as a patch.
local sha256 =
	"bd4c28d10cfa373bd73e81ad24f734dedd3579b653c852ab206cb7fe868ce14c"

-- NetworkManager's iodine plugin (IPv4 over DNS), built as Debian
-- builds it: the VPN service, which runs iodine (@main/iodine) as the
-- nm-iodine user (a sysusers file, as Debian's), the GTK 4 editor and
-- libnm plugin (one library, with libnma-gtk4) and the authentication
-- dialog, with Debian's change of the AppStream directory to
-- /usr/share/metainfo. The tag's archive has no configure script, so
-- autoreconf and intltoolize run. Upstream has no test suite; test()
-- checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Debian's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs and its D-Bus policy;
--          Plasma's network applet needs only this
--          (network-manager-iodine)
--   gnome: the libnm plugin with the GTK 4 editor (one library), the
--          authentication dialog, the translations and AppStream data
--          (network-manager-iodine-gnome)

metadata({
	name = "iodine",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for iodine",
	website = "https://gitlab.gnome.org/GNOME/network-manager-iodine",
	git = "https://gitlab.gnome.org/GNOME/network-manager-iodine",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Guido Günther",
		website = "https://honk.sigxcpu.org/piki/projects/network-manager-iodine",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-iodine<=1.4.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-iodine-service.name" },
			hints = { dnf = "NetworkManager-iodine", apt = "network-manager-iodine" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-iodine.so" },
			hints = { dnf = "NetworkManager-iodine-gnome", apt = "network-manager-iodine-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "dns", "tunnel", "gtk", "network" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/n/network-manager-iodine/network-manager-iodine_" .. version .. ".orig.tar.gz",
			sha256 = sha256,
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
					"zoi:@core/intltool",
					"zoi:@core/libsecret",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
					"zoi:@core/networkmanager:libs",
					"zoi:@main/iodine",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libnma:gtk4",
					"zoi:@core/networkmanager/iodine",
				},
			},
		},
	},
})

local src = "network-manager-iodine-" .. version
-- The VPN service's files (Debian's network-manager-iodine);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/nm-iodine-service",
	"usr/lib/sysusers.d",
	"usr/share/dbus-1",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			# The archive unpacks to network-manager-iodine-<tag>.
			[ -d "$SRC" ] || mv network-manager-iodine-*/ "$SRC"
			cd "$SRC"
			sed -i 's|^appdatadir = $(datadir)/appdata|appdatadir = $(datadir)/metainfo|' Makefile.am
			autoreconf -fi && intltoolize --force && autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--disable-static",
			"--without-libnm-glib",
			"--enable-more-warnings=yes",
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
		# As Debian: the user the service runs iodine as.
		install -d "$ROOT/usr/lib/sysusers.d"
		echo 'u! nm-iodine - "NetworkManager iodine" /var/run/nm-iodine' \
			> "$ROOT/usr/lib/sysusers.d/networkmanager-iodine.conf"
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-iodine-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.iodine" "$ROOT/usr/lib/NetworkManager/VPN/nm-iodine-service.name"
			test -x "$ROOT/usr/lib/nm-iodine-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-iodine-service.conf"
			test ! -e "$ROOT/usr/lib/nm-iodine-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-iodine.so"
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-iodine.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-iodine-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
			ls "$ROOT"/usr/share/metainfo/*.xml >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
