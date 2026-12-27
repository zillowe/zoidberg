local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a1253cc01f93c23c21f311ee9f8db14ca45b0c5b7d35af79f60bec2cd233bbb64c36e4b8fb608c306c3bf5f347818d6558957af1ce47da1a00e7b5815c7e8556"
-- KDE Gear's release managers (listed by Arch Linux), the keys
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Dolphin, KDE's file manager, as Arch Linux builds it: the application,
-- its KPart, the file manager D-Bus service (org.freedesktop.FileManager1),
-- the service menu installer, Baloo search and tags, KUserFeedback
-- telemetry (off unless the user turns it on), and the version control
-- plugin library. The service menu installer's PackageKit support is off,
-- as in Arch Linux.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching (kfileitemmodel|dolphinmainwindow|viewproperties)test are left
-- out, as Alpine Linux leaves them out.
--   main: the application, libraries, plugins and data
--   dev:  the version control plugin headers, .so link and CMake package

metadata({
	name = "dolphin",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE File Manager",
	website = "https://apps.kde.org/dolphin/",
	git = "https://invent.kde.org/system/dolphin",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "dolphin", "servicemenuinstaller" },
		dev = {},
	},
	sub_provides = {
		main = { "libdolphinvcs.so" },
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
			libs = { "libdolphinvcs.so.6" },
			commands = { "dolphin" },
			hints = { dnf = "dolphin", pacman = "dolphin" },
		},
	},
	tags = { "kde", "file-manager", "files", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/dolphin-"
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
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/baloo-widgets:dev",
					"zoi:@main/kde/baloo:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio-extras:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/baloo",
					"zoi:@main/kde/baloo-widgets",
					"zoi:@main/kde/kbookmarks",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kio-extras",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/knewstuff",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kuserfeedback",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6-multimedia",
					"zoi:@main/kde/solid",
				},
				optional = {
					"zoi:@main/kde/dolphin-plugins: extra plugins",
					"zoi:@main/kde/ffmpegthumbs: video thumbnails",
					"zoi:@main/kde/filelight: detailed disk usage statistics",
					"zoi:@main/kde/kde-cli-tools: editing file type options",
					"zoi:@main/kde/kdegraphics-thumbnailers: PDF and PostScript thumbnails",
					"zoi:@main/kde/kio-admin: managing files as administrator",
					"zoi:@main/kde/konsole: the terminal panel",
					"zoi:@main/kde/purpose: the share context menu",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/dolphin",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "dolphin-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libdolphinvcs.so",
}

function build()
	once.run("built", function()
		-- Upstream commits 66e54421, 0f18e657 and 4cd9ae57: the columns test
		-- counted on the width of a font, and the build has none.
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/test-any-font.patch"]], { SRC = src })
		-- Builds run as root, who may write a read-only folder.
		sh.run(
			[[
			t="$SRC/src/tests/movetonewfolderitemactiontest.cpp"
			sed -i -e '1i #include <unistd.h>' \
				-e '/^void MoveToNewFolderItemActionTest::notOfferedInAReadOnlyFolder()$/{n;s/^{$/{\n    if (::geteuid() == 0) QSKIP("root may write it");/}' "$t"
			grep -q 'QSKIP("root may write it")' "$t"
		]],
			{ SRC = src }
		)
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
			"-DCMAKE_DISABLE_FIND_PACKAGE_PackageKitQt6=ON",
		})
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
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				dbus-run-session -- ctest --test-dir build --output-on-failure -E '(kfileitemmodel|dolphinmainwindow|viewproperties)test'
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libdolphinprivate.so.6"
			test -e "$ROOT/usr/lib/libdolphinvcs.so.6"
			test -x "$ROOT/usr/bin/dolphin"
			test -x "$ROOT/usr/bin/servicemenuinstaller"
			readelf -d "$ROOT/usr/bin/dolphin" | grep -q 'libdolphinprivate'
			test -f "$ROOT/usr/lib/qt6/plugins/dolphin/kcms/kcm_dolphingeneral.so"
			test -f "$ROOT/usr/lib/qt6/plugins/dolphin/kcms/kcm_dolphinviewmodes.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/hidefileitemaction.so"
			test -f "$ROOT/usr/share/applications/org.kde.dolphin.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libdolphinvcs.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Dolphin/KVersionControlPlugin"
			test -f "$ROOT/usr/include/Dolphin/dolphinvcs_version.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/DolphinVcs/DolphinVcsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libdolphinvcs.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
