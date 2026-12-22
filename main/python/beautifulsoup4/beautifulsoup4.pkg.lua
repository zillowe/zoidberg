local version = ZOI.VERSION or "4.15.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "288e3ca7d54b06f2ac191970bc275c1939cb46d450b255bf6718b04aa37ab4f7"

-- As Arch Linux's python-beautifulsoup4: the HTML and XML screen-scraping
-- library, a wheel built with hatchling. Its parsers: Python's own, lxml
-- (@core/python/lxml) and html5lib (@main/python/html5lib) when installed.
-- Furo and the PyData Sphinx theme post-process their HTML with it.

metadata({
	name = "beautifulsoup4",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Screen-scraping library",
	website = "https://www.crummy.com/software/BeautifulSoup/bs4/",
	git = "https://git.launchpad.net/beautifulsoup",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Leonard Richardson",
		website = "https://www.crummy.com/software/BeautifulSoup/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-beautifulsoup4",
			pacman = "python-beautifulsoup4",
			apt = "python3-bs4",
		},
	},
	tags = { "python", "library", "html", "xml", "parser" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/b/beautifulsoup4/beautifulsoup4-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/typing-extensions",
			"zoi:@main/python/soupsieve",
		},
	},
	test = {
		required = {
			"zoi:@core/python/typing-extensions",
			"zoi:@main/python/soupsieve",
		},
	},
})

local src = "beautifulsoup4-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('beautifulsoup4') == sys.argv[1], version('beautifulsoup4')
from bs4 import BeautifulSoup
soup = BeautifulSoup("<div><p class='x'>one</p><p>two</p></div>", "html.parser")
assert [p.text for p in soup.select("div > p.x")] == ["one"]
assert soup.find_all("p")[1].string == "two"
PY
	]=],
		{ VER = version }
	)
	return true
end
