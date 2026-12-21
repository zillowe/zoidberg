local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"3785e34bc784e775f4856d2968ffb3ca9ce4201303ee46f6566322b806be36dec4ec7f6b0fd74b702e3236bde9614234ee2af0920e818186c4ff0cc2c32db34f"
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
}

-- Plasma5Support, the data engines and services the Plasma 5 API offered
-- (time, power management, executable, geolocation, weather ions,
-- activities), as Arch Linux builds it: with the IP geolocation engine
-- (NetworkManagerQt), the GPS geolocation engine (libgps, @main/gpsd) and
-- the activities engine.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, plugins, QML module and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "plasma5support",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Support components for porting from KF5/Qt5 to KF6/Qt6",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma5support",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later",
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
			"libPlasma5Support.so",
			"libplasma-geolocation-interface.so",
			"libweather_ion.so",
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
			libs = { "libPlasma5Support.so.6" },
			hints = { dnf = "plasma5support", pacman = "plasma5support" },
		},
	},
	tags = { "kde", "plasma", "qt", "desktop", "library", "compatibility" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma5support-"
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
					"zoi:@main/gpsd:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kholidays:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kunitconversion:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/plasma-activities:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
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
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kholidays",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidletime",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kunitconversion",
					"zoi:@main/kde/libksysguard",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/solid",
				},
				optional = {
					"zoi:@main/gpsd: GPS-based geolocation data engine",
					"zoi:@main/kde/networkmanager-qt: IP-based geolocation data engine",
					"zoi:@main/kde/plasma-activities: activities data engine",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/plasma5support",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "plasma5support-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libPlasma5Support.so",
	"usr/lib/libplasma-geolocation-interface.so",
	"usr/lib/libweather_ion.so",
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
			test -e "$ROOT/usr/lib/libPlasma5Support.so.6"
			test -e "$ROOT/usr/lib/libplasma-geolocation-interface.so.6"
			test -e "$ROOT/usr/lib/libweather_ion.so.7"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma5support/dataengine/plasma_engine_activities.so"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma5support/dataengine/plasma_engine_apps.so"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma5support/dataengine/plasma_engine_bbcukmet.so"
			readelf -d "$ROOT/usr/lib/qt6/plugins/plasma5support/geolocationprovider/plasma-geolocation-gps.so" | grep -q 'libgps\.so'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/plasma5support/qmldir"
			test ! -e "$ROOT/usr/lib/libPlasma5Support.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/Plasma5Support"
			test -d "$ROOT/usr/include/plasma"
			test -d "$ROOT/usr/include/plasma5support"
			grep -q "$VER" "$ROOT/usr/lib/cmake/Plasma5Support/Plasma5SupportConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libPlasma5Support.so"
			test -L "$ROOT/usr/lib/libplasma-geolocation-interface.so"
			test -L "$ROOT/usr/lib/libweather_ion.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
