local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0005ec3122bbd8700147cbc7541a51c94870e0885b6c14a534f0372ffb4a43a382e8914266c54986434cbbfb61cda64746190d3bb68fde9c8564a831ce144460"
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
	"FSFULLR",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- A MIME tree parser with Qt Widgets and Qt Quick viewers (Kleopatra and
-- Merkuro use it), as Arch Linux builds it. Upstream's tests run in test()
-- (Arch Linux does not run them).
--   main: the libraries, QML modules and data
--   dev:  headers, .so links, CMake packages and qmake modules

metadata({
	name = "mimetreeparser",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Parser for MIME trees",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/mimetreeparser",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND FSFULLR AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = {
			"libKPim6MimeTreeParserCore.so",
			"libKPim6MimeTreeParserWidgets.so",
		},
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
			libs = { "libKPim6MimeTreeParserCore.so.6.9" },
			hints = { dnf = "mimetreeparser", pacman = "mimetreeparser" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "mime", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/mimetreeparser-"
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
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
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
					"zoi:@main/gpgmepp",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kmbox",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/libkleo",
					"zoi:@main/kde/qgpgme",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qt6-webengine",
				},
				optional = {
					"zoi:@main/kde/kirigami-addons: Itinerary integration",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/mimetreeparser",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-webengine:dev",
				},
			},
		},
	},
})

local src = "mimetreeparser-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/qt6/mkspecs",
	"usr/lib/libKPim6MimeTreeParserCore.so",
	"usr/lib/libKPim6MimeTreeParserWidgets.so",
}

function build()
	once.run("built", function()
		-- One test opens a JPEG file with the desktop's viewer.
		sh.run(
			[[
			t="$SRC/autotests/core/attachmentmodeltest.cpp"
			sed -i -e '/void openTest()/,/#endif/{/^#ifdef Q_OS_WIN$/d;/^#endif$/d;s/Test requires.*docker\./needs a JPEG viewer/}' "$t"
			grep -A2 'void openTest()' "$t" | grep -q 'QSKIP("needs a JPEG viewer")'
		]],
			{ SRC = src }
		)
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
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
			# Upstream's tests, as Alpine Linux runs them, without the ones
			# that need a GPG home, on Qt's offscreen platform with a private
			# home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(core-attachment|core-cryptohelper|core-mimetreeparser|core-gpgerror|core-partmodel|widgets-messageviewer|widgets-messageviewerdialog)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKPim6MimeTreeParserCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MimeTreeParserWidgets.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6MimeTreeParserCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/pim/mimetreeparser/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6MimeTreeParserCore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/MimeTreeParserCore/mimetreeparsercore/attachmentmodel.h"
			test -f "$ROOT/usr/lib/cmake/KPim6MimeTreeParserCore/KPim6MimeTreeParserCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6MimeTreeParserWidgets/KPim6MimeTreeParserWidgetsConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6MimeTreeParserCore.so"
			test -L "$ROOT/usr/lib/libKPim6MimeTreeParserWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
