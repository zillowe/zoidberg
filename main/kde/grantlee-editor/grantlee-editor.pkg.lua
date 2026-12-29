local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"bbeb729943766dfaae423c4969693c426e74cf1dd6b0c16354ddb848df17ecaea21e9ccba408d1ec7b8b459f2911e910bc39843cff1d05f0a9805b35d6b63bdb"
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
	"LICENSES/CC0-1.0.txt",
	"LICENSES/GFDL-1.2-or-later.txt",
	"LICENSES/GPL-2.0-or-later.txt",
	"LICENSES/MIT.txt",
}

-- The Grantlee theme editors for KMail's header and KAddressBook's contact
-- views (headerthemeeditor, contactprintthemeeditor, contactthemeeditor), as
-- Arch Linux builds it. Upstream's tests are not built: Arch Linux builds
-- without them; test() checks the staged files.

metadata({
	name = "grantlee-editor",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Editor for Grantlee themes",
	title = "KDE PIM Theme Editors",
	long_description = [[
Three editors for themes of KDE's mail and contact programs:

- **KMail Header Theme Editor** changes how KMail shows the header of messages
- **Contact Theme Editor** changes how KAddressBook shows contacts
- **Contact Print Theme Editor** changes how KAddressBook prints them

Themes are written in HTML with placeholders, and each editor has a preview.
]],
	categories = { "office", "develop" },
	website = "https://kontact.kde.org/",
	git = "https://invent.kde.org/pim/grantlee-editor",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND MIT",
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
		"contactprintthemeeditor",
		"contactthemeeditor",
		"headerthemeeditor",
	},
	provides = {
		"libgrantleethemeeditor.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgrantleethemeeditor.so.6" },
		hints = { dnf = "grantlee-editor", pacman = "grantlee-editor" },
	},
	tags = { "kde", "qt6", "application", "pim", "theme-editor" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/grantlee-editor-"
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
					"zoi:@main/kde/akonadi/contacts:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/grantleetheme:dev",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/ktextaddons:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/messagelib:dev",
					"zoi:@main/kde/pimcommon:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/akonadi/contacts",
			"zoi:@main/kde/grantleetheme",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcontacts",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/ktextaddons",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/messagelib",
			"zoi:@main/kde/pimcommon",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/webengine",
			"zoi:@main/kde/syntax-highlighting",
		},
	},
})

local src = "grantlee-editor-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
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
			test -e "$ROOT/usr/lib/libgrantleethemeeditor.so.6"
			readelf -d "$ROOT/usr/lib/libgrantleethemeeditor.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/contactprintthemeeditor"
			test -x "$ROOT/usr/bin/contactthemeeditor"
			test -x "$ROOT/usr/bin/headerthemeeditor"
			test -f "$ROOT/usr/share/applications/org.kde.contactprintthemeeditor.desktop"
			test -f "$ROOT/usr/share/applications/org.kde.contactthemeeditor.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
