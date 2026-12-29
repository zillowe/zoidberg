local version = ZOI.VERSION or "4.15.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Debian took it (its orig
-- tarball); the hash is the sha256 in Debian's proton-vpn-gtk-app_4.15.3-1
-- .dsc, and the tarball comes from Debian's archive. Upstream signs
-- nothing. Arch Linux has 4.22.0 (with python-proton-vpn-api-core 7 and a
-- separate proton-vpn-daemon), but only with a hash of its git checkout,
-- so this is the latest release with a published archive hash; Debian
-- ships it with the same libraries packaged here.
local sha256 = "75b944d7248574eb89096659a1aa058c64688352e5c5e1525e9f0ab3f1b597b9"

-- The Proton VPN app (GTK), as Arch Linux's proton-vpn-gtk-app: a Python
-- wheel with the desktop entry and icons Arch installs. It is a GTK 4
-- application (gi.require_version("Gtk", "4.0") since the 4.x series;
-- plain GTK 4, no libadwaita), with notifications through libnotify's
-- typelib and its own tray icon: a StatusNotifierItem with a DBusMenu
-- exported over D-Bus by dbus-python (no libayatana-appindicator), which
-- Plasma's system tray shows natively.
-- Nothing from the GNOME desktop is required, so installing it on KDE
-- Plasma pulls in only GTK 4 (the toolkit), PyGObject, libnm's typelib,
-- NetworkManager's OpenVPN service (WireGuard is built into
-- NetworkManager) and the Python libraries. The password store is any
-- Secret Service provider, optional: GNOME Keyring, or KWallet's Secret
-- Service on Plasma.
-- "Share anonymous crash reports" in its settings is off by default,
-- unlike upstream: the default is @main/python/proton-vpn-api-core's, which
-- is patched there; the app has none of its own.
-- Upstream's unit tests run in test() on an Xvfb display, as Debian runs
-- them.

metadata({
	name = "proton-vpn-gtk-app",
	repo = "main",
	version = version,
	revision = "1",
	description = "Proton VPN GTK app (anonymous crash reports are off by default)",
	title = "Proton VPN",
	long_description = [[
Proton VPN sends the connections of this computer through one of Proton's servers, encrypted. Websites see the address of the server, and the local network does not see which sites are visited.

- Connects to a chosen country, or to the fastest server
- Uses WireGuard or OpenVPN
- Can block connections outside of the VPN (kill switch)
- Blocks ads, trackers and malware with NetShield, in the paid plans

A Proton account is needed. There is a free plan with fewer countries. In this package, anonymous crash reports are off until they are switched on.
]],
	screenshots = {
		{ url = "https://res.cloudinary.com/dbulfrlrz/images/v1776676476/wp-vpn/proton-vpn-linux-gui/proton-vpn-linux-gui.png", caption = "Connected, with the list of countries" },
	},
	categories = { "internet" },
	website = "https://protonvpn.com/",
	git = "https://github.com/ProtonVPN/proton-vpn-gtk-app",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Proton AG",
		website = "https://proton.me/",
	},
	bins = { "protonvpn-app" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { pacman = "proton-vpn-gtk-app", apt = "proton-vpn-gtk-app" },
	},
	tags = { "vpn", "proton", "gtk", "gui", "network", "privacy" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/p/proton-vpn-gtk-app/proton-vpn-gtk-app_"
					.. version
					.. ".orig.tar.gz",
				"https://github.com/ProtonVPN/proton-vpn-gtk-app/archive/v"
					.. version
					.. "/proton-vpn-gtk-app-"
					.. version
					.. ".tar.gz",
			},
			name = "proton-vpn-gtk-app-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			-- the typelibs the app loads, and the SVG loader for its icons
			"zoi:@core/glib2",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/networkmanager:libs",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/libnotify",
			"zoi:@main/librsvg",
			"zoi:@main/pango",
			"zoi:@core/python/packaging",
			"zoi:@core/python/requests",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/distro",
			"zoi:@main/python/proton-core",
			"zoi:@main/python/proton-keyring-linux",
			"zoi:@main/python/proton-vpn-api-core",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@core/dbus",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pyyaml",
			"zoi:@main/desktop-file-utils",
			"zoi:@main/xorg/xvfb",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/networkmanager:libs",
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/requests",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/libnotify",
			-- the SVG icons (gdk-pixbuf's SVG loader)
			"zoi:@main/librsvg",
			"zoi:@main/pango",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/distro",
			"zoi:@main/python/proton-core",
			"zoi:@main/python/proton-keyring-linux",
			"zoi:@main/python/proton-vpn-api-core",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
		},
		optional = {
			"zoi:@main/gnome/gnome-keyring:password store (Secret Service) on GNOME",
			"zoi:@main/kde/kwallet:password store (KWallet's Secret Service) on KDE Plasma",
		},
	},
})

local src = "proton-vpn-gtk-app-" .. version

function prepare()
	-- Debian's copy unpacks into ProtonVPN-<name>-<commit>.
	sh.run([[[ -d "$SRC" ] || mv ProtonVPN-*/ "$SRC"]], { SRC = src })
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	-- The desktop entry and icons, as Arch Linux installs them.
	sh.run(
		[[
		install -Dm644 "$SRC/rpmbuild/SOURCES/proton.vpn.app.gtk.desktop" \
			"$ROOT/usr/share/applications/proton.vpn.app.gtk.desktop"
		install -Dm644 "$SRC/rpmbuild/SOURCES/proton-vpn-logo.svg" \
			-t "$ROOT/usr/share/icons/hicolor/scalable/apps"
		install -Dm644 "$SRC/proton/vpn/app/gtk/assets/icons/proton-vpn-sign.svg" \
			-t "$ROOT/usr/share/icons/hicolor/scalable/apps"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests against the staged package on an Xvfb display
	-- with a private session bus (from a copy of the tests, so the source
	-- tree's proton namespace does not shadow the staged one), then the
	-- desktop entry, and the app's GTK 4 widgets and tray module import.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export HOME="$(mktemp -d)" XDG_RUNTIME_DIR="$(mktemp -d)"
		chmod 700 "$XDG_RUNTIME_DIR"
		rm -rf upstream-tests && mkdir upstream-tests && cp -r "$SRC/tests" upstream-tests/tests
		(cd upstream-tests && PYTHONPATH="$site" xvfb-run -a -s '-nolisten local' \
			dbus-run-session -- python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests/unit)
		desktop-file-validate "$ROOT/usr/share/applications/proton.vpn.app.gtk.desktop"
		test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/proton-vpn-logo.svg"
		test -x "$ROOT/usr/bin/protonvpn-app"
		PYTHONPATH="$site" xvfb-run -a -s '-nolisten local' dbus-run-session -- python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('proton-vpn-gtk-app') == sys.argv[1], version('proton-vpn-gtk-app')
import proton.vpn.app.gtk
from gi.repository import Gtk
assert Gtk.get_major_version() == 4
from proton.vpn.app.gtk.app import App
from proton.vpn.app.gtk.widgets.main import tray_icon
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
