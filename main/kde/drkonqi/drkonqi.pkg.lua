local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"668bdd8f00eae29e53df4f1130ead0bcfcaf4e879b13a401c56aace58a66d5d92d17f967ef2a009a6a58ece6b2b1288ac4fbde5fe8d211d7439c063728392200"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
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
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LGPL-3.0-or-later",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- DrKonqi, KDE's crash handler, as Arch Linux builds it: the crash
-- dialog, the systemd-coredump integration (processor, launcher,
-- cleanup and the coredump GUI), the crash reporting to KDE's Bugzilla
-- and Sentry (drkonqi-sentry-postman), and GDB's Python backtrace
-- helpers. As Arch Linux (-DWITH_PYTHON_VENDORING=OFF) the Python modules
-- it needs come from the system (psutil, pygdbmi, sentry-sdk). Its tests
-- are not built, as Arch Linux; the staged files are checked.

metadata({
	name = "drkonqi",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The KDE crash handler",
	long_description = [[
DrKonqi appears when a KDE application crashes. It shows what is known about the crash and can report it to the developers.

Crashed Processes Viewer, which comes with it, lists the crashes that systemd recorded on this computer, with their details.
]],
	categories = { "system", "develop" },
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/drkonqi",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.1-only AND LGPL-3.0-only AND LGPL-3.0-or-later AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "drkonqi-coredump-gui", "drkonqi-sentry-data" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-drkonqi", pacman = "drkonqi" },
	},
	tags = { "kde", "plasma", "crash-handler", "debugging", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/drkonqi-"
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
					-- coredumpctl, gdb and eu-unstrip are looked up at build time
					"zoi:@core/elfutils",
					"zoi:@core/gcc",
					"zoi:@core/gdb",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/psutil",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kitemmodels:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/polkit-qt6:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
					"zoi:@main/python/sentry-sdk",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/elfutils",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/gdb",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/python/psutil",
			"zoi:@core/systemd:libs",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kidletime",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kitemmodels",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kwallet",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/polkit-qt6",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/declarative",
			"zoi:@main/kde/syntax-highlighting",
			"zoi:@main/python/pygdbmi",
			"zoi:@main/python/sentry-sdk",
		},
	},
})

local src = "drkonqi-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
			"-DWITH_PYTHON_VENDORING=OFF",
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
		test -x "$ROOT/usr/lib/drkonqi"
		test -x "$ROOT/usr/lib/drkonqi-coredump-processor"
		test -x "$ROOT/usr/lib/drkonqi-sentry-postman"
		test -x "$ROOT/usr/bin/drkonqi-coredump-gui"
		test -f "$ROOT/usr/lib/systemd/system/drkonqi-coredump-processor@.service"
		test -f "$ROOT/usr/lib/systemd/user/drkonqi-coredump-launcher.socket"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.kde.drkonqi.service"
		! find "$ROOT/usr" -path "*/site-packages/sentry_sdk" | grep -q .
	]])
	return true
end
