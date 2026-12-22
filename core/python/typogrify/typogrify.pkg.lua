local version = ZOI.VERSION or "2.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"f0aa004e98032a6e6be4c9da65e7eb7150e36ca3bf508adbcda82b4d003e61ee"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag archive).

-- As Arch Linux's python-typogrify: a wheel built from the sdist and
-- installed with installer, and upstream's doctests as Arch Linux runs
-- them.

metadata({
	name = "typogrify",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Filters to make caring about typography on the web a bit easier",
	website = "https://github.com/justinmayer/typogrify",
	git = "https://github.com/justinmayer/typogrify",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Metts and Justin Mayer",
		website = "https://github.com/justinmayer/typogrify",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-typogrify", pacman = "python-typogrify", apt = "python3-typogrify" },
	},
	tags = { "python", "library", "typography", "text" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/typogrify/typogrify-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/smartypants",
		},
	},
	test = {
		required = {
			"zoi:@core/python/smartypants",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "typogrify-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from typogrify.filters import amp
assert amp('One & two') == 'One <span class="amp">&amp;</span> two']==]

function test()
	-- Upstream's doctests against the staged package; then a filter
	-- runs.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider --doctest-modules \
			typogrify/filters.py typogrify/packages/titlecase/tests.py
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
