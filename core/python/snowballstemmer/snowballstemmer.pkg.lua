local version = ZOI.VERSION or "3.2.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "e492ea5e800775e492e66b45ef1080db025db72eff149001023842e56297b317f6430ac9f7fcd9e5c24a5d966cd890c009c764d4c5b48837526ee866a9f0ab92"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "snowballstemmer",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "This package provides 36 stemmers for 34 languages generated from Snowball algorithms",
	website = "https://github.com/snowballstem/snowball",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The snowballstemmer developers",
		website = "https://github.com/snowballstem/snowball",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "text", "stemming" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/snowballstemmer/snowballstemmer-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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

local src = "snowballstemmer-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The packaged version, and English words reduced to their stems.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('snowballstemmer') == sys.argv[1], version('snowballstemmer')
import snowballstemmer
s = snowballstemmer.stemmer("english")
assert s.stemWord("running") == "run"
assert s.stemWords(["packages", "connected"]) == ["packag", "connect"]
PY
	]=],
		{ VER = version }
	)
	return true
end
