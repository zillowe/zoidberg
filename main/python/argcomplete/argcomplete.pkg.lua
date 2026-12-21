local version = ZOI.VERSION or "3.9.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist (its version from PKG-INFO, so hatch-vcs needs no git);
-- the hash matches Fedora's sources file (sha512). Arch Linux builds the
-- signed git tag of the same release; the sdist itself is not signed.
local sha512 = "263d91cbe34cdeb16f7fae0809f9cf18b9f6b0a41a7a419c5c2a91505cc85fdd39dd273bacf867c92fcd7c69a9d1b343c3c1578ba1799f64b93f23fa43fffda3"

-- Tab completion for argparse-based Python programs, as Arch Linux's
-- python-argcomplete: the argcomplete module and the
-- register-python-argcomplete and activate-global-python-argcomplete tools. Mutter's gdctl uses it
-- for its completion (and generates the bash completion with it at build
-- time). Upstream's tests drive real bash, zsh, tcsh and fish shells (not
-- all packaged): test() checks the module and the generated completion.

metadata({
	name = "argcomplete",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Easy, extensible command line tab completion of arguments for your Python script",
	website = "https://kislyuk.github.io/argcomplete/",
	git = "https://github.com/kislyuk/argcomplete",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrey Kislyuk",
		website = "https://github.com/kislyuk",
	},
	bins = { "activate-global-python-argcomplete", "register-python-argcomplete" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "cli", "completion" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/argcomplete/argcomplete-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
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

local src = "argcomplete-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.rst")
end

function test()
	-- The packaged version, and a bash completion generated for a
	-- program as mutter's build does.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('argcomplete') == sys.argv[1], version('argcomplete')
import argcomplete
from argcomplete.completers import BaseCompleter
assert issubclass(argcomplete.completers.ChoicesCompleter, BaseCompleter)
PY
		PYTHONPATH="$site" python3 "$ROOT/usr/bin/register-python-argcomplete" gdctl | grep -q 'complete .*gdctl'
	]=],
		{ VER = version }
	)
	return true
end
