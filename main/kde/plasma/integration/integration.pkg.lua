local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"28de76a78b0f4e1c97613c0518ab6824c4f7641ff515943de192857da71e55a557f52ce5a39aeb525deb57fb4fd85c24c9ccbf31a3cdc81a4e3a018043d24766"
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
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-KFQF-Accepted-GPL",
}

-- The KDE platform theme Qt 6 applications load in Plasma (file dialogs,
-- icons, colours and fonts from the Plasma settings), as Arch Linux builds
-- its plasma-integration package, with the Noto and Hack fonts as runtime
-- dependencies. The KDE portal backend is not one (nor at Arch Linux any
-- more): it needs plasma-workspace, which needs this package.
-- The Qt 5 half (Arch Linux's plasma5-integration, -DBUILD_QT5) is left
-- out: it needs KDE Frameworks 5, which Zoidberg does not have.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "integration",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt Platform Theme integration plugins for the Plasma workspaces",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-integration",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND LicenseRef-KFQF-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-integration<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "usr/lib/qt6/plugins/platformthemes/KDEPlasmaPlatformTheme6.so" },
		hints = { dnf = "plasma-integration", pacman = "plasma-integration" },
	},
	tags = { "kde", "plasma", "qt", "integration", "platform-theme" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-integration-"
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
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/plasma/wayland-protocols",
					"zoi:@main/kde/qqc2-breeze-style",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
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
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcursor",
			"zoi:@main/fonts/noto-fonts",
			"zoi:@main/fonts/ttf-hack",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/qqc2-breeze-style",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
})

local src = "plasma-integration-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_QT5=OFF",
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
		test -f "$ROOT/usr/lib/qt6/plugins/platformthemes/KDEPlasmaPlatformTheme6.so"
	]],
		{ VER = version }
	)
	return true
end
