local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"dcc7009c45ea18a3e6ed75d0913a9a3270fe3055dd1630a43256fb1d482327f71d6f444545a70bded4a848926a84b8d7a733d35ad876af82ceb25c46d66f9843"
-- KDE Gear's release managers (listed by Arch Linux). Albert Astals Cid's
-- and Heiko Becker's keys are the copies @main/poppler and
-- @main/kde/polkit-qt6 use; keys.openpgp.org serves Christoph Feck's
-- without a user ID, so that one is keyserver.ubuntu.com's copy.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
}

-- KDE's online accounts (accounts-sso: @main/libaccounts-glib,
-- libaccounts-qt, signond) as Arch Linux builds it: libkaccounts6, the
-- kded module, the KIO WebDAV daemon plugin, the System Settings module
-- and the QML module, needing signond's OAuth 2 plugin, KWallet storage
-- extension and sign-on dialog at run time, as Arch Linux does. Purpose's
-- Nextcloud and YouTube plugins build on it. Upstream ships no tests
-- (Alpine Linux runs none either), so test() checks the staged files.
--   main: the library, plugins, QML module and data
--   dev:  the headers, .so link and CMake package (with the macros for
--         provider and service files, which run intltool-merge)

metadata({
	name = "kaccounts-integration",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Online account management system and its Plasma integration components",
	website = "https://invent.kde.org/network/kaccounts-integration",
	git = "https://invent.kde.org/network/kaccounts-integration",
	license = "GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libkaccounts6.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libkaccounts6.so.2" },
			hints = { dnf = "kaccounts-integration-qt6", pacman = "kaccounts-integration" },
		},
	},
	tags = { "kde", "qt", "qt6", "library", "accounts" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kaccounts-integration-"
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
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/qcoro:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/signond:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kwallet",
					"zoi:@main/kde/libaccounts-qt",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/signon-kwallet-extension",
					"zoi:@main/kde/signon-plugin-oauth2",
					"zoi:@main/kde/signon-ui",
					"zoi:@main/kde/signond",
				},
			},
			dev = {
				required = {
					"zoi:@core/intltool",
					"zoi:@main/kde/kaccounts-integration",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/libaccounts-qt:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/signond:dev",
				},
			},
		},
	},
})

local src = "kaccounts-integration-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkaccounts6.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkaccounts6.so.2"
			readelf -d "$ROOT/usr/lib/libkaccounts6.so.2" | grep -q 'libaccounts-qt6'
			readelf -d "$ROOT/usr/lib/libkaccounts6.so.2" | grep -q 'libsignon-qt6'
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/kded_accounts.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kaccounts/daemonplugins/kaccounts_kio_webdav_plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_kaccounts.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kaccounts/qmldir"
			test -f "$ROOT/usr/share/applications/kcm_kaccounts.desktop"
			test ! -e "$ROOT/usr/lib/libkaccounts6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KAccounts6/KAccounts/Core"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KAccounts6/KAccounts6ConfigVersion.cmake"
			test -f "$ROOT/usr/lib/cmake/KAccounts6/KAccountsMacros.cmake"
			test -L "$ROOT/usr/lib/libkaccounts6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
