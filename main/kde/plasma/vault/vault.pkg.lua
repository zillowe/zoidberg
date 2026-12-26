local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"4dcaa36aad3d56bfb8569a6c447ab050b514b9e2f2d1eb78dacf88230074bc4431320a13e4cb8871d00e9bedfce7f0c717c5b4dc63c8dee41b97073f50b0ccb6"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma Vault, as Arch Linux builds it: the applet, the kded module and
-- the file manager action for encrypted folders, with gocryptfs as the
-- backend (FUSE 3). Old vaults made with CryFS or EncFS open with those
-- programs (@main/cryfs, @main/encfs; optional, as Arch Linux has them).
-- Its tests are not built, as Arch Linux; the staged files are checked.

metadata({
	name = "vault",
	repo = "main/kde/plasma",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Plasma applet and services for creating encrypted vaults",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-vault",
	license = "CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-vault<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-vault", pacman = "plasma-vault" },
	},
	tags = { "kde", "plasma", "encryption", "gocryptfs", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-vault-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/plasma/activities:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/gocryptfs",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/libksysguard",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/networkmanager-qt",
			"zoi:@main/kde/plasma/activities",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
		optional = {
			"zoi:@main/cryfs: to open old vaults created with CryFS",
			"zoi:@main/encfs: to open old vaults created with EncFS",
		},
	},
})

local src = "plasma-vault-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/plasmavault.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/plasmavaultfileitemaction.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.vault.so"
	]])
	return true
end
