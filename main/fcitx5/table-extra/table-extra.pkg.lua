local version = ZOI.VERSION or "5.1.13"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"3046ab40044143daf0f1ab3f76aca3e6306ae53a14898c403d41b71f8fb2e2a6187b858474c7098358abdaec5b7a7ccb8afa16271dc18202af389e2868aa7ffb"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Extra Chinese tables for Fcitx 5's table input method, as Arch Linux
-- builds them: Array 30, Boshiamy, Cangjie 3 and 5, Quick, Scj6, Wubi
-- 98, Zhengma and others, compiled with libime's table tool
-- (@main/libime), with their input method entries, icons and
-- translations. The table engine is in @main/fcitx5/chinese-addons.
-- Data only; upstream has no tests, so test() checks the staged tables.

metadata({
	name = "table-extra",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	description = "Extra tables for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-table-extra",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	replaces = { "@main/fcitx5-table-extra<=5.1.13" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-table-extra", pacman = "fcitx5-table-extra", apt = "fcitx5-table-extra" },
	},
	tags = { "data", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-table-extra/fcitx5-table-extra-"
				.. version
				.. ".tar.zst",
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
					"zoi:@main/boost:dev",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/libime:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/fcitx5/chinese-addons",
		},
	},
})

local src = "fcitx5-table-extra-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/GPL-3.0-or-later.txt")
end

function test()
	-- The staged tables, each with its input method entry.
	sh.run([[
		test -s "$ROOT/usr/share/fcitx5/table/cangjie5.main.dict"
		test -s "$ROOT/usr/share/fcitx5/inputmethod/cangjie5.conf"
		for conf in "$ROOT"/usr/share/fcitx5/inputmethod/*.conf; do
			name="$(basename "$conf" .conf)"
			test -s "$ROOT/usr/share/fcitx5/table/$name.main.dict"
		done
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.TableExtra.metainfo.xml"
	]])
	return true
end
