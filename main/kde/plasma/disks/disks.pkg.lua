local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"e6e39433bae32fce2bf55186e1a5015e9fd931976532083f22e2460f0f7ff2ddd40feb95ed33a9b71e8f16f1feadad7346900910045c35f813c43f93fe0382e1"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"FSFAP",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma's disk health monitor, as Arch Linux builds it: the kded module
-- that watches S.M.A.R.T. data (read through smartctl by a KAuth
-- helper, which finds it in /usr/sbin, Parlex's link to /usr/bin) and
-- notifies of failing disks, and the Info Center module.
-- Its tests are not built, as Arch Linux; the staged files are checked.

metadata({
	name = "disks",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Monitors S.M.A.R.T. capable devices for imminent failure",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-disks",
	license = "BSD-3-Clause AND CC0-1.0 AND FSFAP AND GPL-2.0-only AND GPL-3.0-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-disks<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-disks", pacman = "plasma-disks" },
	},
	tags = { "kde", "plasma", "smart", "disks", "monitoring", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-disks-"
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
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/smartmontools",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kinfocenter",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/solid",
		},
	},
})

local src = "plasma-disks-" .. version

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
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/smart.so"
		test -x "$ROOT/usr/lib/kf6/kauth/kded-smart-helper"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/kinfocenter/kcm_disks.so"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.kde.kded.smart.service"
	]])
	return true
end
