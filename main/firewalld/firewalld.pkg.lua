local version = ZOI.VERSION or "2.5.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Alpine
-- Linux's APKBUILD and Fedora's sources file (sha512). Upstream signs
-- nothing (Arch Linux builds the git tag).
local sha512 =
	"70f9dea048f36ed0b7d99b5c36933d1d6b40306f8348c860fb7de5313977cb40ed291b066fd839eb6aba79f366b8047f9734553636ff4a0c23bfdf05ac16b594"

-- The firewall daemon with a D-Bus interface (zones, services, NetworkManager
-- integration, KDE's plasma-firewall and GNOME's network settings), built
-- and split as Arch Linux's firewalld packages, with Arch's patches
-- (patches/: the environment file in /etc/conf.d, the gettext domain);
-- Arch's third patch only edits autogen.sh, which the release tarball does
-- not ship, so the build system is regenerated here directly with the
-- same gettext macro path:
--   main:   firewalld, firewall-cmd, firewall-offline-cmd, the zones,
--           services and policies, the unit, D-Bus and polkit files
--   python: the firewall Python package (Arch's python-firewall)
--   test:   the test suite (Arch's firewalld-test)
--   config: firewall-config, the GTK 3 configuration tool (Arch's
--           firewall-config)
--   applet: firewall-applet, the Qt tray applet on PyQt6, with its
--           autostart entry (Arch's firewall-applet)
-- firewalld runs on the nftables backend through the nftables Python module
-- (@main/python/python-nftables); PyGObject runs its GLib main loop.

metadata({
	name = "firewalld",
	repo = "main",
	version = version,
	revision = "3",
	description = "Firewall daemon with a D-Bus interface",
	website = "https://firewalld.org",
	git = "https://github.com/firewalld/firewalld",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Woerner, Eric Garver and the firewalld contributors",
		website = "https://firewalld.org",
	},
	sub_packages = { "main", "python", "test", "config", "applet" },
	main_subs = { "main" },
	sub_bins = {
		main = { "firewalld", "firewall-cmd", "firewall-offline-cmd" },
		python = {},
		test = {},
		config = { "firewall-config" },
		applet = { "firewall-applet" },
	},
	sub_provides = {
		main = {},
		python = {},
		test = {},
		config = {},
		applet = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/conf.d/firewalld", "${usrroot}/etc/firewalld/firewalld.conf" },
		python = {},
		test = {},
		config = {},
		applet = { "${usrroot}/etc/firewall/applet.conf" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "firewall-cmd" },
			hints = { dnf = "firewalld", pacman = "firewalld", apt = "firewalld" },
		},
	},
	tags = { "python", "daemon", "firewall", "dbus", "network" },
	sources = {
		{
			url = "https://github.com/firewalld/firewalld/releases/download/v"
				.. version
				.. "/firewalld-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/docbook/xsl",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/intltool",
					"zoi:@core/iptables",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/libcap-ng:python",
					"zoi:@main/firewalld:python",
				},
				optional = {
					"zoi:@core/bash-completion:for the bash completion",
					"zoi:@core/networkmanager:for NetworkManager zones",
					"zoi:@core/polkit:for privileged actions",
					"zoi:@main/firewalld:applet:for the system tray applet",
					"zoi:@main/firewalld:config:for the graphical configuration tool",
					"zoi:@main/firewalld:test:for the test suite",
				},
			},
			python = {
				required = {
					"zoi:@core/nftables",
					"zoi:@core/python",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/python-nftables",
					"zoi:@main/python/pygobject",
				},
			},
			test = {
				required = {
					"zoi:@main/firewalld",
				},
			},
			config = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/firewalld",
					"zoi:@main/gnome/gtk3",
				},
			},
			-- As Arch Linux's firewall-applet (its settings open
			-- firewall-config; notifications through libnotify's GIR).
			applet = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/firewalld",
					"zoi:@main/firewalld:config",
					"zoi:@main/libnotify",
					"zoi:@main/python/pyqt6",
				},
				optional = {
					"zoi:@main/gnome/network-manager-applet:connection-editor:to change connection zones",
				},
			},
		},
	},
	-- The applet's Qt and D-Bus main loop imports, for its check.
	test = {
		required = {
			"zoi:@main/python/python-nftables",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/pyqt6",
		},
	},
})

local src = "firewalld-" .. version

