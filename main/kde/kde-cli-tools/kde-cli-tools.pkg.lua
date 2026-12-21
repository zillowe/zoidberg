local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0a993d10b5b8f0dc329a7c9d30029cb91a6a6fd5366eded50bd7feaccb94a104e74ff13000126330826fc89214d2a96696765e4c7619bd16aebd40dfd91b7cf0"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"Artistic-2.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- kde-open, kioclient, kstart, kdesu, keditfiletype, kmimetypefinder,
-- kde-inhibit and the other command-line helpers of the Plasma session,
-- with their KDE 5 compatibility names, as Arch Linux builds them.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "kde-cli-tools",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools based on KDE Frameworks to better interact with the system",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kde-cli-tools",
	license = "Artistic-2.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		"kbroadcastnotification",
		"kde-inhibit",
		"kde-open",
		"kde-open5",
		"kdecp",
		"kdecp5",
		"kdemv",
		"kdemv5",
		"keditfiletype",
		"keditfiletype5",
		"kinfo",
		"kioclient",
		"kioclient5",
		"kmimetypefinder",
		"kmimetypefinder5",
		"kstart",
		"kstart5",
		"ksvgtopng",
		"ksvgtopng5",
		"plasma-open-settings",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kioclient" },
		hints = { dnf = "kde-cli-tools", pacman = "kde-cli-tools" },
	},
	tags = { "kde", "plasma", "qt", "cli", "tools" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kde-cli-tools-"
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
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdesu:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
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
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdesu",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-svg",
		},
		optional = {
			"zoi:@main/kde/kinfocenter: for kinfo",
		},
	},
})

local src = "kde-cli-tools-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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
	sh.run(
		[[
		test -x "$ROOT/usr/bin/kbroadcastnotification"
		test -x "$ROOT/usr/bin/kde-inhibit"
		test -x "$ROOT/usr/bin/kde-open"
		test -x "$ROOT/usr/bin/kde-open5"
		test -x "$ROOT/usr/bin/kdecp"
		test -x "$ROOT/usr/bin/kdecp5"
		test -x "$ROOT/usr/bin/kdemv"
		test -x "$ROOT/usr/bin/kdemv5"
		test -x "$ROOT/usr/bin/keditfiletype"
		test -x "$ROOT/usr/bin/keditfiletype5"
		test -x "$ROOT/usr/bin/kinfo"
		test -x "$ROOT/usr/bin/kioclient"
		test -x "$ROOT/usr/bin/kioclient5"
		test -x "$ROOT/usr/bin/kmimetypefinder"
		test -x "$ROOT/usr/bin/kmimetypefinder5"
		test -x "$ROOT/usr/bin/kstart"
		test -x "$ROOT/usr/bin/kstart5"
		test -x "$ROOT/usr/bin/ksvgtopng"
		test -x "$ROOT/usr/bin/ksvgtopng5"
		test -x "$ROOT/usr/bin/plasma-open-settings"
		test -x "$ROOT/usr/lib/kf6/kdeeject"
		test -x "$ROOT/usr/lib/kf6/kdesu"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings_qwidgets/kcm_filetypes.so"
	]],
		{ VER = version }
	)
	return true
end
