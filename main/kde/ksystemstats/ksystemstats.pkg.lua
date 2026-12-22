local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a0a22f0bbeec1eaa8930938241677915aa72e322085502613687874479fa90e63c206e50f654a220ae0f2c1963881cf8b7fedd4b1bba81a5c74119477d9a2b24"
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
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- ksystemstats, the sensor daemon behind System Monitor and the Plasma
-- monitor applets (started by a systemd user unit), with its CPU, memory,
-- disk, GPU (udev), network (libnl and NetworkManagerQt) and lm_sensors
-- plugins, and kstatsviewer, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "ksystemstats",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A plugin based system monitoring daemon",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/ksystemstats",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kstatsviewer", "ksystemstats" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kstatsviewer" },
		hints = { dnf = "ksystemstats", pacman = "ksystemstats" },
	},
	tags = { "kde", "plasma", "qt", "monitoring", "sensors", "daemon" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/ksystemstats-"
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
					"zoi:@core/libcap",
					"zoi:@core/libdrm",
					"zoi:@core/libnl",
					"zoi:@core/lm_sensors",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/libksysguard:dev",
					"zoi:@main/kde/networkmanager-qt:dev",
					"zoi:@main/kde/qt6-base:dev",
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
			"zoi:@core/libcap",
			"zoi:@core/libdrm",
			"zoi:@core/lm_sensors",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/libksysguard",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/solid",
		},
		optional = {
			"zoi:@core/libnl: network usage monitor",
			"zoi:@main/kde/networkmanager-qt: network usage monitor",
			"zoi:@core/systemd:libs: GPU monitor",
		},
	},
})

local src = "ksystemstats-" .. version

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
		test -x "$ROOT/usr/bin/kstatsviewer"
		test -x "$ROOT/usr/bin/ksystemstats"
		test -x "$ROOT/usr/lib/ksystemstats_intel_helper"
		test -x "$ROOT/usr/lib/ksystemstats_xe_helper"
		test -f "$ROOT/usr/lib/qt6/plugins/ksystemstats/ksystemstats_plugin_cpu.so"
		test -f "$ROOT/usr/lib/qt6/plugins/ksystemstats/ksystemstats_plugin_disk.so"
		test -f "$ROOT/usr/lib/qt6/plugins/ksystemstats/ksystemstats_plugin_gpu.so"
		test -f "$ROOT/usr/lib/systemd/user/plasma-ksystemstats.service"
	]],
		{ VER = version }
	)
	return true
end
