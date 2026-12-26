local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"ada4b1647dd8f424c95b9e9ddf546cd7962000417effdad91a7e115ca4c37ae8bc894e34ffd6b703851f8a1351f738761b3c39249b48dc6f8fcdc9621c30c533"

-- As Arch Linux builds it: QtBluetooth (BlueZ, over D-Bus and libbluetooth
-- for sdpscanner) and QtNfc (PC/SC through pcsclite). Split as Fedora
-- splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "connectivity",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides access to Bluetooth hardware",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtconnectivity",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sdpscanner6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6Bluetooth.so",
			"libQt6Nfc.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-connectivity<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Bluetooth.so.6" },
			hints = { dnf = "qt6-qtconnectivity", pacman = "qt6-connectivity" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "bluetooth", "nfc" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtconnectivity-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bluez:dev",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bluez:libs",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/pcsclite",
					"zoi:@main/kde/qt6/base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/connectivity",
				},
			},
		},
	},
})

local src = "qtconnectivity-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-connectivity" or ("qt6-connectivity-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins, QML modules and tools
		-- are in place.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6Bluetooth.so.6"
			test -e "$ROOT/usr/lib/libQt6Nfc.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Bluetooth.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/lib/qt6/sdpscanner"
			readelf -d "$ROOT/usr/lib/libQt6Nfc.so.6" | grep -q 'libpcsclite'
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtBluetooth/QBluetoothDeviceDiscoveryAgent"
			test -f "$ROOT/usr/lib/cmake/Qt6Bluetooth/Qt6BluetoothConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Bluetooth)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