-- What each sub-package takes from the installation (Arch Linux's lists).
local python_files = { "usr/lib/python*" }
local test_files = { "usr/share/firewalld/testsuite" }
-- firewall-config (Arch's list).
local config_files = {
	"usr/bin/firewall-config",
	"usr/share/applications/firewall-config.desktop",
	"usr/share/firewalld/firewall-config.glade",
	"usr/share/firewalld/gtk3_chooserbutton.py",
	"usr/share/firewalld/gtk3_niceexpander.py",
	"usr/share/glib-2.0/schemas/org.fedoraproject.FirewallConfig.gschema.xml",
	"usr/share/icons/hicolor/*/apps/firewall-config.png",
	"usr/share/icons/hicolor/*/apps/firewall-config.svg",
	"usr/share/man/man1/firewall-config.1*",
	"usr/share/metainfo/org.firewalld.firewall-config.metainfo.xml",
}
-- firewall-applet (Arch's list).
local applet_files = {
	"etc/firewall/applet.conf",
	"etc/xdg/autostart/firewall-applet.desktop",
	"usr/bin/firewall-applet",
	"usr/share/icons/hicolor/*/apps/firewall-applet*",
	"usr/share/man/man1/firewall-applet.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/firewalld-sysconfigdir.patch"
			patch -Np1 -i "$PKGLUADIR/patches/fix_gettext_domain.patch"
			# What autogen.sh (with Arch's fix_gettext_macros_path.patch) does.
			ls po/*.po | sed -e 's/.po//' -e 's/po\///' > po/LINGUAS
			intltoolize --force --automake
			autoreconf --force -v --install --symlink -I /usr/share/gettext/m4
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--localstatedir=/var \
				--sbindir=/usr/bin \
				--sysconfdir=/etc \
				--disable-schemas-compile \
				--disable-sysconfig
			make
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	sh.run([[
		python -m compileall -q -d /usr/lib "$ROOT/usr/lib"
		python -O -m compileall -q -d /usr/lib "$ROOT/usr/lib"
	]])
	if sub == "main" then
		files.remove(python_files)
		files.remove(test_files)
		files.remove(config_files)
		files.remove(applet_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "test" then
		files.keep(test_files)
	elseif sub == "config" then
		files.keep(config_files)
	elseif sub == "applet" then
		files.keep(applet_files)
	end
	sh.run([[find "$ROOT" -mindepth 1 -depth -type d -empty -delete]])

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			grep -q 'EnvironmentFile=-/etc/conf.d/firewalld' "$ROOT/usr/lib/systemd/system/firewalld.service"
			grep -q '^FirewallBackend=nftables' "$ROOT/etc/firewalld/firewalld.conf"
			test -f "$ROOT/usr/lib/firewalld/zones/public.xml"
			test -f "$ROOT/usr/share/dbus-1/system.d/FirewallD.conf"
			test ! -e "$ROOT/usr/bin/firewall-config"
			ls "$ROOT"/usr/share/man/man1/firewall-cmd.1* >/dev/null
		]],
		-- The configuration classes import without D-Bus or PyGObject.
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'from firewall import config; assert config.FIREWALLD_CONF.endswith("firewalld.conf")'
		]],
		test = [[ls "$ROOT"/usr/share/firewalld/testsuite >/dev/null]],
		config = [[
			test -x "$ROOT/usr/bin/firewall-config"
			test -f "$ROOT/usr/share/firewalld/firewall-config.glade"
			grep -q 'Gtk' "$ROOT/usr/bin/firewall-config"
			test ! -e "$ROOT/usr/bin/firewall-applet"
			test -f "$ROOT/usr/share/applications/firewall-config.desktop"
		]],
		-- The applet parses and takes its Qt classes from PyQt6, which
		-- (with its D-Bus main loop) imports.
		applet = [[
			test -x "$ROOT/usr/bin/firewall-applet"
			python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "$ROOT/usr/bin/firewall-applet"
			grep -q 'from PyQt6 import' "$ROOT/usr/bin/firewall-applet"
			QT_QPA_PLATFORM=offscreen python3 -c 'from PyQt6 import QtCore, QtGui, QtWidgets; from PyQt6.QtGui import QAction; from dbus.mainloop.pyqt6 import DBusQtMainLoop'
			test -f "$ROOT/etc/xdg/autostart/firewall-applet.desktop"
			test -f "$ROOT/etc/firewall/applet.conf"
			ls "$ROOT"/usr/share/man/man1/firewall-applet.1* >/dev/null
		]],
	}
	sh.run(checks[sub])
	return true
end
