local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a8b9e5c12ae88230f1d708c8a7bfddfa92de8a3bf8fb17639b6a1535cb4b743c9b886e2c5a4de03967f020a9a81910c885edfcbe09acf9dbf3e15b462f9fc00c"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"FSFAP",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- The admin:// KIO worker, its polkit-authorized helper (a D-Bus system
-- service) and the "Open as Administrator" file item action, as Arch Linux
-- builds them.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.

metadata({
	name = "admin",
	repo = "main/kde/kio",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Manage files as administrator using the admin:// KIO protocol",
	website = "https://invent.kde.org/system/kio-admin",
	git = "https://invent.kde.org/system/kio-admin",
	license = "BSD-3-Clause AND CC0-1.0 AND FSFAP AND GPL-2.0-only AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/kio-admin<=26.12.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/qt6/plugins/kf6/kio/admin.so" },
		hints = { dnf = "kio-admin", pacman = "kio-admin" },
	},
	tags = { "kde", "kio", "filesystem", "polkit", "administration" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kio-admin-"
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
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/polkit-qt6:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libatomic",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/polkit-qt6",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "kio-admin-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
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
	sh.run(
		[[
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kfileitemaction/kio-admin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/admin.so"
		test -f "$ROOT/usr/share/metainfo/org.kde.kio.admin.metainfo.xml"
		test -x "$ROOT/usr/lib/kf6/kio-admin-helper"
		test -f "$ROOT/usr/share/polkit-1/actions/org.kde.kio.admin.policy"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.kde.kio.admin.service"
	]],
		{ VER = version }
	)
	return true
end
