local version = ZOI.VERSION or "4.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "18541ec1a66e2b72d61baed44a90ef13b74e76ed29fecaeeff57cf48309c09daf6c052cc3e973ee33e69c1138dd284cd9d425b34b731280e6b679e43d8e2c945"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "roman-numerals",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Manipulate well-formed Roman numerals",
	website = "https://github.com/AA-Turner/roman-numerals",
	license = "0BSD OR CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The roman-numerals developers",
		website = "https://github.com/AA-Turner/roman-numerals",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "text" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/roman-numerals/roman_numerals-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/flit-core",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "roman_numerals-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENCE.rst")
end

function test()
	-- The packaged version, and numbers converted to and from Roman
	-- numerals.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('roman-numerals') == sys.argv[1], version('roman-numerals')
from roman_numerals import RomanNumeral
assert RomanNumeral(2026).to_uppercase() == "MMXXVI"
assert RomanNumeral(42).to_lowercase() == "xlii"
assert int(RomanNumeral.from_string("XLII")) == 42
PY
	]=],
		{ VER = version }
	)
	return true
end
