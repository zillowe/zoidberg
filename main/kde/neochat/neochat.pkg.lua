local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"3939695b4a7bebfc78cc7388afb568c847774d63005c58c1588ac0a979fe92d44e3790a514fb39ca933fcd9b01026a82e6dc6218e45efa4fe22c9f11bdec45fd"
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
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC-BY-SA-4.0.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GPL-2.0-only.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/GPL-3.0-only.txt",
	"LICENSES/GPL-3.0-or-later.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
	"LICENSES/LGPL-2.1-only.txt",
	"LICENSES/LGPL-2.1-or-later.txt",
	"LICENSES/LGPL-3.0-only.txt",
	"LICENSES/LicenseRef-KDE-Accepted-GPL.txt",
	"LICENSES/LicenseRef-KDE-Accepted-LGPL.txt",
	"LICENSES/MIT.txt",
}

-- NeoChat, KDE's Matrix client (libQuotient with end-to-end encryption, push
-- notifications through KUnifiedPush), as Arch Linux builds it. Upstream's
-- tests are not built: Arch Linux builds without them; test() checks the staged
-- files.

metadata({
	name = "neochat",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A client for matrix, the decentralized communication protocol",
	website = "https://apps.kde.org/neochat/",
	git = "https://invent.kde.org/network/neochat",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		"neochat",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/bin/neochat" },
		hints = { dnf = "neochat", pacman = "neochat" },
	},
	tags = { "kde", "qt6", "application", "network", "chat", "matrix" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/neochat-"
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
					"zoi:@core/icu",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/cmark:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami-app-components:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kquickcharts:dev",
					"zoi:@main/kde/kquickimageeditor:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kunifiedpush:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libquotient:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qqc2-desktop-style:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-location:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-positioning:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webview:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@main/cmark",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kirigami-app-components",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kquickcharts",
			"zoi:@main/kde/kquickimageeditor",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kunifiedpush",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libquotient",
			"zoi:@main/kde/prison",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qcoro",
			"zoi:@main/kde/qqc2-desktop-style",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-location",
			"zoi:@main/kde/qt6-multimedia",
			"zoi:@main/kde/qt6-positioning",
			"zoi:@main/kde/qt6-speech",
			"zoi:@main/kde/qt6-webview",
			"zoi:@main/kde/qtkeychain-qt6",
			"zoi:@main/kde/sonnet",
			"zoi:@main/kde/syntax-highlighting",
		},
	},
})

local src = "neochat-" .. version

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
			test -x "$ROOT/usr/bin/neochat"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/purpose/neochatshareplugin.so"
			test -f "$ROOT/usr/share/applications/org.kde.neochat.desktop"
			readelf -d "$ROOT/usr/bin/neochat" | grep -q 'libQuotientQt6'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
