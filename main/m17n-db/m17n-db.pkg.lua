local version = ZOI.VERSION or "1.8.20"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the m17n project's Savannah downloads); the
-- hash matches Fedora's sources file (sha512), and the tarball is checked
-- against its signature. It is made by Mike Fabian, m17n's maintainer,
-- whose key is in Savannah's keyring of the project's members (the
-- committed key is keys.openpgp.org's copy, whose expiry is extended to
-- 2030; Arch Linux builds the git tag).
local sha512 =
	"2097153c4b2185aa374b1b01239d2d89b6ad31d27aca2ae1694c2eb34e37535070d03fe51effa90a806e3cd5133e5a850e5754ea4536513b1c484e28da64319b"
-- Mike Fabian, who signs m17n releases.
local signing_keys = { "1038AFCA745D84B3B422AE2E6F0ADE6E8BB76242" }

-- The m17n database: the input method maps (.mim files for well over a
-- hundred languages and scripts), character property tables, charset
-- maps (built from glibc's /usr/share/i18n/charmaps) and font layout
-- tables that m17n-lib (@main/m17n-lib) reads, as Arch Linux builds it
-- (it removes hu-rovas-post.mim, as Arch Linux does). Fcitx 5's m17n
-- engine (@main/fcitx5-m17n) and IBus's offer its input methods. Data
-- only, with the m17n-db helper script and its pkg-config file.
-- Upstream has no tests; test() checks the staged data.

metadata({
	name = "m17n-db",
	repo = "main",
	version = version,
	revision = "1",
	description = "Multilingual text processing library (database)",
	website = "https://www.nongnu.org/m17n/",
	git = "https://git.savannah.nongnu.org/git/m17n/m17n-db.git",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The m17n project",
		website = "https://www.nongnu.org/m17n/",
	},
	bins = { "m17n-db" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "m17n-db", pacman = "m17n-db", apt = "m17n-db" },
	},
	tags = { "data", "input-method", "i18n" },
	sources = {
		{
			url = "https://download.savannah.gnu.org/releases/m17n/m17n-db-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/glibc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			-- m17n-lib reads glibc's charset maps through the database.
			"zoi:@core/glibc",
		},
	},
})

local src = "m17n-db-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	-- As Arch Linux.
	sh.run([[rm "$ROOT"/usr/share/m17n/hu-rovas-post.mim]])
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged maps, tables and pkg-config file.
	sh.run(
		[[
		test -s "$ROOT/usr/share/m17n/mdb.dir"
		test -s "$ROOT/usr/share/m17n/vi-telex.mim"
		test -s "$ROOT/usr/share/m17n/hi-inscript.mim"
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" \
			--with-path="$ROOT/usr/share/pkgconfig" --modversion m17n-db)" = "$VER"
		test -x "$ROOT/usr/bin/m17n-db"
	]],
		{ VER = version }
	)
	return true
end
