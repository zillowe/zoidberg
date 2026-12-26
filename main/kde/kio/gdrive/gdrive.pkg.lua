local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"379e68b0849b7f2e809770074a37e9673286defbd23479db5f569608d083e4aaca177c9260574887b5dd50ec59d94d6d8c82e2e236844973588398e843d85b12"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/GPL-2.0-only.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/GPL-3.0-only.txt",
	"LICENSES/GPL-3.0-or-later.txt",
	"LICENSES/LicenseRef-KDE-Accepted-GPL.txt",
}

-- The KIO worker for Google Drive (gdrive:/ in Dolphin), signed in through
-- KAccounts with the provider from @main/kde/kaccounts-providers, and its
-- Purpose share plugin, as Arch Linux builds it. Upstream's tests are not
-- built: Arch Linux builds without running them; test() checks the staged
-- files.

metadata({
	name = "gdrive",
	repo = "main/kde/kio",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KIO Slave to access Google Drive",
	website = "https://apps.kde.org/kio_gdrive/",
	git = "https://invent.kde.org/network/kio-gdrive",
	license = "GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/kio-gdrive<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/kaccounts/daemonplugins/gdrive.so" },
		hints = { dnf = "kio-gdrive", pacman = "kio-gdrive" },
	},
	tags = { "kde", "qt6", "kio", "google-drive", "cloud" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kio-gdrive-"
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
					"zoi:@core/intltool",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kaccounts-integration:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/libkgapi:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kaccounts-integration",
			"zoi:@main/kde/kaccounts-providers",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/libaccounts-qt",
			"zoi:@main/kde/libkgapi",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
		optional = {
			"zoi:@main/kde/purpose: to use the share plugin",
		},
	},
})

local src = "kio-gdrive-" .. version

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
			test -f "$ROOT/usr/lib/qt6/plugins/kaccounts/daemonplugins/gdrive.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/gdrivecontextmenuaction.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/gdrive.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
