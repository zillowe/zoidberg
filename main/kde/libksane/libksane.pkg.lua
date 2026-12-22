local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"73884c3323f6cff3fc4fdf7992277757e8baf211ba88fb9aa4aa04f4197fb8f1c10ccb0cc4a3aeae8afd10e649b5485ade65b68233f31fe0256f0ca725499b74"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- libksane, KDE's scanner widgets over @main/kde/ksanecore, with scanner
-- passwords kept in KWallet, as Arch Linux builds it.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.
--   main: the library, icons and translations
--   dev:  the headers, .so link and CMake package

metadata({
	name = "libksane",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An image scanning library",
	website = "https://invent.kde.org/graphics/libksane",
	git = "https://invent.kde.org/graphics/libksane",
	license = "CC0-1.0 AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libKSaneWidgets6.so" },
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
			libs = { "libKSaneWidgets6.so.6" },
			hints = { dnf = "libksane", pacman = "libksane" },
		},
	},
	tags = { "kde", "qt6", "library", "scanner", "widgets" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libksane-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/ksanecore:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwallet:dev",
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
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/ksanecore",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/ksanecore:dev",
					"zoi:@main/kde/libksane",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libksane-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKSaneWidgets6.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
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
			test -e "$ROOT/usr/lib/libKSaneWidgets6.so.6"
			readelf -d "$ROOT/usr/lib/libKSaneWidgets6.so.6" | grep -q 'libKSaneCore6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKSaneWidgets6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KSaneWidgets6/KSaneWidget"
			test -f "$ROOT/usr/include/KSaneWidgets6/ksane_export.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KSaneWidgets6/KSaneWidgets6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKSaneWidgets6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
