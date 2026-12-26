local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"7dd7bd94d2da0ffbbce07d7d54f9ae1a829461bfa4b39c07040f93673149ca0bcdc0eb16ad9a30ffd6f5b0d57a385b6010edd2221d330aec78a94baf3faf76f2"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- KDE Activities' client library and command-line tool, with the QML
-- bindings, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the library, QML module, tool and data
--   dev:  the headers, .so link, CMake package and pkg-config file

metadata({
	name = "activities",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Core components for KDE Activities",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-activities",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "plasma-activities-cli6" },
		dev = {},
	},
	sub_provides = {
		main = { "libPlasmaActivities.so" },
		dev = {},
	},
	replaces = { "@main/kde/plasma-activities<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libPlasmaActivities.so.7" },
			hints = { dnf = "plasma-activities", pacman = "plasma-activities" },
		},
	},
	tags = { "kde", "plasma", "qt", "activities", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-activities-"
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
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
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
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/qt6/base",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/plasma/activities",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "plasma-activities-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libPlasmaActivities.so",
	"usr/lib/pkgconfig",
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
			test -e "$ROOT/usr/lib/libPlasmaActivities.so.7"
			test -x "$ROOT/usr/bin/plasma-activities-cli6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/activities/qmldir"
			test ! -e "$ROOT/usr/lib/libPlasmaActivities.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/PlasmaActivities"
			grep -q "$VER" "$ROOT/usr/lib/cmake/PlasmaActivities/PlasmaActivitiesConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libPlasmaActivities.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion PlasmaActivities)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
