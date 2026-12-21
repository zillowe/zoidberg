local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"9d27affedf16ba6978c96f553eb6497662e126f6e46e9d3fd89a6b0306828360f854fdf298c49af414afc322d9cc7baf1f0fb951df6ff8bebb4dc185c2835faa"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-or-later",
}

-- QMobipocket, KDE's library for reading Mobipocket (MOBI) e-books, as Arch
-- Linux builds it. Okular's MOBI generator, the MOBI thumbnailer
-- (@main/kde/kdegraphics-thumbnailers) and @main/kde/kfilemetadata's MOBI
-- extractor use it.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.
--   main: the library
--   dev:  the headers, .so link and CMake package

metadata({
	name = "kdegraphics-mobipocket",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library to handle mobipocket files",
	website = "https://invent.kde.org/graphics/kdegraphics-mobipocket",
	git = "https://invent.kde.org/graphics/kdegraphics-mobipocket",
	license = "GPL-2.0-or-later",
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
		main = { "libQMobipocket6.so" },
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
			libs = { "libQMobipocket6.so.3" },
			hints = { dnf = "kdegraphics-mobipocket", pacman = "kdegraphics-mobipocket" },
		},
	},
	tags = { "kde", "qt6", "library", "ebook", "mobipocket" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdegraphics-mobipocket-"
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
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kdegraphics-mobipocket",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kdegraphics-mobipocket-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libQMobipocket6.so",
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
			test -e "$ROOT/usr/lib/libQMobipocket6.so.3"
			readelf -d "$ROOT/usr/lib/libQMobipocket6.so.3" | grep -q 'libQt6Gui'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libQMobipocket6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/QMobipocket6/qmobipocket/mobipocket.h"
			test -f "$ROOT/usr/include/QMobipocket6/qmobipocket/qmobipocket_export.h"
			test -f "$ROOT/usr/lib/cmake/QMobipocket6/QMobipocket6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libQMobipocket6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
