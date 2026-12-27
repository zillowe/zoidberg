local version = ZOI.VERSION or "5.1.11"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"7be8618704abde331efb92cc0ebda2fc4f0fd5ec385e6d692743da822679fab2e9d95a1acf68e18628206e6d1bb4f675740f16e7cb4001ace44824c7a9881723"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's Korean input method, on libhangul (@main/libhangul), as Arch
-- Linux builds it: the engine addon, its input method entries and the
-- translations. Upstream's tests run in test(), as Arch Linux's check()
-- runs them.

metadata({
	name = "hangul",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Hangul Wrapper for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-hangul",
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
	replaces = { "@main/fcitx5-hangul<=5.1.11" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-hangul", pacman = "fcitx5-hangul", apt = "fcitx5-hangul" },
	},
	tags = { "c++", "input-method", "i18n", "korean" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-hangul/fcitx5-hangul-" .. version .. ".tar.zst",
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
					"zoi:@main/libhangul:dev",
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
			"zoi:@main/libhangul",
		},
	},
})

local src = "fcitx5-hangul-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DENABLE_TEST=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged addon and
	-- its entries.
	sh.run([[
		ctest --test-dir build --output-on-failure
		set -- "$ROOT"/usr/lib/fcitx5/*hangul.so
		readelf -d "$1" | grep -q 'libhangul\.so'
		grep -q '^Library=' "$ROOT/usr/share/fcitx5/addon/hangul.conf"
		test -s "$ROOT/usr/share/fcitx5/inputmethod/hangul.conf"
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.Hangul.metainfo.xml"
	]])
	return true
end
