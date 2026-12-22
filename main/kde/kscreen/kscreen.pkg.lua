local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5a8ccfbf344911f23af752988af0135a74f2d1bcfd9acbf4326e208ca33b6079afe4913ebcd2d0f1ebd8800297d37bf35d731b2d289f1f69a904bc7cb4f54b04"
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
	"LGPL-2.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
}

-- KScreen, Plasma's display configuration (the display KCM, the kded module
-- that applies saved layouts, the OSD service, the applet and
-- kscreen-console, kscreenctl and hdrcalibrator), as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "kscreen",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE screen management software",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kscreen",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "hdrcalibrator", "kscreen-console", "kscreenctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hdrcalibrator" },
		hints = { dnf = "kscreen", pacman = "kscreen" },
	},
	tags = { "kde", "plasma", "qt", "display", "settings" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kscreen-"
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
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kimageformats:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/layer-shell-qt:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma5support:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
			"zoi:@core/wayland",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kimageformats",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/layer-shell-qt",
			"zoi:@main/kde/libkscreen",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma5support",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
	},
})

local src = "kscreen-" .. version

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
		test -x "$ROOT/usr/bin/hdrcalibrator"
		test -x "$ROOT/usr/bin/kscreen-console"
		test -x "$ROOT/usr/bin/kscreenctl"
		test -x "$ROOT/usr/lib/kscreen_osd_service"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.kscreen.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_kscreen.so"
		test -f "$ROOT/usr/lib/systemd/user/plasma-kscreen-osd.service"
	]],
		{ VER = version }
	)
	return true
end
