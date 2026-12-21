local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash is Arch Linux's PKGBUILD's (SHA256:
-- Fedora does not package it), and the release is checked against its
-- signature, made with a key Arch Linux lists.
local sha256 = "9762b0c1cff17135cb00a7cbe7af21be2c95a7f1bdc0dfc1269aecd8df47b9b4"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- Kup, Plasma's backup tool, as Arch Linux builds it: the backup daemon
-- and its applet, the settings module, the file browser for bup
-- archives (kup-filedigger, the bup KIO worker) and the purger. Backups
-- use rsync or bup (@main/bup; both optional). Its tests are not built,
-- as Arch Linux; the staged files are checked.

metadata({
	name = "kup",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A backup software for helping people to keep up-to-date backups",
	website = "https://apps.kde.org/kup/",
	git = "https://invent.kde.org/plasma/kup",
	license = "GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kup-daemon", "kup-filedigger", "kup-purger" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "kup", pacman = "kup" },
	},
	tags = { "kde", "plasma", "backup", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kup-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@core/git",
					"zoi:@core/libgit2",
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
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kidletime",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@core/rsync: synced backups",
			"zoi:@main/bup: versioned backups (the bup backend)",
		},
	},
})

local src = "kup-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DQT_MAJOR_VERSION=6",
			"-DBUILD_TESTING=OFF",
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
	-- The staged files, and what the programs link.
	sh.run([[
		test -x "$ROOT/usr/bin/kup-daemon"
		test -x "$ROOT/usr/bin/kup-filedigger"
		readelf -d "$ROOT/usr/bin/kup-filedigger" | grep -q "libgit2\.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/kio_bup.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings_qwidgets/kcm_kup.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.kupapplet.so"
	]])
	return true
end
