local version = ZOI.VERSION or "1.6.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest
-- (sha512), and the tarball is checked against its signature, made with
-- Tobias Brunner's key, the one Arch Linux lists. Arch Linux builds
-- 1.6.4.
local sha512 =
	"964ff586d26fa80b690559eadccb4685c3e31a9a832da9c516a1fda089fe32f15e47f053443717a7bd00c40f5423d0cd728fe704334c50da2f66d323826c5e0a"
-- Tobias Brunner (listed by Arch Linux).
local signing_keys = { "12538F8F689B5F1F15F07BE1765FE26C6B467584" }

-- NetworkManager's strongSwan plugin (IKEv2), as Arch Linux builds it:
-- the libnm plugin and .name file for strongSwan's charon-nm (the VPN
-- service, in @main/strongswan, at /usr/lib/strongswan/charon-nm), the
-- GTK 3 editor and the authentication dialog. Beyond Arch Linux, the
-- GTK 4 editor is built too (--with-gtk4, as Gentoo's gtk4 option),
-- for GNOME Settings. Upstream's tests run in test().
-- Split as Arch Linux splits its official VPN plugins (Fedora's
-- package names in brackets):
--   main:  the .name file pointing NetworkManager at charon-nm and the
--          libnm plugin; Plasma's network applet needs only this
--          (NetworkManager-strongswan)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (NetworkManager-strongswan-gnome)

metadata({
	name = "strongswan",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for strongSwan",
	website = "https://docs.strongswan.org/docs/latest/features/networkManager.html",
	git = "https://github.com/strongswan/strongswan",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The strongSwan Project",
		website = "https://www.strongswan.org/",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-strongswan<=1.6.6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-strongswan-service.name" },
			hints = { dnf = "NetworkManager-strongswan", pacman = "networkmanager-strongswan", apt = "network-manager-strongswan" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-vpn-plugin-strongswan-editor.so" },
			hints = { dnf = "NetworkManager-strongswan-gnome", pacman = "networkmanager-strongswan", apt = "network-manager-strongswan" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "ipsec", "ikev2", "gtk", "network" },
	sources = {
		{
			url = "https://download.strongswan.org/NetworkManager/NetworkManager-strongswan-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/networkmanager:libs",
					"zoi:@main/strongswan",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/strongswan",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-strongswan-" .. version
-- The VPN service's files (Fedora's NetworkManager-strongswan);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-strongswan.so",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--libexecdir=/usr/lib",
			"--disable-static",
			"--disable-more-warnings",
			"--without-libnm-glib",
			"--with-charon=/usr/lib/strongswan/charon-nm",
			"--with-gtk4",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.keep(plugin_files)
	elseif sub == "gnome" then
		files.remove(plugin_files)
	end

	-- The tarball has no license file: this is COPYING of strongSwan's
	-- repository, which the plugin is part of.
	zlicense("${pkgluadir}/files/COPYING", "COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-strongswan-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.strongswan" "$ROOT/usr/lib/NetworkManager/VPN/nm-strongswan-service.name"
			make -C "$SRC" check
			grep -q '^program=/usr/lib/strongswan/charon-nm' "$ROOT/usr/lib/NetworkManager/VPN/nm-strongswan-service.name"
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-strongswan.so" | grep -q 'libnm\.so'
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-vpn-plugin-strongswan-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-strongswan-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/NetworkManager/nm-strongswan-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
