local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"893fb4c75e5ded4bd365830a9b9e4ac93da7a20a1d889b554d7ab3f50925494173f9dd7d7af9c574ac5cbcab9402b97f2640362d22fa0bfc02eb008a917415f3"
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
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
}

-- Breeze, Plasma's visual style, as Arch Linux builds it: the Qt 6 widget
-- style, the KWin decoration, colour schemes, wallpapers and kcursorgen,
-- with the cursor themes split out as Arch Linux's breeze-cursors.
-- The Qt 5 style (Arch Linux's breeze5, -DBUILD_QT5) is left out: it needs
-- KDE Frameworks 5, which Zoidberg does not have.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main:    the style, decoration, KCMs and artwork
--   cursors: the Breeze and Breeze Light cursor themes

metadata({
	name = "breeze",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Artwork, styles and assets for the Breeze visual style for the Plasma Desktop",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/breeze",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
		main = { "breeze-settings6", "kcursorgen" },
		cursors = {},
	},
	sub_provides = {
		main = {},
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
			files = { "usr/share/color-schemes/BreezeDark.colors" },
			hints = { dnf = "plasma-breeze", pacman = "breeze" },
		},
		cursors = {
			files = { "usr/share/icons/breeze_cursors/index.theme" },
			hints = { dnf = "breeze-cursor-theme", pacman = "breeze-cursors" },
		},
	},
	tags = { "kde", "plasma", "qt", "theme", "style", "artwork" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/breeze-"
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
					"zoi:@main/kde/frameworkintegration:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-svg:dev",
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
					"zoi:@main/kde/breeze-icons",
					"zoi:@main/kde/breeze:cursors",
					"zoi:@main/kde/frameworkintegration",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdecoration",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-svg",
				},
			},
			cursors = {},
		},
	},
})

local src = "breeze-" .. version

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
			"usr/share/icons/breeze_cursors",
			"usr/share/icons/Breeze_Light",
		})
	elseif sub == "cursors" then
		files.keep({
			"usr/share/icons/breeze_cursors",
			"usr/share/icons/Breeze_Light",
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
			test -x "$ROOT/usr/bin/breeze-settings6"
			test -x "$ROOT/usr/bin/kcursorgen"
			test -f "$ROOT/usr/lib/qt6/plugins/kstyle_config/breezestyleconfig.so"
			test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3.kcm/kcm_breezedecoration.so"
			test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.breeze.so"
			test ! -e "$ROOT/usr/share/icons/breeze_cursors"
			test -f "$ROOT/usr/share/color-schemes/BreezeDark.colors"
		]],
		cursors = [[
			test -f "$ROOT/usr/share/icons/breeze_cursors/index.theme"
			test -f "$ROOT/usr/share/icons/Breeze_Light/index.theme"
			test -e "$ROOT/usr/share/icons/breeze_cursors/cursors/left_ptr"
			test ! -e "$ROOT/usr/bin"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
