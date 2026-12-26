local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b9432314b5ca33cfd5ffd28058d360776646cdf5a95f744a1940cd50d23e9503148353968280d04906914078c8b9ea3097a0ce5f2f2b62300f1b05a0ade97165"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma's NetworkManager front end, as Arch Linux builds it: the
-- network applet, the kded module (secret agent, notifications), the
-- connection editor and settings modules (including the mobile ones and
-- cellular networks), the VPN import tool and the VPN editor plugins:
-- OpenConnect (AnyConnect, Array, F5, Fortinet, GlobalProtect, Juniper,
-- Pulse; the AnyConnect SAML login through Qt WebEngine), OpenVPN, PPTP,
-- L2TP, strongSwan, Libreswan, vpnc, SSH, SSTP, Fortinet SSL and iodine.
-- Each VPN type works once its NetworkManager plugin is installed (the
-- @main/networkmanager-* recipes, optional here; their main sub-packages
-- are the VPN services, without the GTK editors). Its tests are not
-- built, as Arch Linux; the staged files are checked.

metadata({
	name = "nm",
	repo = "main/kde/plasma",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Plasma applet written in QML for managing network connections",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-nm",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-nm<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-nm", pacman = "plasma-nm" },
	},
	tags = { "kde", "plasma", "network", "networkmanager", "vpn", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-nm-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/mobile-broadband-provider-info",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/modemmanager-qt:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/openconnect:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			-- the NetworkManager daemon it drives over D-Bus
			"zoi:@core/networkmanager",
			"zoi:@core/networkmanager:libs",
			"zoi:@core/openssl",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kquickcharts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/modemmanager-qt",
			"zoi:@main/kde/networkmanager-qt",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/prison",
			"zoi:@main/kde/qcoro",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qtkeychain-qt6",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@main/kde/qt6/webengine: the OpenConnect AnyConnect SAML login",
			"zoi:@main/openconnect: the OpenConnect VPN plugins",
			"zoi:@core/networkmanager/fortisslvpn: Fortinet SSL VPN connections",
			"zoi:@core/networkmanager/iodine: iodine (IP over DNS) connections",
			"zoi:@core/networkmanager/l2tp: L2TP/IPsec VPN connections",
			"zoi:@core/networkmanager/libreswan: Libreswan IPsec VPN connections",
			"zoi:@core/networkmanager/openconnect: OpenConnect VPN connections",
			"zoi:@core/networkmanager/openvpn: OpenVPN connections",
			"zoi:@core/networkmanager/pptp: PPTP VPN connections",
			"zoi:@core/networkmanager/ssh: SSH VPN connections",
			"zoi:@core/networkmanager/sstp: SSTP VPN connections",
			"zoi:@core/networkmanager/strongswan: strongSwan IPsec VPN connections",
			"zoi:@core/networkmanager/vpnc: Cisco VPN connections (vpnc)",
		},
	},
})

local src = "plasma-nm-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the programs link.
	sh.run([[
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.networkmanagement.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/networkmanagement.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings_qwidgets/kcm_networkmanagement.so"
		# The VPN editor plugins, one per NetworkManager VPN plugin.
		for vpn in openvpn vpnc l2tp strongswan libreswan pptp sstp fortisslvpn iodine ssh; do
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/network/vpn/plasmanetworkmanagement_${vpn}ui.so"
		done
		readelf -d "$ROOT/usr/lib/qt6/plugins/plasma/network/vpn/plasmanetworkmanagement_openconnect_anyconnect.so" | grep -q "libopenconnect\.so"
		readelf -d "$ROOT/usr/lib/libplasmanm_internal.so" | grep -q "libnm\.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/networkmanagement/qmldir"
	]])
	return true
end
