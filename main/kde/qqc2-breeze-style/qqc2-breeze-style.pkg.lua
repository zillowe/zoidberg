local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"aac44c70e91b76c7efdec3ce6b75faf2bfa6e1c4978ff797c4ae493ebb46d1885874643e09cf3ea309c294a4c0ceb04e255afae7aa249e00ed400b4886606281"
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
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"LicenseRef-KFQF-Accepted-GPL",
}

-- The Breeze style for Qt Quick Controls 2 (used by Kirigami applications),
-- as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "qqc2-breeze-style",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Breeze inspired QQC2 style",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/qqc2-breeze-style",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND LicenseRef-KFQF-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "usr/lib/qt6/qml/org/kde/breeze/qmldir" },
		hints = { dnf = "qqc2-breeze-style", pacman = "qqc2-breeze-style" },
	},
	tags = { "kde", "plasma", "qt", "style", "qml" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/qqc2-breeze-style-"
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
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
	},
})

local src = "qqc2-breeze-style-" .. version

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
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kirigami/platform/org.kde.breeze.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/breeze/impl/qmldir"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/breeze/qmldir"
	]],
		{ VER = version }
	)
	return true
end
