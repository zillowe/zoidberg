local version = ZOI.VERSION or "1.16.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512; Fedora has 1.16.1), and the release is checked against its
-- signature, made with a key Arch Linux lists.
local sha512 =
	"7ef2a4cf16e9fdad6afec6318576e87b1573020f915230cef7f85c6d3ecedc24fdcb731dbd6bb44dba063b37b11e579df3dc1275f4cb2e7d4cbb1a0e86acae50"
-- The signer of this release, one of the keys Arch Linux lists (with
-- Bhushan Shah's older key).
local signing_keys = {
	"39FFA93CAE9C6AFC212AD00202325448204E452A", -- Carl Schwan
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Kirigami Addons, the extra Kirigami components KDE applications and
-- Plasma use (form cards, date and time pickers, settings pages, the about
-- page, the StatefulApp library), as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, QML modules and data
--   dev:  the headers, .so links, CMake package and KDevelop templates

metadata({
	name = "kirigami-addons",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Add-ons for the Kirigami framework",
	website = "https://invent.kde.org/libraries/kirigami-addons",
	git = "https://invent.kde.org/libraries/kirigami-addons",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {
			"libKirigamiAddonsComponents.so",
			"libKirigamiAddonsStatefulApp.so",
			"libKirigamiApp.so",
		},
		dev = {},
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
			libs = { "libKirigamiAddonsComponents.so.6" },
			hints = { dnf = "kf6-kirigami-addons", pacman = "kirigami-addons" },
		},
	},
	tags = { "kde", "qt", "kirigami", "library", "qml", "ui" },
	sources = {
		{
			url = "https://download.kde.org/stable/kirigami-addons/kirigami-addons-"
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
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/sonnet:dev",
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
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-multimedia",
					"zoi:@main/kde/sonnet",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kirigami-addons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKirigamiAddonsComponents.so",
	"usr/lib/libKirigamiAddonsStatefulApp.so",
	"usr/lib/libKirigamiApp.so",
	"usr/share/kdevappwizard",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKirigamiAddonsComponents.so.6"
			test -e "$ROOT/usr/lib/libKirigamiAddonsStatefulApp.so.6"
			test -e "$ROOT/usr/lib/libKirigamiApp.so.6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigamiaddons/actions/labs/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kirigamiaddons/actions/qmldir"
			test ! -e "$ROOT/usr/lib/libKirigamiAddonsComponents.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KirigamiAddons"
			test -d "$ROOT/usr/include/KirigamiAddonsStatefulApp"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6KirigamiAddons/KF6KirigamiAddonsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKirigamiAddonsComponents.so"
			test -L "$ROOT/usr/lib/libKirigamiAddonsStatefulApp.so"
			test -L "$ROOT/usr/lib/libKirigamiApp.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
