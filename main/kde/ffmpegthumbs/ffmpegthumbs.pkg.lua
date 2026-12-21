local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"ec42b0047a63ce8e5e1bef9e82aa35595653d43c94aeb43745ca8063dbd158a46c2ec894a55eabfbf7528bb02161a8336848583e91c2b3f9a559ba48d878e881"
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

-- The FFmpeg video thumbnailer for KIO (Dolphin, the file dialogs), as Arch
-- Linux builds it.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.

metadata({
	name = "ffmpegthumbs",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FFmpeg-based thumbnail creator for video files",
	website = "https://apps.kde.org/ffmpegthumbs/",
	git = "https://invent.kde.org/multimedia/ffmpegthumbs",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/kf6/thumbcreator/ffmpegthumbs.so" },
		hints = { dnf = "ffmpegthumbs", pacman = "ffmpegthumbs" },
	},
	tags = { "kde", "kio", "thumbnails", "video", "ffmpeg" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/ffmpegthumbs-"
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "ffmpegthumbs-" .. version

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
		readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/ffmpegthumbs.so" | grep -q 'libavformat'
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/thumbcreator/ffmpegthumbs.so"
		test -f "$ROOT/usr/share/metainfo/org.kde.ffmpegthumbs.metainfo.xml"
	]],
		{ VER = version }
	)
	return true
end
