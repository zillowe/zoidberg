local version = ZOI.VERSION or "1.1.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "6c5822b7b756a99a356b915dd1267f52ab8a4efaa135963bd7f4bd5d368f71d7"

-- expandvars, Unix shell-like environment variable expansion for Python,
-- as Arch Linux's python-expandvars. The in-tree build backends of the
-- aio-libs C extensions (frozenlist, propcache, yarl) need it.

metadata({
	name = "expandvars",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Expand system variables Unix style",
	website = "https://github.com/sayanarijit/expandvars",
	git = "https://github.com/sayanarijit/expandvars",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Arijit Basu",
		website = "https://github.com/sayanarijit/expandvars",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-expandvars", pacman = "python-expandvars", apt = "python3-expandvars" },
	},
	tags = { "python", "library", "shell", "environment" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/e/expandvars/expandvars-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "expandvars-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()) against the staged module,
	-- then defaults, nesting and the strict error. Without upstream's pytest
	-- options: they only measure coverage, in a form pytest 9 rejects.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -m pytest -q -c /dev/null --rootdir=. -p no:cacheprovider tests)
		ZOI_A=one PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('expandvars') == sys.argv[1], version('expandvars')
from expandvars import expandvars, ExpandvarsException
assert expandvars('$ZOI_A-${ZOI_B:-${ZOI_A}two}') == 'one-onetwo'
try:
    expandvars('${ZOI_B:?unset}')
except ExpandvarsException:
    pass
else:
    raise AssertionError('strict expansion should fail')
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
