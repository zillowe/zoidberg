local version = ZOI.VERSION or "2.6"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (SHA512). Upstream signs it with Harri Pitkänen's
-- key (as @main/libvoikko), whose user IDs are bound with SHA-1
-- signatures, which Zoi does not accept: the hash stands in.
local sha512 =
	"2290a14a42e8f9283996513fb2d026bdad65b2e014255409659b75ce6812c52937133e8329b0684f8f3dadeb0098321be6acae7a4d16772d4e659bfc37d439ed"

-- The Finnish dictionary of Voikko (@main/libvoikko): the morphology
-- compiled with Foma (@main/foma) into Voikko's VFST format, as Alpine
-- Linux and Fedora build it (Arch Linux has no package for it), installed
-- into /usr/share/voikko, the dictionary path @main/libvoikko is built
-- with. With it, Enchant, Sonnet and LibreOffice check Finnish spelling.

metadata({
	name = "voikko-fi",
	repo = "main",
	version = version,
	revision = "1",
	description = "Finnish dictionary for libvoikko spell checker",
	website = "https://voikko.puimula.org/",
	git = "https://github.com/voikko/corevoikko",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Harri Pitkänen and the Voikko project",
		website = "https://voikko.puimula.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "voikko-fi", apt = "voikko-fi" },
	},
	tags = { "dictionary", "spell-checker", "finnish", "i18n" },
	sources = {
		{
			url = "https://www.puimula.org/voikko-sources/voikko-fi/voikko-fi-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@main/foma",
					"zoi:@main/libvoikko",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/libvoikko",
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "voikko-fi-" .. version

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j"$(nproc)" vvfst]], { SRC = src })
	end)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT/usr/share/voikko/" vvfst-install]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged dictionary through libvoikko's Python module: a Finnish
	-- word is accepted, a misspelt one is not, and a hyphenation is found.
	sh.run([[
		test -f "$ROOT/usr/share/voikko/5/mor-standard/index.txt"
		test -s "$ROOT/usr/share/voikko/5/mor-standard/mor.vfst"
		python -c '
import sys
from libvoikko import Voikko
v = Voikko("fi", path=sys.argv[1])
assert v.spell("kissa")
assert not v.spell("kissssa")
assert v.hyphenate("kissa") == "kis-sa", v.hyphenate("kissa")
v.terminate()
' "$ROOT/usr/share/voikko"
	]])
	return true
end
