local version = ZOI.VERSION or "2.1.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"63d83bfdd9a23e35b9c6a3261412324f964c2ec8dcd8d3c6916ee9373e0befcd"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Alpine Linux is at 2.1.1; Arch Linux builds the git tag.)

-- As Arch Linux's python-execnet (pytest-xdist's process gateway): a wheel
-- built with hatchling (hatch-vcs told the version) and installed with
-- installer, and upstream's tests.

metadata({
	name = "execnet",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Rapid multi-Python deployment",
	website = "https://execnet.readthedocs.io/",
	git = "https://github.com/pytest-dev/execnet",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Holger Krekel and others",
		website = "https://github.com/pytest-dev/execnet",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-execnet", pacman = "python-execnet", apt = "python3-execnet" },
	},
	tags = { "python", "library", "distributed" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/e/execnet/execnet-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-vcs",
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
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "execnet-" .. version

function build()
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from importlib.metadata import version
import execnet
gw = execnet.makegateway()
ch = gw.remote_exec('channel.send(channel.receive() * 2)')
ch.send(21)
assert ch.receive() == 42
gw.exit()
assert version('execnet') == VER, version('execnet')]==]

function test()
	-- Upstream's tests against the staged package (its sources are under
	-- src/), its bytecode kept out of it; then a subprocess gateway runs
	-- code. test_remote_exec_module_is_removed imports a file that its
	-- previous run deleted (fixed after this release).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		export PYTHONPYCACHEPREFIX="$(mktemp -d)"
		python3 -P -m pytest -p no:cacheprovider testing \
			-k 'not test_remote_exec_module_is_removed'
		python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
