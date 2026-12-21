local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"1d68ad08c6bf0b2296a420c4417518353e4e62de39ee373a094870d1c922de49ebbc2e085b68548a0325c1b249b18b864002b4888e7b55e4bcccc806eacecc25"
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
	"BSD-3-Clause",
	"CC0-1.0",
}

-- The Breeze and Breeze Dark themes for GTK 2, 3 and 4 applications,
-- rendered at build time from Breeze's colour schemes (pycairo and sassc),
-- as Arch Linux builds it.
-- test() checks the staged themes.

metadata({
	name = "breeze-gtk",
	repo = "main/kde",
	version = version,
	revision = "1",
	description = "Breeze widget theme for GTK 2 and 3",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/breeze-gtk",
	license = "BSD-3-Clause AND CC0-1.0",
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
		files = { "usr/share/themes/Breeze/gtk-3.0/gtk.css" },
		hints = { dnf = "breeze-gtk-gtk3", pacman = "breeze-gtk" },
	},
	tags = { "kde", "plasma", "theme", "gtk" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/breeze-gtk-"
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
					"zoi:@core/python",
					"zoi:@main/kde/breeze",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/python/pycairo",
					"zoi:@main/sassc",
				},
			},
		},
	},
})

local src = "breeze-gtk-" .. version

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
		test -f "$ROOT/usr/share/themes/Breeze/gtk-3.0/gtk.css"
		test -f "$ROOT/usr/share/themes/Breeze-Dark/gtk-4.0/gtk.css"
	]],
		{ VER = version }
	)
	return true
end
