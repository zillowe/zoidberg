local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"52ddbc80c348150a51b609cbc9435e26981c6676259692b2b2b02b19d4c0c555c28048bdd8cf5230c0ce6ef1b6b46787a366d8716fc356f7449c72ec23e63276"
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
	"LICENSES/CC-BY-SA-4.0.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
	"LICENSES/MIT.txt",
}

-- KDebugSettings, the program and System Settings module that turn Qt logging
-- categories on and off, as Arch Linux builds it (Arch Linux keeps upstream's
-- tests on). Upstream's tests run in test() (Arch Linux does not run them).

metadata({
	name = "kdebugsettings",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An application to enable/disable qCDebug",
	website = "https://apps.kde.org/kdebugsettings/",
	git = "https://invent.kde.org/utilities/kdebugsettings",
	license = "BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GFDL-1.2-or-later AND LGPL-2.0-or-later AND MIT",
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
		"kdebugsettings",
	},
	provides = {
		"libkdebugsettings.so",
		"libkdebugsettingscore.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkdebugsettings.so.6" },
		hints = { dnf = "kdebugsettings", pacman = "kdebugsettings" },
	},
	tags = { "kde", "qt6", "application", "debugging", "developer" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdebugsettings-"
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
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "kdebugsettings-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
		})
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
			# Upstream's tests, on Qt's offscreen platform with a private home
			# and runtime directory. One starts the program, which exits
			# without a session bus.
			export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1
			export HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			dbus-run-session -- ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libkdebugsettings.so.6"
			test -e "$ROOT/usr/lib/libkdebugsettingscore.so.6"
			readelf -d "$ROOT/usr/lib/libkdebugsettings.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kdebugsettings"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_debugsettings.so"
			test -f "$ROOT/usr/share/applications/kcm_debugsettings.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.kdebugsettings.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
