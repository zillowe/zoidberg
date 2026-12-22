local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"50d4dee254959e263aa7b83d19404d80074e83ca42a862f00d7f374facfd9be93c6b0e793edf4ec8ebd8e9201a6c45661cedbe8d3f52cc8b09cddcf4124b9908"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"GPL-2.0-or-later",
}

-- libkexiv2, KDE's Qt 6 wrapper around Exiv2 (@main/exiv2) for reading and
-- writing picture metadata (EXIF, IPTC, XMP), as Arch Linux builds it.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.
--   main: the library
--   dev:  the headers, .so link and CMake package

metadata({
	name = "libkexiv2",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library to manipulate pictures metadata",
	website = "https://invent.kde.org/graphics/libkexiv2",
	git = "https://invent.kde.org/graphics/libkexiv2",
	license = "BSD-3-Clause AND GPL-2.0-or-later",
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
		main = { "libKExiv2Qt6.so" },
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
			libs = { "libKExiv2Qt6.so.0" },
			hints = { dnf = "libkexiv2-qt6", pacman = "libkexiv2" },
		},
	},
	tags = { "kde", "qt6", "library", "exif", "metadata", "graphics" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libkexiv2-"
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
					"zoi:@main/exiv2:dev",
					"zoi:@main/kde/extra-cmake-modules",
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
					"zoi:@main/exiv2",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/exiv2:dev",
					"zoi:@main/kde/libkexiv2",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libkexiv2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKExiv2Qt6.so",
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
			test -e "$ROOT/usr/lib/libKExiv2Qt6.so.0"
			readelf -d "$ROOT/usr/lib/libKExiv2Qt6.so.0" | grep -q 'libexiv2'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKExiv2Qt6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KExiv2Qt6/KExiv2/KExiv2"
			test -f "$ROOT/usr/include/KExiv2Qt6/KExiv2/KExiv2Data"
			test -f "$ROOT/usr/lib/cmake/KExiv2Qt6/KExiv2Qt6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKExiv2Qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
