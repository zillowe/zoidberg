local version = ZOI.VERSION or "10.24"
local sh = REQUIRE("sh")
-- Upstream's Symbola.zip of 10.24 is no longer published (the author's site
-- is gone, and later releases changed the license), so the file is taken
-- from Fedora's source cache, where Fedora keeps the exact file its
-- gdouros-symbola-fonts 10.24 is built from; the hash matches Fedora's
-- sources file (sha512). No signature is published.
local sha512 =
	"bf6dca0599ca01d77b33e20d3cc50332a35672c3891ca356fa519c70c83face81af817ba1e774c240188ee7e7823fa90ac5b4046f7a30fd7daba4212bdbb96ff"

-- Symbola, a font of symbols, mathematical and technical signs and emoji
-- outlines covering many Unicode blocks, as Fedora's gdouros-symbola-fonts
-- packages it: Symbola.ttf in /usr/share/fonts/symbola, with Fedora's
-- fontconfig file (files/65-gdouros-symbola.conf: Symbola as a serif
-- choice and the "Unicode Symbols" family). The configuration is installed
-- in conf.avail but not enabled: enabled, it would put Symbola ahead of Noto
-- Serif (66-noto-serif.conf) as the default serif; fontconfig still falls
-- back to Symbola for characters no other font has.
-- Licence: version 10.24 is the last one released as "free for any use"
-- (files/LICENSE quotes the author's statement; Fedora calls it
-- LicenseRef-Fedora-UltraPermissive). It allows redistribution and
-- modification, so the package is free and published like any other.
-- Releases 11 and newer are free for personal use only and must not
-- replace this one in main.

metadata({
	name = "ttf-symbola",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Font for symbol blocks of the Unicode standard",
	website = "https://web.archive.org/web/20150625020428/http://users.teilar.gr/~g1951d/",
	license = "LicenseRef-Fedora-UltraPermissive",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "George Douros",
		website = "https://web.archive.org/web/20150625020428/http://users.teilar.gr/~g1951d/",
	},
	-- Fedora's name.
	provides = { "gdouros-symbola-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/symbola/Symbola.ttf" },
		hints = { dnf = "gdouros-symbola-fonts", apt = "fonts-symbola" },
	},
	tags = { "font", "truetype", "symbols", "unicode" },
	sources = {
		{
			url = "https://src.fedoraproject.org/repo/pkgs/gdouros-symbola-fonts/Symbola.zip/sha512/"
				.. sha512
				.. "/Symbola.zip",
			name = "Symbola-" .. version .. ".zip",
			sha512 = sha512,
			-- The zip has no top-level directory.
			extract = "symbola",
		},
	},
})

dependencies({
	test = {
		required = {
			"zoi:@core/fontconfig",
		},
	},
})

function package()
	sh.run([[
		install -Dm644 symbola/Symbola.ttf -t "$ROOT/usr/share/fonts/symbola"
		install -Dm644 "$PKGLUADIR/files/65-gdouros-symbola.conf" -t "$ROOT/usr/share/fontconfig/conf.avail"
	]])
	zlicense("${pkgluadir}/files/LICENSE")
end

function test()
	-- fontconfig reads the font; the configuration is available but not
	-- enabled.
	sh.run([[
		f="$ROOT/usr/share/fonts/symbola/Symbola.ttf"
		fc-query -f '%{family[0]}\n' "$f" | grep -qxF 'Symbola'
		test -f "$ROOT/usr/share/fontconfig/conf.avail/65-gdouros-symbola.conf"
		test ! -e "$ROOT/etc/fonts/conf.d"
	]])
	return true
end
