local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"8f9e594f5b2565499a7e056a2fac073784a29f5d735b20329a74d58ab13dcfdf9c8b0d5d34cb18dec23a66cf648a796fa179a6fcaadce274b743c100cb75e6dc"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Baloo's widgets (file metadata and tags), the tags file item action and
-- the file properties plugin, as Arch Linux builds them.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching filemetadataitemcounttest are left out, as Alpine Linux leaves
-- them out.
--   main: the library, plugins, extractor helper and translations
--   dev:  the headers, .so link and CMake package

metadata({
	name = "baloo-widgets",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Widgets for Baloo",
	website = "https://invent.kde.org/libraries/baloo-widgets",
	git = "https://invent.kde.org/libraries/baloo-widgets",
	license = "GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "baloo_filemetadata_temp_extractor" },
		dev = {},
	},
	sub_provides = {
		main = { "libKF6BalooWidgets.so" },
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
			libs = { "libKF6BalooWidgets.so.6" },
			hints = { dnf = "baloo-widgets", pacman = "baloo-widgets" },
		},
	},
	tags = { "kde", "qt6", "library", "baloo", "metadata", "widgets" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/baloo-widgets-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/baloo:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/baloo",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/baloo-widgets",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "baloo-widgets-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6BalooWidgets.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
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
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				dbus-run-session -- ctest --test-dir build --output-on-failure -E 'filemetadataitemcounttest'
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6BalooWidgets.so.6"
			test -x "$ROOT/usr/bin/baloo_filemetadata_temp_extractor"
			readelf -d "$ROOT/usr/lib/libKF6BalooWidgets.so.6" | grep -q 'libKF6Baloo'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/tagsfileitemaction.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/propertiesdialog/baloofilepropertiesplugin.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKF6BalooWidgets.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/BalooWidgets/Baloo/FileMetaDataWidget"
			test -f "$ROOT/usr/include/KF6/BalooWidgets/Baloo/TagWidget"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6BalooWidgets/KF6BalooWidgetsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6BalooWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
