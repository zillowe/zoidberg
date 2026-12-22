local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"2112056d6027d848d2a18e624e8a9b1bcbfc508f58c07b00dd268a1e3c9ab26c7ae8da37f1deb4d5c9fa10344c525cc77760f293b2241bab33cdd60e7923523c"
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
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-KFQF-Accepted-GPL",
}

-- The org.kde.desktop Qt Quick Controls style and Kirigami platform
-- plugin, drawing controls with the desktop's QStyle, icons (KIconThemes)
-- and colors (KColorScheme).
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the tests
-- matching animationspeedmodifiertest are left out, as Alpine Linux leaves
-- them out.
--   main: the plugins, QML modules and data
--   dev:  the CMake package

metadata({
	name = "qqc2-desktop-style",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A style for Qt Quick Controls 2 to make it follow your desktop theme",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/qqc2-desktop-style",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND LicenseRef-KFQF-Accepted-GPL",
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
		main = {},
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
			files = { "/usr/lib/qt6/qml/org/kde/desktop/qmldir" },
			hints = { dnf = "kf6-qqc2-desktop-style", pacman = "qqc2-desktop-style" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "qml", "style", "theme" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/qqc2-desktop-style-"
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
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/sonnet",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qqc2-desktop-style",
				},
			},
		},
	},
})

local src = "qqc2-desktop-style-" .. version
local dev_files = {
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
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
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		local skip = "animationspeedmodifiertest"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kirigami/platform/org.kde.desktop.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/desktop/qmldir"
		]],
		dev = [[
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6QQC2DesktopStyle/KF6QQC2DesktopStyleConfigVersion.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
