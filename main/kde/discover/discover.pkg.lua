local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"13c9850ad03139235bda89bc133df702feff713351a064703e4c94a9dc3fb53f4959d7196943c53c0dab0bbd253dd17c8c659d5be23822b4c863c678d25ee6db"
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

-- Discover, Plasma's software center, as Arch Linux builds it, with its
-- backends: PackageKit (system packages and updates, through
-- packagekit-qt6; on ZoiOS the PackageKit service is Zoi's daemon zoid,
-- so Zoi packages show up and install through it), Flatpak, fwupd
-- (firmware), KNewStuff (Plasma add-ons) and the AppStream preview; the
-- update notifier and the software update settings module. The
-- rpm-ostree and Snap backends are off (as Arch Linux). Its tests are
-- not built, as Arch Linux; the staged files are checked.

metadata({
	name = "discover",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE and Plasma resources management GUI",
	website = "https://apps.kde.org/discover/",
	git = "https://invent.kde.org/plasma/discover",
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
	bins = { "plasma-discover" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-discover", pacman = "discover" },
	},
	tags = { "kde", "plasma", "software-center", "packagekit", "flatpak", "firmware", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/discover-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream:dev",
					"zoi:@main/appstream:qt",
					"zoi:@main/discount:dev",
					"zoi:@main/flatpak:dev",
					"zoi:@main/fwupd:dev",
					"zoi:@main/kde/attica:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/packagekit-qt6:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webview:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/appstream:qt",
			"zoi:@main/discount",
			"zoi:@main/kde/attica",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kidletime",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/packagekit-qt6",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qcoro",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-webview",
		},
		optional = {
			-- the PackageKit service the PackageKit backend talks to
			"zoi:@core/zoi:zoid",
			"zoi:@main/flatpak: Flatpak applications",
			"zoi:@main/fwupd: firmware updates",
		},
	},
})

local src = "discover-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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
		test -x "$ROOT/usr/bin/plasma-discover"
		test -e "$ROOT/usr/lib/plasma-discover/libDiscoverCommon.so"
		readelf -d "$ROOT/usr/lib/qt6/plugins/discover/packagekit-backend.so" | grep -q "libpackagekitqt6\.so"
		readelf -d "$ROOT/usr/lib/qt6/plugins/discover/flatpak-backend.so" | grep -q "libflatpak\.so"
		readelf -d "$ROOT/usr/lib/qt6/plugins/discover/fwupd-backend.so" | grep -q "libfwupd\.so"
		test -f "$ROOT/usr/lib/qt6/plugins/discover/kns-backend.so"
		test -f "$ROOT/usr/lib/qt6/plugins/discover-notifier/DiscoverPackageKitNotifier.so"
		test ! -e "$ROOT/usr/lib/qt6/plugins/discover/rpm-ostree-backend.so"
		test -f "$ROOT/usr/share/applications/org.kde.discover.desktop"
	]])
	return true
end
