local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"68ca286562e39f4a34fa2c18ef426f324bac9d2adc2982923df968d661ab160dc2840cba0aa832569ab1a5da4c086d6a22b6dac187cb124aa752eaa28b5a606d"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- kactivitymanagerd, the session service behind KDE Activities (started
-- over D-Bus and by a systemd user unit), with its plugins and the
-- activities KCM, as Arch Linux builds it (with Boost's headers).
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "kactivitymanagerd",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "System service to manage user activities and track the usage patterns",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kactivitymanagerd",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "usr/share/dbus-1/services/org.kde.ActivityManager.service" },
		hints = { dnf = "kactivitymanagerd", pacman = "kactivitymanagerd" },
	},
	tags = { "kde", "plasma", "qt", "activities", "daemon" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kactivitymanagerd-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "kactivitymanagerd-" .. version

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
	sh.run(
		[[
		test -x "$ROOT/usr/lib/kactivitymanagerd"
		test -f "$ROOT/usr/lib/qt6/plugins/kactivitymanagerd1/org.kde.ActivityManager.ActivityRunner.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kactivitymanagerd1/org.kde.ActivityManager.ActivityTemplates.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kactivitymanagerd1/org.kde.ActivityManager.GlobalShortcuts.so"
		test -f "$ROOT/usr/lib/systemd/user/plasma-kactivitymanagerd.service"
		test -f "$ROOT/usr/lib/libkactivitymanagerd_plugin.so"
		test -f "$ROOT/usr/share/dbus-1/services/org.kde.ActivityManager.service"
	]],
		{ VER = version }
	)
	return true
end
