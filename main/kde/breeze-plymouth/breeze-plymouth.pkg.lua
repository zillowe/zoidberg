local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash is Arch Linux's PKGBUILD's (SHA256:
-- Fedora does not package it), and the release is checked against its
-- signature, made with a key Arch Linux lists.
local sha256 = "f33cf00271b179b1d7357bde07c5a9304ff27c65f18f547715140f7542fe6836"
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
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- The Breeze boot splash themes for Plymouth, as Arch Linux builds them:
-- the graphical breeze theme and the breeze-text plugin and theme. The
-- name on the splash screen is set to Parlex Linux (upstream reads it
-- from the build host's os-release). Upstream ships no automated tests;
-- the staged files are checked.

metadata({
	name = "breeze-plymouth",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plymouth theme for the Breeze visual style for the Plasma Desktop",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/breeze-plymouth",
	license = "BSD-2-Clause AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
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
		hints = { dnf = "plasma-breeze", pacman = "breeze-plymouth" },
	},
	tags = { "kde", "plasma", "plymouth", "boot", "theme" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/breeze-plymouth-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@main/plymouth:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@main/plymouth",
		},
	},
})

local src = "breeze-plymouth-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DDISTRO_NAME=Parlex Linux",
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
		test -f "$ROOT/usr/lib/plymouth/breeze-text.so"
		readelf -d "$ROOT/usr/lib/plymouth/breeze-text.so" | grep -q "libply\.so"
		test -f "$ROOT/usr/share/plymouth/themes/breeze/breeze.plymouth"
		test -f "$ROOT/usr/share/plymouth/themes/breeze-text/breeze-text.plymouth"
		grep -rq "Parlex Linux" "$ROOT/usr/share/plymouth/themes/breeze" "$ROOT/usr/lib/plymouth/breeze-text.so"
	]])
	return true
end
