local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"23e117465f33a84196babaffd6a424f170537fd7990b10ab9129a01e8d3b99df5e7a979297a1c7be0fcdadc00d5b895b25a4ae01c48bd476f57c3db9425628d5"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}

-- The wallpapers of past Plasma releases, as Arch Linux packages them,
-- under LGPL-3.0 as Fedora licenses them (upstream ships no LICENSES/).
-- test() checks the staged wallpapers.

metadata({
	name = "workspace-wallpapers",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	description = "Additional wallpapers for the Plasma Workspace",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-workspace-wallpapers",
	license = "LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-workspace-wallpapers<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "usr/share/wallpapers/Altai/metadata.json" },
		hints = { dnf = "plasma-workspace-wallpapers", pacman = "plasma-workspace-wallpapers" },
	},
	tags = { "kde", "plasma", "wallpapers", "artwork" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-workspace-wallpapers-"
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
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "plasma-workspace-wallpapers-" .. version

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
	zlicense(src .. "/COPYING.LGPL3")
end

function test()
	sh.run(
		[[
		test -f "$ROOT/usr/share/wallpapers/Altai/metadata.json"
		test -d "$ROOT/usr/share/wallpapers/Volna"
	]],
		{ VER = version }
	)
	return true
end
