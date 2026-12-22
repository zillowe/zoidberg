local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f57898a25cabde9199e5cb214ee8d7c231fc33ffe0289f0d09862c992d5d4d080a2b455b669a87285132883da85d6a946a6335e7586f6304c25129927e750ee7"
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
	"CC-BY-3.0",
	"CC0-1.0",
	"LGPL-3.0-or-later",
}

-- The Oxygen sound theme (KDE 4's notification sounds), as Arch Linux
-- packages it.
-- test() checks the staged sounds.

metadata({
	name = "oxygen-sounds",
	repo = "main/kde",
	version = version,
	revision = "1",
	description = "The Oxygen Sound Theme",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/oxygen-sounds",
	license = "BSD-2-Clause AND CC-BY-3.0 AND CC0-1.0 AND LGPL-3.0-or-later",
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
		files = { "usr/share/sounds/Oxygen-Sys-Log-In.ogg" },
		hints = { dnf = "oxygen-sounds", pacman = "oxygen-sounds" },
	},
	tags = { "kde", "plasma", "sounds" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/oxygen-sounds-"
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
					"zoi:@core/ninja",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "oxygen-sounds-" .. version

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
	sh.run(
		[[
		test -f "$ROOT/usr/share/sounds/Oxygen-Sys-Log-In.ogg"
	]],
		{ VER = version }
	)
	return true
end
