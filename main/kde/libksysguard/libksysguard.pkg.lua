local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"1e68b1422f1778283b1c587c2a93e72c1f4b125e6cea8cf2368d2c48b23cfd3f86cb9f2a34ab81cf1fe57a7725a6336c5d58112487a39a741ace3142692467da"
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
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- libksysguard as Arch Linux builds it: the process and sensor libraries,
-- the sensor faces and QML modules System Monitor and the Plasma applets
-- use, the process list KAuth helper and the network helper, which gets
-- CAP_NET_RAW in the install hooks (as Arch Linux's package() sets it).
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, helpers, plugins, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "libksysguard",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to retrieve information on the current status of computer hardware",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/libksysguard",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "ksysguard-identify" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKSysGuardFormatter.so",
			"libKSysGuardSensorFaces.so",
			"libKSysGuardSensors.so",
			"libKSysGuardSystemStats.so",
			"libprocesscore.so",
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
			libs = { "libKSysGuardFormatter.so.2" },
			hints = { dnf = "libksysguard", pacman = "libksysguard" },
		},
	},
	tags = { "kde", "plasma", "qt", "monitoring", "sensors", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/libksysguard-"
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
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/lm_sensors",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/qt6-5compat:dev",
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
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/lm_sensors",
					"zoi:@core/systemd:libs",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/kquickcharts",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/qt6-5compat",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/solid",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/libksysguard",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libksysguard-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKSysGuardFormatter.so",
	"usr/lib/libKSysGuardSensorFaces.so",
	"usr/lib/libKSysGuardSensors.so",
	"usr/lib/libKSysGuardSystemStats.so",
	"usr/lib/libprocesscore.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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

-- As Arch Linux's package(): the network helper captures packets with
-- CAP_NET_RAW instead of running as root.
hooks({
	post_install = {
		[[
		h=/usr/lib/ksysguard/ksgrd_network_helper
		if [ -e "$h" ]; then setcap cap_net_raw=+ep "$h" || true; fi
		]],
	},
	post_upgrade = {
		[[
		h=/usr/lib/ksysguard/ksgrd_network_helper
		if [ -e "$h" ]; then setcap cap_net_raw=+ep "$h" || true; fi
		]],
	},
})

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKSysGuardFormatter.so.2"
			test -e "$ROOT/usr/lib/libKSysGuardSensorFaces.so.2"
			test -e "$ROOT/usr/lib/libKSysGuardSensors.so.2"
			test -e "$ROOT/usr/lib/libKSysGuardSystemStats.so.2"
			test -e "$ROOT/usr/lib/libprocesscore.so.11"
			test -x "$ROOT/usr/bin/ksysguard-identify"
			test -x "$ROOT/usr/lib/kf6/kauth/ksysguardprocesslist_helper"
			test -x "$ROOT/usr/lib/ksysguard/ksgrd_network_helper"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/packagestructure/ksysguard_sensorface.so"
			test -f "$ROOT/usr/lib/qt6/plugins/ksysguard/process/ksysguard_plugin_gpu.so"
			test -f "$ROOT/usr/lib/qt6/plugins/ksysguard/process/ksysguard_plugin_network.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/ksysguard/faces/private/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/ksysguard/faces/qmldir"
			test ! -e "$ROOT/usr/lib/libKSysGuardFormatter.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/ksysguard"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KSysGuard/KSysGuardConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKSysGuardFormatter.so"
			test -L "$ROOT/usr/lib/libKSysGuardSensorFaces.so"
			test -L "$ROOT/usr/lib/libKSysGuardSensors.so"
			test -L "$ROOT/usr/lib/libKSysGuardSystemStats.so"
			test -L "$ROOT/usr/lib/libprocesscore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
