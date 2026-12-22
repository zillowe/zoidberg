local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"a6f9fa3dc99ec563bae3e5ab40ae11edef8c4c3fd761adc807a2f9c0589997c1ab706f0bc606d844d77ed0e559709e82f983772144e04fdc1f6d8c0aad43f001"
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
	"LGPL-2.1-or-later",
}

-- KWallet's PAM module, as Arch Linux builds it: pam_kwallet5 unlocks the
-- user's wallet with the login password, and pam_kwallet_init (started
-- by its autostart entry and systemd user unit) hands the key to
-- kwalletd through socat. Upstream ships no automated tests; the staged
-- files are checked.

metadata({
	name = "kwallet-pam",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KWallet PAM integration",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kwallet-pam",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-or-later",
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
		hints = { dnf = "pam-kwallet", pacman = "kwallet-pam" },
	},
	tags = { "kde", "plasma", "pam", "kwallet", "security" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kwallet-pam-"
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
					"zoi:@core/libgcrypt",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libgcrypt",
			"zoi:@core/pam",
			"zoi:@main/kde/kwallet",
			"zoi:@main/socat",
		},
	},
})

local src = "kwallet-pam-" .. version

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
	-- The staged files, and what the programs link.
	sh.run([[
		test -f "$ROOT/usr/lib/security/pam_kwallet5.so"
		readelf -d "$ROOT/usr/lib/security/pam_kwallet5.so" | grep -q "libgcrypt\.so"
		test -x "$ROOT/usr/lib/pam_kwallet_init"
		test -f "$ROOT/usr/lib/systemd/user/plasma-kwallet-pam.service"
		test -f "$ROOT/etc/xdg/autostart/pam_kwallet_init.desktop"
	]])
	return true
end
