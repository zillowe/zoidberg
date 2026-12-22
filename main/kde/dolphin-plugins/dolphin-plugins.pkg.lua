local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"87ce3e9bd5fad2d44c6fbba179cba3e4c372b0c01f570498373457d2cfb4f5d6b1ad9c61bb5ab2134a62201a277c8f6a2830d7076470c9ddacbaf0cf45300739"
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

-- Dolphin's version control plugins (Git, Subversion, Mercurial, Bazaar,
-- Dropbox), the Makefile and ISO mount actions and the mounted ISO overlay,
-- as Arch Linux builds them. Each plugin runs its tool (git, svn, ...) when
-- it is installed.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.

metadata({
	name = "dolphin-plugins",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Extra Dolphin plugins",
	website = "https://apps.kde.org/dolphin_plugins/",
	git = "https://invent.kde.org/sdk/dolphin-plugins",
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
		files = { "/usr/lib/qt6/plugins/dolphin/vcs/fileviewgitplugin.so" },
		hints = { dnf = "dolphin-plugins", pacman = "dolphin-plugins" },
	},
	tags = { "kde", "dolphin", "plugins", "vcs", "git" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/dolphin-plugins-"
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
					"zoi:@main/kde/dolphin:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktexteditor:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/dolphin",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktexteditor",
			"zoi:@main/kde/ktextwidgets",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@core/git: the Git plugin",
		},
	},
})

local src = "dolphin-plugins-" .. version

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
		test -f "$ROOT/usr/lib/qt6/plugins/dolphin/vcs/fileviewbazaarplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/dolphin/vcs/fileviewdropboxplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/dolphin/vcs/fileviewgitplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/dolphin/vcs/fileviewhgplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/dolphin/vcs/fileviewsvnplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/makefileactions.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/mountisoaction.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/overlayicon/mountedisooverlay.so"
		test -f "$ROOT/usr/share/metainfo/org.kde.dolphin-plugins.metainfo.xml"
	]],
		{ VER = version }
	)
	return true
end
