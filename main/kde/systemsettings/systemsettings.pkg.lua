local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5cb2e09139bc47d22f9aa2fcf06e65cf73c535047eb52303dc6f3a04f436e19a1122fcc63d2ed01b7f99e66a24ecc3d5b5d3471cd0585070ed2e2e49496754ab"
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
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.1-or-later",
	"LicenseRef-KDE-Accepted-GPL",
}

-- System Settings, the Plasma settings application that hosts the KCMs,
-- with its KRunner plugin, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "systemsettings",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE system manager for hardware, software, and workspaces",
	long_description = [[
System Settings is where KDE Plasma is set up.

- Colors, themes, fonts and wallpapers
- Displays, sound, power and printers
- Mouse, touchpad, keyboard and shortcuts
- Networks and Bluetooth
- Users, privacy and default applications

A search finds a setting by its name, and changed settings can be highlighted.
]],
	screenshots = {
		{ url = "https://kde.org/content/plasma-desktop/systemsettings.png", caption = "Quick Settings" },
		{ url = "https://kde.org/announcements/plasma/6/6.5.0/system_settings_app_permissions.png", caption = "What applications may do" },
	},
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/systemsettings",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.1-or-later AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "systemsettings" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "systemsettings" },
		hints = { dnf = "plasma-systemsettings", pacman = "systemsettings" },
	},
	tags = { "kde", "plasma", "qt", "settings" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/systemsettings-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/plasma/activities:dev",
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
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/krunner",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/plasma/activities",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
})

local src = "systemsettings-" .. version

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
	sh.run(
		[[
		test -x "$ROOT/usr/bin/systemsettings"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/krunner/krunner_systemsettings.so"
	]],
		{ VER = version }
	)
	return true
end
