local version = ZOI.VERSION or "4.20.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Salsa's (Debian GitLab) archive of the v4.20.1 tag, the tree Arch Linux
-- builds, pinned by hash; the hash matches Fedora's sources file (sha512).
-- Upstream publishes no signature.
local sha512 =
	"2b5690b109da3d4f969c62f1a9653f6a12f6529794b97d0c834d708ff9a407bc0193047992b2acea7525f4638a68dbd9a6dceec8b0b0d08f23a2fd2e3124b1d2"

-- The ISO 639, 3166, 4217 and 15924 lists (JSON data, the translations and
-- the pkg-config file), as Arch Linux builds them with Meson.

metadata({
	name = "iso-codes",
	repo = "main",
	version = version,
	revision = "1",
	description = "Lists of the country, language and currency names",
	website = "https://salsa.debian.org/iso-codes-team/iso-codes",
	git = "https://salsa.debian.org/iso-codes-team/iso-codes",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Debian iso-codes team",
		website = "https://salsa.debian.org/iso-codes-team/iso-codes",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "iso", "locale", "i18n" },
	sources = {
		{
			url = "https://salsa.debian.org/iso-codes-team/iso-codes/-/archive/v"
				.. version
				.. "/iso-codes-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gettext",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "iso-codes-v" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test()
	-- Upstream's checks of the data, then the staged files: the JSON lists,
	-- a translation and the pkg-config file.
	meson.test("build")
	sh.run([[
		for f in iso_639-2 iso_639-3 iso_3166-1 iso_3166-2 iso_4217 iso_15924; do
			python3 -c 'import json, sys; json.load(open(sys.argv[1]))' "$ROOT/usr/share/iso-codes/json/$f.json"
		done
		grep -q '"alpha_2": "OM"' "$ROOT/usr/share/iso-codes/json/iso_3166-1.json"
		test -f "$ROOT/usr/share/locale/de/LC_MESSAGES/iso_3166-1.mo"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion iso-codes)" = "$VER"
	]], { VER = version })
	return true
end
