local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"c4b2155dbd33924e5616c170e8ecee6d2c658f329ba85638d582e96804e218292904e6285b78687385f99e0eb71eee79b9a0d17dfb5588fe24c4d96e72559217"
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
	"MIT",
}

-- Aurorae, KWin's theme engine for SVG and QML window decorations, its KCM
-- and the plasma-apply-aurorae helper, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "aurorae",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A themeable window decoration for KWin",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/aurorae",
	license = "CC0-1.0 AND GPL-2.0-or-later AND MIT",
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
		files = { "usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.kwin.aurorae.so" },
		hints = { dnf = "aurorae", pacman = "aurorae" },
	},
	tags = { "kde", "plasma", "qt", "window-decoration", "themes" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/aurorae-"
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
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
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
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdecoration",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kpackage",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-tools",
		},
	},
})

local src = "aurorae-" .. version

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
		test -x "$ROOT/usr/lib/plasma-apply-aurorae"
		test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3.kcm/kcm_auroraedecoration.so"
		test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.kwin.aurorae.so"
		test -f "$ROOT/usr/lib/qt6/plugins/org.kde.kdecoration3/org.kde.kwin.aurorae.v2.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kwin/decoration/qmldir"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kwin/decorations/plastik/qmldir"
	]],
		{ VER = version }
	)
	return true
end
