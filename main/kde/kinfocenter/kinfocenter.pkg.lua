local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0798d35ba40575d26f1ef86a3872cea2ae441743344e0229c52496aff6a8793c2934aa67de4e8b74f005e736cd078ac30d07bd9a86bca9ba0ec3dafc01a5836c"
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
	"BSD-3-Clause",
	"CC0-1.0",
	"FSFAP",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KInfoCenter and its KCMs (memory, CPU, PCI, USB, network, energy,
-- graphics through OpenGL, EGL, Vulkan, VA-API, OpenCL, Wayland and X11,
-- firmware security through fwupd, SMBIOS through dmidecode), with the
-- tools they run as runtime dependencies, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "kinfocenter",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A utility that provides information about a computer system",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kinfocenter",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND FSFAP AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kinfocenter" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kinfocenter" },
		hints = { dnf = "kinfocenter", pacman = "kinfocenter" },
	},
	tags = { "kde", "plasma", "qt", "system-information", "settings" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kinfocenter-"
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
					"zoi:@core/libdrm",
					"zoi:@core/libusb",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/vulkan-headers",
					"zoi:@main/fwupd:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-graphs:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
					"zoi:@main/kde/systemsettings",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/dmidecode",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/iproute2",
			"zoi:@core/libdrm",
			"zoi:@core/libusb",
			"zoi:@core/lm_sensors",
			"zoi:@core/pulseaudio",
			"zoi:@core/systemd:libs",
			"zoi:@main/aha",
			"zoi:@main/clinfo",
			"zoi:@main/glu",
			"zoi:@main/kde/kauth",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdeclarative",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-graphs",
			"zoi:@main/kde/solid",
			"zoi:@main/kde/systemsettings",
			"zoi:@main/libdisplay-info",
			"zoi:@main/libglvnd",
			"zoi:@main/libva-utils",
			"zoi:@main/mesa-utils",
			"zoi:@main/vulkan-tools",
			"zoi:@main/wayland-utils",
			"zoi:@main/xorg/xdpyinfo",
		},
		optional = {
			"zoi:@main/fwupd: firmware security module",
			"zoi:@main/kde/plasma-disks: SMART devices health monitor",
		},
	},
})

local src = "kinfocenter-" .. version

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
		test -x "$ROOT/usr/bin/kinfocenter"
		test -x "$ROOT/usr/lib/kinfocenter-egl-helper"
		test -x "$ROOT/usr/lib/kinfocenter-vulkan-helper"
		test -x "$ROOT/usr/lib/kf6/kauth/kinfocenter-dmidecode-helper"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/kcm_about-distro.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/kinfocenter/kcm_audio_information.so"
		test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/kinfocenter/kcm_block_devices.so"
		test -f "$ROOT/usr/lib/qt6/qml/org/kde/kinfocenter/private/qmldir"
	]],
		{ VER = version }
	)
	return true
end
