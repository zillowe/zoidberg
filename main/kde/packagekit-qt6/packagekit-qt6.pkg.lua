local version = ZOI.VERSION or "1.1.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux builds the signed git tag, which needs a
-- checkout; the archive itself is not signed.
local sha512 =
	"2d1a2698023b82d90068a1d9c2f5847f5007971150eb0af70d76d77a24d2c917b1e349833fd743fad8ec718992a97edec268022c033df5dfa0bfcb26818603cf"
-- PackageKit's D-Bus interface descriptions, which the Qt bindings are
-- generated from, come from PackageKit's release tarball (PackageKit
-- itself is not packaged: on ZoiOS zoid answers PackageKit's D-Bus API).
-- The hash matches Fedora's sources file (SHA512).
local pk_version = "1.4.1"
local pk_sha512 =
	"887eb44e45ecff556f14518870806bd352ff2657c5c3225e4ca8861aa5407b4e4aee0824802b3948b908e5e49e48ff13299de2bbd884cc03de9adb4a0890a6c4"

-- As Arch Linux builds it: PackageKit-Qt for Qt 6, the library Plasma
-- Discover and other KDE tools talk to PackageKit with (zoid on ZoiOS).
--   main: libpackagekitqt6
--   dev:  the headers, .so link, pkg-config and CMake files

metadata({
	name = "packagekit-qt6",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt bindings for PackageKit",
	website = "https://www.freedesktop.org/software/PackageKit/",
	git = "https://github.com/PackageKit/PackageKit-Qt",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Nicoletti and the PackageKit contributors",
		website = "https://www.freedesktop.org/software/PackageKit/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpackagekitqt6.so" },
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
			libs = { "libpackagekitqt6.so.2" },
			hints = { dnf = "PackageKit-Qt6", pacman = "packagekit-qt6", apt = "libpackagekitqt6-2" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "packagekit", "dbus" },
	sources = {
		{
			url = "https://github.com/PackageKit/PackageKit-Qt/archive/v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://www.freedesktop.org/software/PackageKit/releases/PackageKit-" .. pk_version .. ".tar.xz",
			sha512 = pk_sha512,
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
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/packagekit-qt6",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "PackageKit-Qt-" .. version
local pk_src = "PackageKit-" .. pk_version
local dev_files = {
	"usr/include",
	"usr/lib/libpackagekitqt6.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		-- As cmake.configure() does it, with the interface descriptions by
		-- absolute path: without them it does not configure at all.
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DPK_INTERFACES_DIR="$PWD/$PK/src"
		]],
			{ SRC = src, PK = pk_src }
		)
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The generated proxies call PackageKit's daemon interface.
		main = [[
			test -e "$ROOT/usr/lib/libpackagekitqt6.so.2"
			readelf -d "$ROOT/usr/lib/libpackagekitqt6.so.2" | grep -q 'libQt6DBus'
			strings "$ROOT/usr/lib/libpackagekitqt6.so.2" | grep -q 'org.freedesktop.PackageKit.Transaction'
		]],
		dev = [[
			test -f "$ROOT/usr/include/PackageKitQt/PackageKit/Daemon"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion packagekitqt6)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/packagekitqt6/packagekitqt6-config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
