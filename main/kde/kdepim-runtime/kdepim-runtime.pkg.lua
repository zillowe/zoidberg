local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"2d91b1ecff2cdfca9fd40809a001ded21ec2a64ebcf587ab5035ccaecc7c98acf22bdbb3ed966bc1e03b5bb62ebeae23badaf6f3e3ee8b36700991cd3e3dd41d"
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"GPL-3.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- The Akonadi resources and agents: IMAP, POP3, Maildir, MBox, iCalendar and
-- vCard files, CalDAV/CardDAV (@main/kde/kdav), Google (@main/kde/libkgapi),
-- Exchange (EWS and Microsoft Graph), Open-Xchange, birthdays, the mail
-- dispatcher and new-mail notifier, and EteSync (@main/libetebase, optional
-- at run time, as Arch Linux has it), as Arch Linux builds it. Upstream's
-- tests run in test() (Arch Linux does not run them).

metadata({
	name = "kdepim-runtime",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Extends the functionality of kdepim",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/kdepim-runtime",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND GPL-3.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		"akonadi_birthdays_resource",
		"akonadi_contacts_resource",
		"akonadi_davgroupware_resource",
		"akonadi_ews_resource",
		"akonadi_ewsmta_resource",
		"akonadi_google_resource",
		"akonadi_graph_resource",
		"akonadi_graphmta_resource",
		"akonadi_ical_resource",
		"akonadi_icaldir_resource",
		"akonadi_imap_resource",
		"akonadi_maildir_resource",
		"akonadi_maildispatcher_agent",
		"akonadi_mbox_resource",
		"akonadi_migration_agent",
		"akonadi_mixedmaildir_resource",
		"akonadi_newmailnotifier_agent",
		"akonadi_openxchange_resource",
		"akonadi_pop3_resource",
		"akonadi_vcard_resource",
		"akonadi_vcarddir_resource",
		"gidmigrator",
	},
	provides = {
		"libakonadi-filestore.so",
		"libakonadi-singlefileresource-widget.so",
		"libakonadi-singlefileresource.so",
		"libfolderarchivesettings.so",
		"libkmindexreader.so",
		"libmaildir.so",
		"libnewmailnotifier.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmaildir.so.6" },
		hints = { dnf = "kdepim-runtime", pacman = "kdepim-runtime" },
	},
	tags = { "kde", "qt6", "pim", "akonadi", "email", "calendar", "contacts", "caldav", "carddav", "imap" },
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kdepim-runtime-"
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
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/akonadi-calendar:dev",
					"zoi:@main/kde/akonadi-contacts:dev",
					"zoi:@main/kde/akonadi-mime:dev",
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcalendarcore:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdav:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kimap:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kldap:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmbox:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libkgapi:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qca-qt6:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-networkauth:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/libetebase:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cyrus-sasl:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/akonadi-calendar",
			"zoi:@main/kde/akonadi-contacts",
			"zoi:@main/kde/akonadi-mime",
			"zoi:@main/kde/kcalendarcore",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdav",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kimap",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kldap",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmbox",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libkgapi",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qca-qt6",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-networkauth",
			"zoi:@main/kde/qt6-speech",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/kde/qtkeychain-qt6",
		},
		optional = {
			"zoi:@main/libetebase: the EteSync resource",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "kdepim-runtime-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
		})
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
			# The server's socket is below the runtime directory, and the path
			# of a socket has at most 107 characters: keep it short. Without a
			# terminal Qt logs to the journal.
			export QT_QPA_PLATFORM=offscreen QT_FORCE_STDERR_LOGGING=1 HOME="$PWD/test-home"
			export XDG_RUNTIME_DIR="$(mktemp -d /tmp/ak.XXXXXX)"
			trap 'rm -rf "$XDG_RUNTIME_DIR"' EXIT
			rm -rf "$HOME" && mkdir -p "$HOME"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E '(testresourcetask|akonadi-mysql-icalcategoriestotagsmigrationtest|akonadi-mysql-pop3test|akonadi-mysql-synctest|akonadi-sqlite-icalcategoriestotagsmigrationtest|akonadi-sqlite-pop3test|akonadi-sqlite-synctest|schedulertest|testaddcollectiontask|testadditemtask|testchangecollectiontask|testchangeitemtask|testexpungecollectiontask|testmoveitemstask|testretrievecollectionmetadatatask|testretrievecollectionstask|testretrieveitemstask|testretrieveitemtask|testsessionpool)|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libakonadi-filestore.so.6"
			test -e "$ROOT/usr/lib/libakonadi-singlefileresource-widget.so.6"
			test -e "$ROOT/usr/lib/libakonadi-singlefileresource.so.6"
			test -e "$ROOT/usr/lib/libfolderarchivesettings.so.6"
			test -e "$ROOT/usr/lib/libkmindexreader.so.6"
			test -e "$ROOT/usr/lib/libmaildir.so.6"
			test -e "$ROOT/usr/lib/libnewmailnotifier.so.6"
			readelf -d "$ROOT/usr/lib/libmaildir.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/akonadi_birthdays_resource"
			test -x "$ROOT/usr/bin/akonadi_contacts_resource"
			test -x "$ROOT/usr/bin/akonadi_davgroupware_resource"
			test -x "$ROOT/usr/bin/akonadi_ews_resource"
			test -x "$ROOT/usr/bin/akonadi_ewsmta_resource"
			readelf -d "$ROOT/usr/bin/akonadi_etesync_resource" | grep -q 'libetebase\.so\.0'
			test -x "$ROOT/usr/bin/akonadi_google_resource"
			test -x "$ROOT/usr/bin/akonadi_graph_resource"
			test -x "$ROOT/usr/bin/akonadi_graphmta_resource"
			test -x "$ROOT/usr/bin/akonadi_ical_resource"
			test -x "$ROOT/usr/bin/akonadi_icaldir_resource"
			test -x "$ROOT/usr/bin/akonadi_imap_resource"
			test -x "$ROOT/usr/bin/akonadi_maildir_resource"
			test -x "$ROOT/usr/bin/akonadi_maildispatcher_agent"
			test -x "$ROOT/usr/bin/akonadi_mbox_resource"
			test -x "$ROOT/usr/bin/akonadi_migration_agent"
			test -x "$ROOT/usr/bin/akonadi_mixedmaildir_resource"
			test -x "$ROOT/usr/bin/akonadi_newmailnotifier_agent"
			test -x "$ROOT/usr/bin/akonadi_openxchange_resource"
			test -x "$ROOT/usr/bin/akonadi_pop3_resource"
			test -x "$ROOT/usr/bin/akonadi_vcard_resource"
			test -x "$ROOT/usr/bin/akonadi_vcarddir_resource"
			test -x "$ROOT/usr/bin/gidmigrator"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/akonadi.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/akonadi/config/birthdaysconfig.so"
			test -f "$ROOT/usr/lib/qt6/plugins/pim6/kcms/common/kcm_ldap.so"
			test -f "$ROOT/usr/share/applications/org.kde.akonadi_contacts_resource.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.akonadi_davgroupware_resource.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
