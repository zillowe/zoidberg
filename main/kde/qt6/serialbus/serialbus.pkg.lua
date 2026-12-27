local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"37ad1d9612ee404e11b939b89c78b208087807ffaf5c2e712fb393ef3dd6af49ce806fce75dbcdce1a2ae57062701733fef490a5d94a682e2a359d040fd61a5b"

-- As Arch Linux builds it: Qt Serial Bus (CAN bus with the SocketCAN,
-- virtual, PassThru, PEAK and TinyCAN plugins, which load the vendor
-- libraries at run time when present; Modbus over serial and TCP) and the
-- canbusutil tool (canbusutil6 in /usr/bin). Split as Fedora splits it:
--   main: the libraries, plugins, QML modules and tools
--   dev:  headers, .so links, CMake packages, pkg-config files, mkspecs,
--         metatypes and module descriptions

metadata({
	name = "serialbus",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt module for general purpose serial bus access",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtserialbus",
	license = "GPL-3.0-only",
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
		main = { "canbusutil6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libQt6SerialBus.so",
		},
		dev = {},
	},
	replaces = { "@main/kde/qt6-serialbus<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6SerialBus.so.6" },
			hints = { dnf = "qt6-qtserialbus", pacman = "qt6-serialbus" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "canbus", "modbus" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtserialbus-everywhere-src-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/serialport:dev",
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
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/serialport",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/serialbus",
					"zoi:@main/kde/qt6/serialport:dev",
				},
			},
		},
	},
})

local src = "qtserialbus-everywhere-src-" .. version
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
	local dir = sub == "main" and "qt6-serialbus" or ("qt6-serialbus-" .. sub)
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
			test -e "$ROOT/usr/lib/libQt6SerialBus.so.6"
			readelf -d "$ROOT/usr/lib/libQt6SerialBus.so.6" | grep -q 'libQt6SerialPort\.so\.6'
			p="$ROOT/usr/lib/qt6/plugins/canbus"
			test -f "$p/libqtsocketcanbus.so"
			test -f "$p/libqtvirtualcanbus.so"
			"$ROOT/usr/lib/qt6/bin/canbusutil" --help | grep -q 'canbusutil'
			test -L "$ROOT/usr/bin/canbusutil6"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtSerialBus/QCanBus"
			test -f "$ROOT/usr/lib/cmake/Qt6SerialBus/Qt6SerialBusConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6SerialBus)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
