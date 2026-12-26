local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"8ecef6081f4ac6777806fe090b94da51b3678edddfc0bb3b9c9720177fc6216f8750e7f3a347ca0252459459549b52952ba91422102c17bf3b359442f2375c1b"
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
	"BSD-2-Clause",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- Plasma Welcome, the first-run and post-upgrade tour of Plasma, as Arch
-- Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "welcome",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A friendly onboarding wizard for Plasma",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-welcome",
	license = "BSD-2-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "plasma-welcome" },
	replaces = { "@main/kde/plasma-welcome<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "plasma-welcome" },
		hints = { dnf = "plasma-welcome", pacman = "plasma-welcome" },
	},
	tags = { "kde", "plasma", "qt", "onboarding", "welcome" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-welcome-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/plasma5support:dev",
					"zoi:@main/kde/qt6/5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma/nm",
			"zoi:@main/kde/plasma5support",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/qt6/svg",
		},
	},
})

local src = "plasma-welcome-" .. version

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
	sh.run(
		[[
		test -x "$ROOT/usr/bin/plasma-welcome"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/kded_plasma_welcome.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/welcome/qmldir"
	]],
		{ VER = version }
	)
	return true
end
