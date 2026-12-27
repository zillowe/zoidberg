local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"61ef55c4821f346bd9e1661fd44f26b4262fb3558bb7e92a3059a47ac7498b27dab56d7e3aefd693de935b89219fed89a2520c77622d1f4099ef9691f2d5fe6d"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-2-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/LGPL-2.0-only.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.1-only.txt",
	"LICENSES/LGPL-3.0-only.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
}

-- KolourPaint, KDE's simple paint program, as Arch Linux builds it (scanning
-- through libksane). Upstream's tests are not built: Arch Linux builds without
-- them; test() checks the staged files.

metadata({
	name = "kolourpaint",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Paint Program",
	website = "https://apps.kde.org/kolourpaint/",
	git = "https://invent.kde.org/graphics/kolourpaint",
	license = "BSD-2-Clause AND CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = {
		"kolourpaint",
	},
	provides = {
		"libkolourpaint_lgpl.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkolourpaint_lgpl.so.5" },
		hints = { dnf = "kolourpaint", pacman = "kolourpaint" },
	},
	tags = { "kde", "qt6", "application", "graphics", "paint" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kolourpaint-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libksane:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libksane",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "kolourpaint-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkolourpaint_lgpl.so.5"
			readelf -d "$ROOT/usr/lib/libkolourpaint_lgpl.so.5" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kolourpaint"
			test -f "$ROOT/usr/share/applications/org.kde.kolourpaint.desktop"
			readelf -d "$ROOT/usr/bin/kolourpaint" | grep -q 'libKSaneWidgets6\.so\.6'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
