local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5c85952a8b58c6583c8cb309a81538f1be27b4db7546fbccae6c2eba65581eba5a03bf04ac5c3369cbde72ee469516c6853407f1b2eeb81e8d552db3ce7a8056"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the libraries and QML modules
--   dev:  headers, .so links and CMake packages

metadata({
	name = "prison",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A barcode API to produce QRCode barcodes and DataMatrix barcodes",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/prison",
	license = "BSD-3-Clause AND CC0-1.0 AND MIT",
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
			"libKF6Prison.so",
			"libKF6PrisonScanner.so",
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
			libs = { "libKF6Prison.so.6" },
			hints = { dnf = "kf6-prison", pacman = "prison" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "barcode", "qrcode" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/prison-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/qrencode",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libdmtx:dev",
					"zoi:@main/zxing-cpp:dev",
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
					"zoi:@core/qrencode",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-multimedia",
					"zoi:@main/libdmtx",
					"zoi:@main/zxing-cpp",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/prison",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
				},
			},
		},
	},
})

local src = "prison-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, offscreen.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6Prison.so.6"
			test -e "$ROOT/usr/lib/libKF6PrisonScanner.so.6"
			readelf -d "$ROOT/usr/lib/libKF6Prison.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/prison/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/prison/scanner/qmldir"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/Prison/Prison/barcode.h"
			test -f "$ROOT/usr/lib/cmake/KF6Prison/KF6PrisonConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KF6PrisonScanner/KF6PrisonScannerConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6Prison.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
