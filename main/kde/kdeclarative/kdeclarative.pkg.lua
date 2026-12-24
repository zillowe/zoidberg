local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"355245f999e321db54223572c33759f633912ceb180d342f05a4f23c842fbbde0a9736e5c3ebca21cf605bd4fab0ce92dbec75e2d9a74b2837e1e239d2fc1013"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
}

-- KDeclarative: QML integration of KDE Frameworks (the KQuickControls,
-- drag and drop and graphical effects modules, with the calendar events
-- plugin library). Upstream ships no automated tests.
--   main: the libraries, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "kdeclarative",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides integration of QML and KDE Frameworks",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kdeclarative",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
		main = { "libKF6CalendarEvents.so" },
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
			libs = { "libKF6CalendarEvents.so.6" },
			hints = { dnf = "kf6-kdeclarative", pacman = "kdeclarative" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "qml" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kdeclarative-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/kde/qt6/tools:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "kdeclarative-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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
			test -e "$ROOT/usr/lib/libKF6CalendarEvents.so.6"
			test -e "$ROOT/usr/lib/libkquickcontrolsprivate.so.0"
			readelf -d "$ROOT/usr/lib/libKF6CalendarEvents.so.6" | grep -q 'libQt6Core\.so\.6'
			readelf -d "$ROOT/usr/lib/libkquickcontrolsprivate.so.0" | grep -q 'libQt6Qml\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kquickcontrols/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kquickcontrolsaddons/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6CalendarEvents.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KDeclarative"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6Declarative/KF6DeclarativeConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6CalendarEvents.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
