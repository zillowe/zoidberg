local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"33a711003ae730d8ba41688984197d0cd35513c92194cbb134b8303ecbdc54b1571bd7e15536271d540f7592267c4d8f4af4df0714f7d62041d0b65ed1263ae4"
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
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- Plasma's volume control, as Arch Linux builds it: the audio volume
-- applet, the audio settings module, the kded module for the volume
-- keys and the QML module, over the PulseAudio API (served by
-- PipeWire's pulse server) with libcanberra's feedback sounds. Its
-- tests are not built, as Arch Linux; the staged files are checked.

metadata({
	name = "pa",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plasma applet for audio volume management using PulseAudio",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-pa",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-pa<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-pa", pacman = "plasma-pa" },
	},
	tags = { "kde", "plasma", "audio", "pulseaudio", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-pa-"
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
					"zoi:@core/glib2:devel",
					"zoi:@core/libcanberra",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sound-theme-freedesktop",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/libplasma:dev",
					"zoi:@main/kde/pulseaudio-qt:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libcanberra",
			"zoi:@core/pulseaudio:glib2",
			"zoi:@core/pulseaudio:libs",
			"zoi:@core/sound-theme-freedesktop",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/ksvg",
			"zoi:@main/kde/libplasma",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/pulseaudio-qt",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			-- the PulseAudio server it talks to
			"zoi:@main/pipewire:pulse",
		},
	},
})

local src = "plasma-pa-" .. version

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
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/applets/org.kde.plasma.volume.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_pulseaudio.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/audioshortcutsservice.so"
		test -e "$ROOT/usr/lib/libplasma-volume.so.6"
		readelf -d "$ROOT/usr/lib/libplasma-volume.so.6" | grep -q "libpulse\.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/plasma/private/volume/qmldir"
	]])
	return true
end
