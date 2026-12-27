local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0c01c4c37b84c5e9e223d185b1578efb48034fad170199e494239d1e608cf134cdaee0e66503f06805f59d80825230ebc88482cd2314c8cdc9010f6aaf3f5b99"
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
	"GFDL-1.2-or-later",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"MIT",
	"Qt-Commercial-exception-1.0",
}

-- KMail, KDE's e-mail client, with its Akonadi agents (archive, follow-up
-- reminder, mail filter, mail merge, send later, snooze, unified mailbox) and
-- the ktnef viewer, as Arch Linux builds it. Upstream's tests run in test()
-- (Arch Linux does not run them).

metadata({
	name = "kmail",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KDE mail client",
	website = "https://apps.kde.org/kmail2/",
	git = "https://invent.kde.org/pim/kmail",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LicenseRef-KDE-Accepted-GPL AND MIT",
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
		"akonadi_archivemail_agent",
		"akonadi_followupreminder_agent",
		"akonadi_mailfilter_agent",
		"akonadi_mailmerge_agent",
		"akonadi_sendlater_agent",
		"akonadi_snooze_agent",
		"akonadi_unifiedmailbox_agent",
		"kmail",
		"kmail-refresh-settings",
		"ktnef",
	},
	provides = {
		"libkmailprivate.so",
		"libmailfilteragentprivate.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libkmailprivate.so.6" },
		hints = { dnf = "kmail", pacman = "kmail" },
	},
	tags = { "kde", "qt6", "pim", "email", "application" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kmail-"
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
					"zoi:@core/libgpg-error",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/akonadi-import-wizard:dev",
					"zoi:@main/kde/akonadi/mime:dev",
					"zoi:@main/kde/akonadi-search:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kontactinterface:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kpimtextedit:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/ktnef:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libgravatar:dev",
					"zoi:@main/kde/libkdepim:dev",
					"zoi:@main/kde/libkleo:dev",
					"zoi:@main/kde/libksieve:dev",
					"zoi:@main/kde/mailcommon:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qgpgme:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/sonnet:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libgpg-error",
			"zoi:@main/gpgmepp",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/akonadi/contacts",
			"zoi:@main/kde/akonadi-import-wizard",
			"zoi:@main/kde/akonadi/mime",
			"zoi:@main/kde/akonadi-search",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdepim-runtime",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kldap",
			"zoi:@main/kde/kmail-account-wizard",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kontactinterface",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kpimtextedit",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/ktnef",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libgravatar",
			"zoi:@main/kde/libkdepim",
			"zoi:@main/kde/libkleo",
			"zoi:@main/kde/libksieve",
			"zoi:@main/kde/mailcommon",
			"zoi:@main/kde/mbox-importer",
			"zoi:@main/kde/messagelib",
			"zoi:@main/kde/pim-data-exporter",
			"zoi:@main/kde/pim-sieve-editor",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qgpgme",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/webengine",
			"zoi:@main/kde/qtkeychain-qt6",
			"zoi:@main/kde/sonnet",
		},
		optional = {
			"zoi:@main/kde/kdepim-addons: additional plugins",
			"zoi:@main/kde/kleopatra: mail encryption support",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "kmail-" .. version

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
			# Upstream's tests, as Alpine Linux runs them, on a private session
			# bus, on Qt's offscreen platform with a private home and runtime
			# directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E 'akonadi-(sqlite-tagselectdialog|sqlite-kmcommands|sqlite-unifiedmailboxmanager|mysql-unifiedmailboxmanager|(mysql|sqlite)-kmcomposerwin|(mysql|sqlite)-kmcommands|(mysql|sqlite)-archivemailwidget)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libkmailprivate.so.6"
			test -e "$ROOT/usr/lib/libmailfilteragentprivate.so.6"
			readelf -d "$ROOT/usr/lib/libkmailprivate.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadi_archivemail_agent"
			test -x "$ROOT/usr/bin/akonadi_followupreminder_agent"
			test -x "$ROOT/usr/bin/akonadi_mailfilter_agent"
			test -x "$ROOT/usr/bin/akonadi_mailmerge_agent"
			test -x "$ROOT/usr/bin/akonadi_sendlater_agent"
			test -x "$ROOT/usr/bin/akonadi_snooze_agent"
			test -x "$ROOT/usr/bin/akonadi_unifiedmailbox_agent"
			test -x "$ROOT/usr/bin/kmail"
			test -x "$ROOT/usr/bin/kmail-refresh-settings"
			test -x "$ROOT/usr/bin/ktnef"
			test -f "$ROOT/usr/lib/qt6/plugins/kmailpart.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/config/archivemailagentconfig.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/kmail/kcm_kmail_accessibility.so"
			test -f "$ROOT/usr/share/applications/kmail_view.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.kmail-refresh-settings.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
