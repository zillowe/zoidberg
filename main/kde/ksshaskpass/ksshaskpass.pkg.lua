local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"828b2841453a3dddda00d316ee15c9ca813a17166d7c4154176f35c3ddd27943d6794bfe2353c5034327f35876c65c952cf4b3a6d04777b5a92e5729fc3aaf6b"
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
	"GPL-2.0-or-later",
}

-- ksshaskpass, as Arch Linux builds it: the SSH_ASKPASS helper that asks
-- for SSH key passphrases with KDE's password dialog and keeps them in
-- the wallet (QtKeychain), with its manual page. Set SSH_ASKPASS to
-- /usr/bin/ksshaskpass to use it. Its tests are not built, as Arch
-- Linux; the staged files are checked.

metadata({
	name = "ksshaskpass",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ssh-add helper that uses kwallet and kpassworddialog",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/ksshaskpass",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "ksshaskpass" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "ksshaskpass", pacman = "ksshaskpass" },
	},
	tags = { "kde", "plasma", "ssh", "askpass", "security" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/ksshaskpass-"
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
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qtkeychain-qt6",
		},
	},
})

local src = "ksshaskpass-" .. version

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
		test -x "$ROOT/usr/bin/ksshaskpass"
		readelf -d "$ROOT/usr/bin/ksshaskpass" | grep -q "libqt6keychain\.so"
		test -f "$ROOT/usr/share/man/man1/ksshaskpass.1"
	]])
	return true
end
