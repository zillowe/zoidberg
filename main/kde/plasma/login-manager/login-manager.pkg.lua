local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"80ebd87f47a25a5109ce1316eb2b2e132257bfc452531251e9362adc0c0e9a397137624ef4a8000dd6b3c4d0839f33e94350b711d3edf5e023fc244d170e9357"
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
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LicenseRef-KDE-Accepted-GPL",
}

-- Plasma Login Manager, Plasma's Wayland display manager (a fork of SDDM
-- running the greeter in a KWin Wayland session; no X server), as Arch
-- Linux builds it: the daemon and its systemd unit, the greeter, the KCM
-- and its KAuth helper, with the D-Bus policy renamed to
-- plasma_org.freedesktop.DisplayManager.conf so it can sit beside another
-- display manager's.
-- The PAM files are upstream's Arch Linux set (-DPAM_OS_CONFIGURATION=arch:
-- system-login from @core/pambase; upstream would otherwise pick them from
-- the build host's os-release and stop on an unknown one), installed to
-- upstream's default /usr/lib/pam.d (-DPAM_CONFIG_DIR) as in Arch Linux:
-- Linux-PAM always reads it after /etc/pam.d (PAM_CONFIG_DIST_D in
-- libpam/pam_private.h), so an admin's copy in /etc/pam.d overrides them.
-- The plasmalogin user and /var/lib/plasmalogin come from the
-- sysusers.d and tmpfiles.d files (systemd's hooks).
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "login-manager",
	repo = "main/kde/plasma",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Plasma Login Manager",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-login-manager",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "plasma-login-wallpaper", "plasmalogin", "startplasma-login-wayland" },
	replaces = { "@main/kde/plasma-login-manager<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "plasmalogin" },
		hints = { dnf = "plasma-login-manager", pacman = "plasma-login-manager" },
	},
	tags = { "kde", "plasma", "qt", "display-manager", "login", "wayland" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-login-manager-"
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
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/layer-shell-qt:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma/workspace:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/pam",
			"zoi:@core/pambase",
			"zoi:@core/systemd:libs",
			"zoi:@core/xorg/libxau",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwin",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/layer-shell-qt",
			"zoi:@main/kde/libkscreen",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
})

-- A restart would end the sessions of everybody logged in.
service({
	units = {
		systemd = { "plasmalogin.service" },
	},
	restart = false,
})

local src = "plasma-login-manager-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
			"-DDBUS_CONFIG_FILENAME=plasma_org.freedesktop.DisplayManager.conf",
			"-DPAM_CONFIG_DIR=/usr/lib/pam.d",
			"-DPAM_OS_CONFIGURATION=arch",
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
		test -x "$ROOT/usr/bin/plasma-login-wallpaper"
		test -x "$ROOT/usr/bin/plasmalogin"
		test -x "$ROOT/usr/bin/startplasma-login-wayland"
		test -x "$ROOT/usr/lib/plasma-login-greeter"
		test -x "$ROOT/usr/lib/plasmalogin-helper"
		test -x "$ROOT/usr/lib/plasmalogin-helper-start-x11user"
		test -x "$ROOT/usr/lib/kf6/kauth/kcmplasmalogin_authhelper"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_plasmalogin.so"
		test -f "$ROOT/usr/lib/systemd/system/plasmalogin.service"
		test -f "$ROOT/usr/lib/systemd/user/plasma-login-kwin_wayland.service"
		test -f "$ROOT/usr/lib/systemd/user/plasma-login-wayland.target"
		test -f "$ROOT/usr/lib/systemd/user/plasma-login.service"
		test -f "$ROOT/usr/lib/systemd/user/plasma-wallpaper.service"
		test -f "$ROOT/usr/lib/sysusers.d/plasmalogin.conf"
		test -f "$ROOT/usr/lib/tmpfiles.d/plasmalogin.conf"
		grep -q 'system-login' "$ROOT/usr/lib/pam.d/plasmalogin"
		test -f "$ROOT/usr/lib/pam.d/plasmalogin-autologin"
		test -f "$ROOT/usr/lib/pam.d/plasmalogin-greeter"
		test -f "$ROOT/usr/share/dbus-1/system.d/plasma_org.freedesktop.DisplayManager.conf"
		test ! -e "$ROOT/etc/pam.d"
	]],
		{ VER = version }
	)
	return true
end
