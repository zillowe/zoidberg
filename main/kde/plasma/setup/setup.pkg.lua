local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature.
local sha512 =
	"47b8d7376db57d091c535679142493f994605afe774f9e6f3d57e4a5a17745576c77340e3f0eff76ff1f19afce572aa1d53566d7c2d377a489d1d94dcd9aaa08"
-- Plasma's release managers, the keys @main/kde/plasma/welcome uses (Arch
-- Linux's list for Plasma; the releases are signed by these).
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"GPL-3.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma Setup, Plasma's first-boot setup (language, keyboard layout, time
-- zone, the first user account), which Fedora KDE runs instead of
-- initial-setup. Arch Linux does not package it; this builds it as Fedora
-- does, without Fedora's downstream patches (its wallpaper and Fedora
-- look-and-feel), helpers in /usr/lib as the other Plasma recipes. It
-- installs a systemd unit (plasma-setup.service), a system user and
-- tmpfiles entries, and polkit rules for its KAuth helper; the image
-- decides whether to enable the unit for a first boot. The keyboard page
-- uses the keyboard settings module's QML from @main/kde/plasma/desktop.
-- Upstream's tests are not built (Fedora builds without them); test()
-- checks the staged files.

metadata({
	name = "setup",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Initial setup for systems using KDE Plasma",
	website = "https://invent.kde.org/plasma/plasma-setup",
	git = "https://invent.kde.org/plasma/plasma-setup",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-setup<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/systemd/system/plasma-setup.service" },
		hints = { dnf = "plasma-setup" },
	},
	tags = { "kde", "qt6", "plasma", "first-boot", "setup" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-setup-"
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
					"zoi:@core/cracklib",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/kpackage:dev",
					-- CMake requires the QML module of its keyboard settings.
					"zoi:@main/kde/plasma/desktop",
					"zoi:@main/kde/plasma/workspace:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cracklib",
			"zoi:@core/dbus",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/libkscreen",
			"zoi:@main/kde/plasma/desktop",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/svg",
		},
	},
})

local src = "plasma-setup-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			-- As the other Plasma recipes: helpers in /usr/lib.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	-- A static helper library of the QML plugin's build, which Fedora also
	-- deletes.
	sh.run([[rm -f "$ROOT/usr/lib/libcomponentspluginplugin.a"]])
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	sh.run([[
		test -f "$ROOT/usr/lib/systemd/system/plasma-setup.service"
		ls "$ROOT"/usr/lib/sysusers.d/plasma-setup* >/dev/null
		ls "$ROOT"/usr/lib/tmpfiles.d/plasma-setup* >/dev/null
		ls "$ROOT"/usr/lib/plasma-setup* >/dev/null
		ls "$ROOT"/usr/lib/kf6/kauth/plasma-setup* >/dev/null
		test -d "$ROOT/usr/lib/qt6/qml/org/kde/plasmasetup"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/plasmasetup.so"
		test -f "$ROOT/etc/xdg/plasmasetuprc"
		ls "$ROOT"/usr/share/polkit-1/actions/org.kde.plasmasetup.* >/dev/null
		test ! -e "$ROOT/usr/lib/libcomponentspluginplugin.a"
	]])
	return true
end
