local version = ZOI.VERSION or "5.1.9"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"7b10bb72c2ae3f959c53da3a83210f7d916cd2e2b7b5915250a5b60f777c2f095ab07c4df826d494dcf8bdc95fc7ab97d0cd257af534c4506036de53cc3271d3"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's m17n engine, as Arch Linux builds it: every input method of
-- the m17n database (@main/m17n-db) through m17n-lib (@main/m17n-lib),
-- with its default list of methods and the translations. Arch Linux runs
-- no tests for it (upstream's need the m17n database's input methods in
-- a running Fcitx instance); test() checks the staged addon.

metadata({
	name = "m17n",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "m17n Wrapper for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-m17n",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	replaces = { "@main/fcitx5-m17n<=5.1.9" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-m17n", pacman = "fcitx5-m17n", apt = "fcitx5-m17n" },
	},
	tags = { "c++", "input-method", "i18n", "multilingual" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-m17n/fcitx5-m17n-" .. version .. ".tar.zst",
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
					"zoi:@main/fcitx5:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/m17n-lib:dev",
					"zoi:@main/m17n-db",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/fcitx5",
			"zoi:@main/m17n-lib",
			"zoi:@main/m17n-db",
		},
	},
})

local src = "fcitx5-m17n-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DENABLE_TEST=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test()
	-- The staged addon, its list of methods and its entries.
	sh.run([[
		set -- "$ROOT"/usr/lib/fcitx5/*m17n.so
		readelf -d "$1" | grep -q 'libm17n'
		grep -q '^Library=' "$ROOT/usr/share/fcitx5/addon/m17n.conf"
		test -s "$ROOT/usr/share/fcitx5/m17n/default"
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.M17N.metainfo.xml"
	]])
	return true
end
