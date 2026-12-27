local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; its SHA256 matches KDE's .sha256 file and Arch Linux,
-- and the release is checked against its signature, made with a key Arch Linux
-- lists. Fedora's sources file has the first 26.12.0, which KDE replaced on
-- 10 December 2026.
local sha512 =
	"f097c899c256996a9a3e03d7dc9b57c83c0c614c2316ef4e3ca37565ce6d0d1f57187689995ef4760dafef3b7b661b8b767da3d854b50818c2896a5b8aeeef1a"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GFDL-1.2-or-later",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
	"Qt-Commercial-exception-1.0",
}

-- Akregator, KDE's feed reader, as Arch Linux builds it. Upstream's tests run
-- in test() (Arch Linux does not run them).

metadata({
	name = "akregator",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Feed Reader by KDE",
	website = "https://apps.kde.org/akregator/",
	git = "https://invent.kde.org/pim/akregator",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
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
		"akregator",
		"akregatorstorageexporter",
	},
	provides = {
		"libakregatorinterfaces.so",
		"libakregatorprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libakregatorprivate.so.6" },
		hints = { dnf = "akregator", pacman = "akregator" },
	},
	tags = { "kde", "qt6", "pim", "rss", "feeds", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/akregator-"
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
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/syndication:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/grantleetheme",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kontactinterface",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/ktexttemplate",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libkdepim",
			"zoi:@main/kde/messagelib",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/kde/qtkeychain-qt6",
			"zoi:@main/kde/syndication",
		},
		optional = {
			"zoi:@main/kde/kdepim-addons: additional plugins",
		},
	},
})

local src = "akregator-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, on Qt's offscreen
			# platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libakregatorinterfaces.so.6"
			test -e "$ROOT/usr/lib/libakregatorprivate.so.6"
			readelf -d "$ROOT/usr/lib/libakregatorprivate.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akregator"
			test -x "$ROOT/usr/bin/akregatorstorageexporter"
			test -f "$ROOT/usr/lib/qt6/plugins/akregatorpart.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akregator/accountplugins/akregator_miniflux_plugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/akregator/akregator_config_accounts.so"
			test -f "$ROOT/usr/share/applications/org.kde.akregator.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
