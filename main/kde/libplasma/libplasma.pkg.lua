local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"310fef4a391c12d78a940616f1c7bd2e25566b66b61a453575777ae51282642895f9944c0576929c7470242b3dbfeceeb2f078bc93f2959f3120319e5e8fdd92"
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
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"Qt-LGPL-exception-1.1",
}

-- libplasma, the Plasma shell's library and runtime (libPlasma,
-- libPlasmaQuick, the Plasma QML modules, the default desktop theme and the
-- KDevelop templates), as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, plugins, QML modules and data
--   dev:  the headers, .so links, CMake packages, Qt metatypes and KDevelop
--         templates

metadata({
	name = "libplasma",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plasma library and runtime components",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/libplasma",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libPlasma.so", "libPlasmaQuick.so" },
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
			libs = { "libPlasma.so.8" },
			hints = { dnf = "libplasma", pacman = "libplasma" },
		},
	},
	tags = { "kde", "plasma", "qt", "desktop", "library", "qml" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/libplasma-"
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
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/kde/qt6-5compat:dev",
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
					"zoi:@core/wayland",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/plasma-activities",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-svg",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					-- Its CMake package looks for it.
					"zoi:@main/kde/kirigami:dev",
				},
			},
		},
	},
})

local src = "libplasma-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libPlasma.so",
	"usr/lib/libPlasmaQuick.so",
	"usr/lib/qt6/metatypes",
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
			test -e "$ROOT/usr/lib/libPlasma.so.8"
			test -e "$ROOT/usr/lib/libPlasmaQuick.so.8"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kirigami/platform/KirigamiPlasmaStyle.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/plasma_applet.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/plasma_containmentactions.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/components/mobiletextselection/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/components/qmldir"
			test ! -e "$ROOT/usr/lib/libPlasma.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/Plasma"
			test -d "$ROOT/usr/include/PlasmaQuick"
			grep -q "$VER" "$ROOT/usr/lib/cmake/Plasma/PlasmaConfigVersion.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/PlasmaQuick/PlasmaQuickConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libPlasma.so"
			test -L "$ROOT/usr/lib/libPlasmaQuick.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
