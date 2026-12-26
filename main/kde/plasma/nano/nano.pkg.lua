local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (SHA512), and the release is checked against its
-- signature, made with a key Arch Linux lists.
local sha512 =
	"119605daf23ed598a073d86c2e04407ea1ae2dd5ed037bd75b01828ab1745167f3a73bea2aec3f927314d0ed9b642344b4f534896df1bead79677b4d85418007"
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
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- Plasma Nano, a minimal Plasma shell package for embedded devices, as
-- Arch Linux builds it: the org.kde.plasma.nano shell and its private QML
-- plugin (the full-screen overlay and startup feedback). Plasma Bigscreen
-- (@main/kde/plasma/bigscreen) builds on it. It has no tests; the staged
-- files are checked.

metadata({
	name = "nano",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A minimal Plasma shell package intended for embedded devices",
	website = "https://invent.kde.org/plasma/plasma-nano",
	git = "https://invent.kde.org/plasma/plasma-nano",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-nano<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-nano", pacman = "plasma-nano" },
	},
	tags = { "kde", "plasma", "shell", "embedded", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-nano-"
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
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwayland:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/libplasma:dev",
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
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/kwayland",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/qt6/5compat",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
		},
	},
})

local src = "plasma-nano-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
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
	-- The staged shell package and QML plugin.
	sh.run([[
		test -f "$ROOT/usr/share/plasma/shells/org.kde.plasma.nano/metadata.json"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/private/nanoshell/qmldir"
		plugin="$(ls "$ROOT"/usr/lib/qt6/qml/org/kde/plasma/private/nanoshell/*.so | head -1)"
		readelf -d "$plugin" | grep -q 'libKF6WindowSystem\.so\.6'
		readelf -d "$plugin" | grep -q 'libKWaylandClient\.so\.6'
	]])
	return true
end
