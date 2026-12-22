local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"8caff5e0535944e0c1e4f17a0a8c62e42513a01a0439a235efc92774065ae98724d58771f4eaf800a758a7b09c152fe6f06aef1c4b40f53e1351ae34a83bb48a"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
}

-- KMahjongg, the KDE tile matching game, as Arch Linux builds it (tile sets and
-- backgrounds from @main/kde/libkmahjongg). Upstream's tests are not built:
-- Arch Linux builds without them; test() checks the staged files.

metadata({
	name = "kmahjongg",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A tile matching game for one or two players",
	website = "https://apps.kde.org/kmahjongg/",
	git = "https://invent.kde.org/games/kmahjongg",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later",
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
		"kmahjongg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/bin/kmahjongg" },
		hints = { dnf = "kmahjongg", pacman = "kmahjongg" },
	},
	tags = { "kde", "qt6", "application", "game" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kmahjongg-"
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
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdegames:dev",
					"zoi:@main/kde/libkmahjongg:dev",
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
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkdegames",
			"zoi:@main/kde/libkmahjongg",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "kmahjongg-" .. version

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
			test -x "$ROOT/usr/bin/kmahjongg"
			test -f "$ROOT/usr/share/applications/org.kde.kmahjongg.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
