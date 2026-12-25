local version = ZOI.VERSION or "0.24.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream does not sign releases.
local sha512 =
	"a03c8ad39838f4808c1a68f869969ba54f7f09dc3166e397adb9d134e51d7e7382e3a1d8074ca480544deb8746f59e32b00b846172e35127b7c227d3ede14e01"

-- pysol_cards, which deals PySol FC's (and Microsoft FreeCell's) numbered
-- games, as Arch Linux's python-pysol_cards builds it.
-- @main/freecell-solver's build generates its sample boards with it.
-- Upstream's tests need oslotest and stestr, which are not packaged; test()
-- imports the staged modules @main/freecell-solver's board generator uses.

metadata({
	name = "pysol-cards",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Deal PySol FC Cards",
	website = "https://pypi.org/project/pysol-cards/",
	git = "https://github.com/shlomif/pysol_cards",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shlomi Fish",
		website = "https://www.shlomifish.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pysol-cards", pacman = "python-pysol_cards" },
	},
	tags = { "python", "library", "game", "cards" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pysol_cards/pysol_cards-"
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

local src = "pysol_cards-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and the modules the board generator imports.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pysol_cards') == sys.argv[1], version('pysol_cards')
from pysol_cards.cards import CardRenderer
from pysol_cards.deal_game import Game
from pysol_cards.single_deal_args_parse import SingleDealArgsParser
import pysol_cards.gen_multi_cli
PY
	]=],
		{ VER = version }
	)
	return true
end
