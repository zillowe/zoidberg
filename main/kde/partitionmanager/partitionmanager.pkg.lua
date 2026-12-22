local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f8975a9fc15c7b4c11a41adbd17744076f69f494ebdd2735f6080497d97afc40aa4d9687359b349223df7a3a066ad8c6a6ce931d27c4d57b3426b8c15bb7e6ee"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC-BY-4.0",
	"CC0-1.0",
	"GFDL-1.2-or-later",
	"GPL-3.0-or-later",
	"LGPL-3.0-or-later",
	"MIT",
}

-- KDE Partition Manager, as Arch Linux builds it, on @main/kde/kpmcore
-- (whose helper does the privileged work).
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.

metadata({
	name = "partitionmanager",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A KDE utility that allows you to manage disks, partitions, and file systems",
	website = "https://apps.kde.org/partitionmanager/",
	git = "https://invent.kde.org/system/partitionmanager",
	license = "CC-BY-4.0 AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-3.0-or-later AND LGPL-3.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "partitionmanager" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "partitionmanager" },
		hints = { dnf = "kde-partitionmanager", pacman = "partitionmanager" },
	},
	tags = { "kde", "partitioning", "disk", "system", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/partitionmanager-"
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
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kpmcore:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/polkit-qt6:dev",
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
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kpmcore",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/polkit-qt6",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "partitionmanager-" .. version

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
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/partitionmanager"
		readelf -d "$ROOT/usr/bin/partitionmanager" | grep -q 'libkpmcore'
		test -f "$ROOT/usr/share/applications/org.kde.partitionmanager.desktop"
	]],
		{ VER = version }
	)
	return true
end
