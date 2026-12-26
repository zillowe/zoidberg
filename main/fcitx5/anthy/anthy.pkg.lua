local version = ZOI.VERSION or "5.1.12"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"b46ad2cbbcb0bdb0f979ed3e20877181a1bc8a8129f750a80b194b741061fff06906c2d54929712f79211836ed4fc150bca1a335b2f0cadf6eed1d0d28a4d7fa"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Fcitx 5's Japanese input method, on Anthy Unicode (@main/anthy-unicode,
-- which upstream's build prefers over Anthy; Fedora builds it so too):
-- the engine addon with its key and romaji tables, its input method
-- entry, icons and the translations, as Arch Linux builds it. Upstream's tests run in test(), as Arch Linux's check()
-- runs them.

metadata({
	name = "anthy",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Anthy Wrapper for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-anthy",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	replaces = { "@main/fcitx5-anthy<=5.1.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-anthy", pacman = "fcitx5-anthy", apt = "fcitx5-anthy" },
	},
	tags = { "c++", "input-method", "i18n", "japanese" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-anthy/fcitx5-anthy-" .. version .. ".tar.zst",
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
					"zoi:@main/anthy-unicode:dev",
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
			"zoi:@main/anthy-unicode",
		},
	},
})

local src = "fcitx5-anthy-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DENABLE_TEST=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged addon and
	-- its entries.
	sh.run([[
		ctest --test-dir build --output-on-failure
		set -- "$ROOT"/usr/lib/fcitx5/*anthy.so
		readelf -d "$1" | grep -q 'libanthy-unicode\.so'
		grep -q '^Library=' "$ROOT/usr/share/fcitx5/addon/anthy.conf"
		test -s "$ROOT/usr/share/fcitx5/inputmethod/anthy.conf"
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.Anthy.metainfo.xml"
	]])
	return true
end
