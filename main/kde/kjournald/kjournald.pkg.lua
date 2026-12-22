local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"c86ab5569ab34cd4dee7f391ae6c890065305cbe36acdcddf693320f235beecb975cceda24fa49676a13fdd504eda53e288119c43fefde5d4d67a7109411c4e0"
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
	"LICENSES/LGPL-2.1-or-later.txt",
	"LICENSES/LGPL-3.0-or-later.txt",
	"LICENSES/MIT.txt",
}

-- kjournald, the library and the KJournald browser for the systemd journal
-- (local, remote and exported journals), as Arch Linux builds it. Upstream's
-- tests are not built: Arch Linux builds without them; test() checks the staged
-- files.

metadata({
	name = "kjournald",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Framework for interacting with systemd-journald",
	website = "https://apps.kde.org/kjournaldbrowser/",
	git = "https://invent.kde.org/system/kjournald",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-or-later AND LGPL-3.0-or-later AND MIT",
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
		"kjournaldbrowser",
	},
	provides = {
		"libkjournald.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkjournald.so.0" },
		hints = { dnf = "kjournald", pacman = "kjournald" },
	},
	tags = { "kde", "qt6", "application", "systemd", "journal", "logs" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kjournald-"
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
					"zoi:@core/systemd",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
	},
})

local src = "kjournald-" .. version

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
			test -e "$ROOT/usr/lib/libkjournald.so.0"
			readelf -d "$ROOT/usr/lib/libkjournald.so.0" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kjournaldbrowser"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kjournald/qmldir"
			test -f "$ROOT/usr/share/applications/org.kde.kjournaldbrowser.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
