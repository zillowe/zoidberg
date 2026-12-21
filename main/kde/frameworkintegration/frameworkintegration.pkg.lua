local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"dafc8ab116fdf4fe5f751b97abbf4bf8509c48de9572ce8a08b6a12755976d8e3904c46369463f704cf0e7e18d7aae6c403b8d485a0a42b2ecb24394f4c5a640"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KDE's workspace integration as Arch Linux builds it: libKF6Style, the
-- platform plugin and the KPackage install handlers (KNewStuff and
-- AppStream, resolving dependencies through AppStreamQt and PackageKit).
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them).
--   main: the libraries, programs, plugins and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "frameworkintegration",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Framework providing components to allow applications to integrate with a KDE Workspace",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/frameworkintegration",
	license = "CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libKF6Style.so" },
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
			libs = { "libKF6Style.so.6" },
			hints = { dnf = "kf6-frameworkintegration", pacman = "frameworkintegration" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "desktop", "integration" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/frameworkintegration-"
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
					"zoi:@main/appstream:qt",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/packagekit-qt6:dev",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@main/appstream:qt",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/packagekit-qt6",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/frameworkintegration",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "frameworkintegration-" .. version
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
		local skip = ""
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
			test -e "$ROOT/usr/lib/libKF6Style.so.6"
			readelf -d "$ROOT/usr/lib/libKF6Style.so.6" | grep -q 'libKF6ColorScheme'
			test -x "$ROOT/usr/lib/kf6/kpackagehandlers/appstreamhandler"
			test -x "$ROOT/usr/lib/kf6/kpackagehandlers/knshandler"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/FrameworkIntegrationPlugin.so"
			test ! -e "$ROOT/usr/lib/libKF6Style.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/FrameworkIntegration"
			test -d "$ROOT/usr/include/KF6/KStyle"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6FrameworkIntegration/KF6FrameworkIntegrationConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6Style.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
