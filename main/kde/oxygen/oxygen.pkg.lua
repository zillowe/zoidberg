local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"17e70533728e47eea3316a5a89e61ad6b626bb9d09b152a50375d3ea38d9f469f039b5764b645b0277898bb61c771c4b08a53f91605b02a694a85b4a137a683f"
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
	"GPL-3.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Oxygen, KDE 4's visual style, as Arch Linux builds it: the Qt 6 widget
-- style, the KWin decoration, colour schemes, the look-and-feel and desktop
-- theme, with the cursor themes split out as Arch Linux's oxygen-cursors.
-- The Qt 5 style (Arch Linux's oxygen5, -DBUILD_QT5) is left out: it needs
-- KDE Frameworks 5, which Zoidberg does not have.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main:    the style, decoration, KCMs and artwork
--   cursors: the Oxygen and KDE Classic cursor themes

metadata({
	name = "oxygen",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE Oxygen style",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/oxygen",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "cursors" },
	main_subs = { "main", "cursors" },
	sub_bins = {
		main = { "oxygen-demo6", "oxygen-settings6" },
		cursors = {},
	},
	sub_provides = {
		main = { "liboxygenstyle6.so", "liboxygenstyleconfig6.so" },
		cursors = {},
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
			libs = { "liboxygenstyle6.so.6" },
			hints = { dnf = "plasma-oxygen", pacman = "oxygen" },
		},
		cursors = {
			files = { "usr/share/icons/Oxygen_White/index.theme" },
			hints = { dnf = "oxygen-cursor-themes", pacman = "oxygen-cursors" },
		},
	},
	tags = { "kde", "plasma", "qt", "theme", "style", "artwork" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/oxygen-"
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
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/frameworkintegration:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libxcb",
					"zoi:@main/kde/frameworkintegration",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdecoration",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/oxygen-icons",
					"zoi:@main/kde/oxygen:cursors",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			cursors = {},
		},
	},
})

local src = "oxygen-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_QT5=OFF",
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove({
			"usr/share/icons/KDE_Classic",
			"usr/share/icons/Oxygen_*",
		})
	elseif sub == "cursors" then
		files.keep({
			"usr/share/icons/KDE_Classic",
			"usr/share/icons/Oxygen_*",
		})
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/liboxygenstyle6.so.6"
			test -e "$ROOT/usr/lib/liboxygenstyleconfig6.so.6"
			test -x "$ROOT/usr/bin/oxygen-demo6"
			test -x "$ROOT/usr/bin/oxygen-settings6"
			test -f "$ROOT/usr/lib/qt6/plugins/kstyle_config/kstyle_oxygen_config.so"
			test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3.kcm/kcm_oxygendecoration.so"
			test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.oxygen.so"
			test ! -e "$ROOT/usr/share/icons/KDE_Classic"
		]],
		cursors = [[
			test -f "$ROOT/usr/share/icons/KDE_Classic/index.theme"
			test -f "$ROOT/usr/share/icons/Oxygen_White/index.theme"
			test ! -e "$ROOT/usr/lib"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
