local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"2d0649e34d57f62ec49fd6e910c19ebd8af1b64db9dc2e6cf44d993e81b5a7fece91bf5cbb4d3aa5d80a9be7f122e8bd273e736104a6a207520536c44f735f81"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KIO thumbnailers for PostScript and PDF (Ghostscript), camera RAW files
-- (@main/kde/libkdcraw, @main/kde/libkexiv2), Mobipocket e-books
-- (@main/kde/kdegraphics-mobipocket) and Blender files, as Arch Linux
-- builds them.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.

metadata({
	name = "kdegraphics-thumbnailers",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Thumbnailers for various graphics file formats",
	website = "https://apps.kde.org/kdegraphics_thumbnailers/",
	git = "https://invent.kde.org/graphics/kdegraphics-thumbnailers",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/kf6/thumbcreator/gsthumbnail.so" },
		hints = { dnf = "kdegraphics-thumbnailers", pacman = "kdegraphics-thumbnailers" },
	},
	tags = { "kde", "kio", "thumbnails", "graphics" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdegraphics-thumbnailers-"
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
					"zoi:@main/ghostscript:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdegraphics-mobipocket:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/libkdcraw:dev",
					"zoi:@main/kde/libkexiv2:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/ghostscript",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdegraphics-mobipocket",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/libkdcraw",
			"zoi:@main/kde/libkexiv2",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "kdegraphics-thumbnailers-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/blenderthumbnail.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/gsthumbnail.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/mobithumbnail.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/rawthumbnail.so"
		test -f "$ROOT/usr/share/metainfo/org.kde.kdegraphics-thumbnailers.metainfo.xml"
	]],
		{ VER = version }
	)
	return true
end
