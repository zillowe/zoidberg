local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f391dc0be95825ebe0734121babceeb87ae9d85823dc7a875828f28e4c289410378ccb6094af5d805ba7c0580b9f51505ca028099d6a20e7addccf3483d49fcd"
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
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"Qt-Commercial-exception-1.0",
}

-- Plugins for the KDE PIM applications (KMail's message viewer, composer and
-- editor plugins, KOrganizer's and KAddressBook's, the itinerary and Apple
-- Wallet pass viewers, the Markdown preview through @main/discount), as Arch
-- Linux builds it, with the AdBlock URL interceptor in Rust (through Corrosion;
-- its crates are fetched with Cargo before the build). Upstream's tests are not
-- built: they need the network and OpenGL; Alpine Linux does not run them
-- either; test() checks the staged files.

metadata({
	name = "kdepim-addons",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Addons for KDE PIM applications",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/kdepim-addons",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		"akonadimcpprotocol",
		"kmail_antivir.sh",
		"kmail_clamav.sh",
		"kmail_fprot.sh",
		"kmail_sav.sh",
	},
	provides = {
		"libKPim6AutoGenerateText.so",
		"libadblockplugin.so",
		"libakonadidatasetools.so",
		"libdkimverifyconfigure.so",
		"libexpireaccounttrashfolderconfig.so",
		"libfolderconfiguresettings.so",
		"libkaddressbookmergelibprivate.so",
		"libkmailconfirmbeforedeleting.so",
		"libkmailmarkdown.so",
		"libkmailquicktextpluginprivate.so",
		"libopenurlwithconfigure.so",
		"libshorturlpluginprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libKPim6AutoGenerateText.so.6" },
		hints = { dnf = "kdepim-addons", pacman = "kdepim-addons" },
	},
	tags = { "kde", "qt6", "pim", "email", "plugins" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdepim-addons-"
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
					"zoi:@core/rust",
					"zoi:@main/corrosion",
					"zoi:@main/discount:dev",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-import-wizard:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/calendarsupport:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/incidenceeditor:dev",
					"zoi:@main/kde/kaddressbook:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kimap:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kitinerary:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/kpkpass:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktexttemplate:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libgravatar:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/libksieve:dev",
					"zoi:@main/kde/mailcommon:dev",
					"zoi:@main/kde/mailimporter:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/prison:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/discount",
			"zoi:@main/gpgmepp",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/akonadi-calendar",
			"zoi:@main/kde/akonadi-contacts",
			"zoi:@main/kde/akonadi-import-wizard",
			"zoi:@main/kde/akonadi-mime",
			"zoi:@main/kde/calendarsupport",
			"zoi:@main/kde/grantleetheme",
			"zoi:@main/kde/incidenceeditor",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kimap",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kitinerary",
			"zoi:@main/kde/kldap",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/kpimtextedit",
			"zoi:@main/kde/kpkpass",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/ktexttemplate",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libgravatar",
			"zoi:@main/kde/libkleo",
			"zoi:@main/kde/libksieve",
			"zoi:@main/kde/mailcommon",
			"zoi:@main/kde/mailimporter",
			"zoi:@main/kde/messagelib",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/prison",
			"zoi:@main/kde/qgpgme",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/kde/syntax-highlighting",
		},
	},
})

local src = "kdepim-addons-" .. version

function build()
	once.run("built", function()
		-- The Rust crates, fetched into the build directory (Cargo.lock pins
		-- them); Corrosion's cargo runs find them in the same CARGO_HOME.
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --manifest-path "$SRC/plugins/webengineurlinterceptor/adblock/Cargo.toml"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DBUILD_TESTING=OFF
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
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
			test -e "$ROOT/usr/lib/libKPim6AutoGenerateText.so.6"
			test -e "$ROOT/usr/lib/libadblockplugin.so.6"
			test -e "$ROOT/usr/lib/libakonadidatasetools.so.6"
			test -e "$ROOT/usr/lib/libdkimverifyconfigure.so.6"
			test -e "$ROOT/usr/lib/libexpireaccounttrashfolderconfig.so.6"
			test -e "$ROOT/usr/lib/libfolderconfiguresettings.so.6"
			test -e "$ROOT/usr/lib/libkaddressbookmergelibprivate.so.6"
			test -e "$ROOT/usr/lib/libkmailconfirmbeforedeleting.so.6"
			test -e "$ROOT/usr/lib/libkmailmarkdown.so.6"
			test -e "$ROOT/usr/lib/libkmailquicktextpluginprivate.so.6"
			test -e "$ROOT/usr/lib/libopenurlwithconfigure.so.6"
			test -e "$ROOT/usr/lib/libshorturlpluginprivate.so.6"
			readelf -d "$ROOT/usr/lib/libKPim6AutoGenerateText.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadimcpprotocol"
			test -x "$ROOT/usr/bin/kmail_antivir.sh"
			test -x "$ROOT/usr/bin/kmail_clamav.sh"
			test -x "$ROOT/usr/bin/kmail_fprot.sh"
			test -x "$ROOT/usr/bin/kmail_sav.sh"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/CalendarEventsPlugin/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/autogeneratetext/toolplugins/kaichat_addressbookplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/emailaddressselectionldapdialogplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/contacteditor/editorpageplugins/cryptopageplugin.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
