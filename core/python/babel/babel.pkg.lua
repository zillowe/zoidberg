local version = ZOI.VERSION or "2.19.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "65568b166b0c2e9fc61f79498ca4e3e26b6d6b959765d32560ef4c28dd8e7e1f857a4685b0c474c9352036161aa24e9b04877d18b81d858ae3bd0e97e4a516d6"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.
-- The sdist carries the compiled CLDR locale data, which Arch Linux
-- regenerates from the CLDR release.

metadata({
	name = "babel",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Internationalization utilities",
	website = "https://babel.pocoo.org/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The babel developers",
		website = "https://babel.pocoo.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pybabel" },
		hints = { dnf = "babel", pacman = "python-babel" },
	},
	tags = { "python", "library", "i18n" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/b/babel/babel-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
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

local src = "babel-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the CLDR locale data in use: numbers, dates
	-- and locale names.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('babel') == sys.argv[1], version('babel')
import datetime
from babel import Locale
from babel.dates import format_date
from babel.numbers import format_decimal
assert format_decimal(1234.5, locale="de_DE") == "1.234,5"
assert format_date(datetime.date(2026, 12, 18), format="long", locale="en_US") == "December 18, 2026"
assert Locale.parse("fr_FR").get_display_name("en") == "French (France)"
PY
	]=],
		{ VER = version }
	)
	return true
end
