local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"e89891a9b1419cdb4a9735264be927d72c46c687371be13cf664acfc5dd162e1bf05e10004e2bbd25d6201303f0069e9919b8304bbeea5daecdb9ac999659de2"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Konsole, KDE's terminal emulator, as Arch Linux builds it: the
-- application, its KPart (used by Dolphin, Kate and others), the SSH
-- manager (libssh, to read SSH configuration) and Quick Commands plugins,
-- and the handbook. Kapsule container support is off, as upstream's
-- default.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching TerminalInterfaceTest are left out, as Alpine Linux leaves them
-- out.

metadata({
	name = "konsole",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE terminal emulator",
	website = "https://apps.kde.org/konsole/",
	git = "https://invent.kde.org/utilities/konsole",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "konsole", "konsoleprofile" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "konsole" },
		hints = { dnf = "konsole", pacman = "konsole" },
	},
	tags = { "kde", "terminal", "console", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/konsole-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/icu",
					"zoi:@core/libssh",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kpty:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@core/libssh",
			"zoi:@core/libxkbcommon",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kpty",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktextwidgets",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-multimedia",
		},
		optional = {
			"zoi:@main/kde/keditbookmarks: managing bookmarks",
		},
	},
})

local src = "konsole-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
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
	-- Upstream's tests, on Qt's offscreen platform with a private home
	-- and runtime directory.
	sh.run([[
		rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
		HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
			dbus-run-session -- ctest --test-dir build --output-on-failure -E 'TerminalInterfaceTest'
	]])
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libkonsoleapp.so.$VER"
		test -e "$ROOT/usr/lib/libkonsoleprivate.so.$VER"
		test -x "$ROOT/usr/bin/konsole"
		test -x "$ROOT/usr/bin/konsoleprofile"
		readelf -d "$ROOT/usr/bin/konsole" | grep -q 'libkonsoleapp'
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/konsolepart.so"
		test -f "$ROOT/usr/lib/qt6/plugins/konsoleplugins/konsole_quickcommandsplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/konsoleplugins/konsole_sshmanagerplugin.so"
		test -f "$ROOT/usr/share/applications/org.kde.konsole.desktop"
	]],
		{ VER = version }
	)
	return true
end
