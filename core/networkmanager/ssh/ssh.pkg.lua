local version = ZOI.VERSION or "1.4.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.4.6 tag; the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing.
local sha512 =
	"5216f7ad633595682c406543b57b91aeea4e798e81556436a53d8deab6238b879b4118de04a4ffda8d92db73e4631798c5b40e3dbad9517012250b879f8274d7"

-- NetworkManager's SSH plugin (tun/tap VPNs over OpenSSH), built as
-- Arch Linux's (AUR) networkmanager-ssh: the VPN service, the libnm
-- plugin, the GTK 3 editor and the authentication dialog. Beyond the
-- AUR package, the GTK 4 editor is built too (--with-gtk4, as Fedora),
-- for GNOME Settings. Password authentication runs sshpass
-- (@main/sshpass), a dependency as in the AUR package. The tag's archive
-- has no configure script, so autoreconf runs. Upstream has no tests
-- beyond its build checks; test() checks the staged files.
-- Split as Arch Linux splits its official VPN plugins (Fedora's
-- package names in brackets):
--   main:  the VPN service NetworkManager runs, its D-Bus policy and
--          the plugin library; Plasma's network applet needs only this
--          (NetworkManager-ssh)
--   gnome: the GTK 3 and GTK 4 connection editors (nm-connection-editor,
--          GNOME Settings) and the authentication dialog, with the
--          translations and AppStream data (NetworkManager-ssh-gnome)

metadata({
	name = "ssh",
	repo = "core/networkmanager",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NetworkManager VPN plugin for SSH",
	website = "https://github.com/danfruehauf/NetworkManager-ssh",
	git = "https://github.com/danfruehauf/NetworkManager-ssh",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Fruehauf",
		website = "https://github.com/danfruehauf",
	},
	sub_packages = { "main", "gnome" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gnome = {},
	},
	replaces = { "@main/networkmanager-ssh<=1.4.6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			files = { "/usr/lib/NetworkManager/VPN/nm-ssh-service.name" },
			hints = { dnf = "NetworkManager-ssh", apt = "network-manager-ssh" },
		},
		gnome = {
			files = { "/usr/lib/NetworkManager/libnm-gtk3-vpn-plugin-ssh-editor.so" },
			hints = { dnf = "NetworkManager-ssh-gnome", apt = "network-manager-ssh-gnome" },
		},
	},
	tags = { "c", "networkmanager", "vpn", "ssh", "gtk", "network" },
	sources = {
		{
			url = "https://github.com/danfruehauf/NetworkManager-ssh/archive/" .. version .. ".tar.gz",
			name = "NetworkManager-ssh-" .. version .. ".tar.gz",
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
					"zoi:@core/intltool",
					"zoi:@core/libsecret",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/openssh",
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
					"zoi:@core/openssh",
					"zoi:@main/sshpass",
				},
			},
			gnome = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@core/networkmanager/ssh",
				},
				optional = {
					"zoi:@main/gnome/libnma:gtk4: GUI support (GTK 4)",
				},
			},
		},
	},
})

local src = "NetworkManager-ssh-" .. version
-- The VPN service's files (Fedora's NetworkManager-ssh);
-- the rest is the GUI.
local plugin_files = {
	"usr/lib/NetworkManager/VPN",
	"usr/lib/NetworkManager/libnm-vpn-plugin-ssh.so",
	"usr/lib/nm-ssh-service",
	"usr/share/dbus-1",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			autoreconf -fvi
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
			"--enable-more-warnings=no",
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
			test -f "$ROOT/usr/lib/NetworkManager/VPN/nm-ssh-service.name"
			grep -q "^service=org.freedesktop.NetworkManager.ssh" "$ROOT/usr/lib/NetworkManager/VPN/nm-ssh-service.name"
			test -x "$ROOT/usr/lib/nm-ssh-service"
			test -f "$ROOT/usr/share/dbus-1/system.d/nm-ssh-service.conf"
			test ! -e "$ROOT/usr/lib/nm-ssh-auth-dialog"
		]],
		gnome = [[
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk3-vpn-plugin-ssh-editor.so" | grep -q 'libgtk-3'
			readelf -d "$ROOT/usr/lib/NetworkManager/libnm-gtk4-vpn-plugin-ssh-editor.so" | grep -q 'libgtk-4'
			test -x "$ROOT/usr/lib/nm-ssh-auth-dialog"
			test ! -e "$ROOT/usr/lib/NetworkManager/VPN"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
