local version = ZOI.VERSION or "5.1.13"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"3d073d8a4c199b7bf0460182952a64e770061ab8aea3db0533d73352c870c9d8e1237d1713ac3e5c5b9e32965c45184f33cba29f37c42e5999b2df02563bd5d0"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's Zhuyin (Bopomofo) input method for Traditional Chinese, on
-- libchewing (@main/libchewing), as Arch Linux builds it: the engine addon, its input method entries and the
-- translations. Upstream's tests run in test(), as Arch Linux's check()
-- runs them.

metadata({
	name = "chewing",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Chewing Wrapper for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-chewing",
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
	replaces = { "@main/fcitx5-chewing<=5.1.13" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-chewing", pacman = "fcitx5-chewing", apt = "fcitx5-chewing" },
	},
	tags = { "c++", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-chewing/fcitx5-chewing-" .. version .. ".tar.zst",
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
					"zoi:@main/libchewing:dev",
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
			"zoi:@main/libchewing",
		},
	},
})

local src = "fcitx5-chewing-" .. version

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
		set -- "$ROOT"/usr/lib/fcitx5/*chewing.so
		readelf -d "$1" | grep -q 'libchewing\.so'
		grep -q '^Library=' "$ROOT/usr/share/fcitx5/addon/chewing.conf"
		test -s "$ROOT/usr/share/fcitx5/inputmethod/chewing.conf"
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.Chewing.metainfo.xml"
	]])
	return true
end
