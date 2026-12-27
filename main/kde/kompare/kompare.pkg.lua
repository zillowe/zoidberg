local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"53bf09e9c5d16ec6a5c77f3592e5bdb50b4325358528e190f09ebbbfa1077e6b4b5def2b4606aeb43e38b33cbc16c3c7451957f3daf0ea0d7179bdce17b31b4d"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GFDL-1.2-or-later",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- Kompare, KDE's graphical diff viewer, as Arch Linux builds it (one
-- package): the application, its KParts (the diff view and the navigation
-- tree, which KDevelop and Krusader embed), libkompareinterface and its
-- header, the Dolphin service menu and the handbook. Diffs are parsed by
-- @main/kde/libkomparediff2. Upstream has no tests beyond a diff-model
-- check that Arch Linux and Alpine Linux do not build; test() checks the
-- staged files.

metadata({
	name = "kompare",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Graphical file differences tool",
	website = "https://apps.kde.org/kompare/",
	git = "https://invent.kde.org/sdk/kompare",
	license = "GFDL-1.2-or-later AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kompare" },
	provides = { "libkompareinterface.so", "libkomparedialogpages.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kompare" },
		hints = { dnf = "kompare", pacman = "kompare" },
	},
	tags = { "kde", "qt6", "diff", "development", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kompare-"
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
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktexteditor:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkomparediff2:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/ktexteditor",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkomparediff2",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "kompare-" .. version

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

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the program and its parts link.
	sh.run([[
		test -x "$ROOT/usr/bin/kompare"
		readelf -d "$ROOT/usr/bin/kompare" | grep -q 'libkomparedialogpages.so.6'
		test -e "$ROOT/usr/lib/libkompareinterface.so.6"
		test -e "$ROOT/usr/lib/libkomparedialogpages.so.6"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/komparepart.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/komparenavtreepart.so"
		readelf -d "$ROOT/usr/lib/qt6/plugins/kf6/parts/komparepart.so" | grep -q 'libkomparediff2.so.6'
		test -f "$ROOT/usr/include/kompare/kompareinterface.h"
		test -f "$ROOT/usr/share/applications/org.kde.kompare.desktop"
		test -d "$ROOT/usr/share/doc/HTML/en/kompare"
	]])
	return true
end
