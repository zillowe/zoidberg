local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d949723ca0e2411ffd886d02161a1775e7ed6e2d61f06284b6575e0d001405c70073e507eee98420ce1963eecda2c88a7bebf7d67625e198b1ad7e27bd085aef"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"BSL-1.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"Qt-Commercial-exception-1.0",
}

-- KMail's message libraries: composer, viewer (Qt WebEngine), message list,
-- template parser and MIME tree parser, as Arch Linux builds it. Upstream's
-- tests are not built: they need a GPG home and OpenGL for the WebEngine
-- viewer; Alpine Linux does not run them either; test() checks the staged
-- files.
--   main: the libraries, plugins and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "messagelib",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE PIM messaging library",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/messagelib",
	license = "BSD-3-Clause AND BSL-1.0 AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
			"libKPim6MessageComposer.so",
			"libKPim6MessageCore.so",
			"libKPim6MessageList.so",
			"libKPim6MessageViewer.so",
			"libKPim6MimeTreeParser.so",
			"libKPim6TemplateParser.so",
			"libKPim6WebEngineViewer.so",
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
			libs = { "libKPim6MessageCore.so.6.9" },
			hints = { dnf = "messagelib", pacman = "messagelib" },
		},
	},
	tags = { "kde", "qt6", "pim", "email", "library" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/messagelib-"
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
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libgravatar:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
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
					"zoi:@core/openssl",
					"zoi:@main/gpgmepp",
					"zoi:@main/kde/akonadi",
					"zoi:@main/kde/akonadi-contacts",
					"zoi:@main/kde/akonadi-mime",
					"zoi:@main/kde/akonadi-search",
					"zoi:@main/kde/grantleetheme",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcalendarcore",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kidentitymanagement",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemmodels",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kjobwidgets",
					"zoi:@main/kde/kmailtransport",
					"zoi:@main/kde/kmbox",
					"zoi:@main/kde/kmime",
					"zoi:@main/kde/kpimtextedit",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/ktexttemplate",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/libgravatar",
					"zoi:@main/kde/libkdepim",
					"zoi:@main/kde/libkleo",
					"zoi:@main/kde/pimcommon",
					"zoi:@main/kde/qgpgme",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-webengine",
					"zoi:@main/kde/sonnet",
					"zoi:@main/kde/syntax-highlighting",
				},
			},
			dev = {
				required = {
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libgravatar:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/messagelib",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
})

local src = "messagelib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKPim6MessageComposer.so",
	"usr/lib/libKPim6MessageCore.so",
	"usr/lib/libKPim6MessageList.so",
	"usr/lib/libKPim6MessageViewer.so",
	"usr/lib/libKPim6MimeTreeParser.so",
	"usr/lib/libKPim6TemplateParser.so",
	"usr/lib/libKPim6WebEngineViewer.so",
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
			test -e "$ROOT/usr/lib/libKPim6MessageComposer.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MessageCore.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MessageList.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MessageViewer.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6MimeTreeParser.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6TemplateParser.so.6.9"
			test -e "$ROOT/usr/lib/libKPim6WebEngineViewer.so.6.9"
			readelf -d "$ROOT/usr/lib/libKPim6MessageCore.so.6.9" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/messageviewer/headerstyle/messageviewer_defaultgrantleeheaderstyleplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/messageviewer/kf6/ktexttemplate/messageviewer_ktexttemplate_extension.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKPim6MessageComposer.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KPim6/MessageComposer/messagecomposer/abstractencryptjob.h"
			test -f "$ROOT/usr/lib/cmake/KPim6MessageComposer/KPim6MessageComposerConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6MessageCore/KPim6MessageCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KPim6MessageList/KPim6MessageListConfig.cmake"
			test -L "$ROOT/usr/lib/libKPim6MessageComposer.so"
			test -L "$ROOT/usr/lib/libKPim6MessageCore.so"
			test -L "$ROOT/usr/lib/libKPim6MessageList.so"
			test -L "$ROOT/usr/lib/libKPim6MessageViewer.so"
			test -L "$ROOT/usr/lib/libKPim6MimeTreeParser.so"
			test -L "$ROOT/usr/lib/libKPim6TemplateParser.so"
			test -L "$ROOT/usr/lib/libKPim6WebEngineViewer.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
