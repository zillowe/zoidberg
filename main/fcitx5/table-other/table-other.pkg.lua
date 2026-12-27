local version = ZOI.VERSION or "5.1.8"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"42000302f49cf50dbb63c527545d183e159a2d197e78c3ec2d63e051d7e5a56e7c61e95b4d8941c2b8732c04d8ebac638899acd04ed097f6aaaa1b906ae9cc54"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Tables for Fcitx 5's table input method in scripts other than Chinese,
-- as Arch Linux builds them: Amharic, Arabic, Malayalam, Tamil, Russian
-- and Ukrainian transliteration, Thai, Vietnamese (VIQR), LaTeX, IPA
-- (X-SAMPA), emoji, compose sequences and CNS 11643 codes,
-- compiled with libime's table tool (@main/libime), with their input
-- method entries, icons and translations (the deprecated tables stay
-- off, as upstream's default). The table engine is in
-- @main/fcitx5/chinese-addons.
-- Data only; upstream has no tests, so test() checks the staged tables.

metadata({
	name = "table-other",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	description = "Other tables for Fcitx5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-table-other",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	replaces = { "@main/fcitx5-table-other<=5.1.8" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "fcitx5-table-other", pacman = "fcitx5-table-other", apt = "fcitx5-table-other" },
	},
	tags = { "data", "input-method", "i18n", "multilingual" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-table-other/fcitx5-table-other-"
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

local src = "fcitx5-table-other-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/GPL-3.0-only.txt")
end

function test()
	-- The staged tables, each with its input method entry.
	sh.run([[
		test -s "$ROOT/usr/share/fcitx5/table/latex.main.dict"
		test -s "$ROOT/usr/share/fcitx5/inputmethod/latex.conf"
		for conf in "$ROOT"/usr/share/fcitx5/inputmethod/*.conf; do
			name="$(basename "$conf" .conf)"
			test -s "$ROOT/usr/share/fcitx5/table/$name.main.dict"
		done
		test -s "$ROOT/usr/share/metainfo/org.fcitx.Fcitx5.Addon.TableOther.metainfo.xml"
	]])
	return true
end
