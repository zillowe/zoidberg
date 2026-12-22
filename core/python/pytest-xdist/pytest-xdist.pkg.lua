local version = ZOI.VERSION or "3.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"be6fc4abb8221993f209b7b10ff02a00c98c42b14cf891b917bd56910ac2d1c8"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes for
-- the sdist. (Alpine Linux is at 3.8.0; Arch Linux builds the git tag.)

-- As Arch Linux's python-pytest-xdist: a wheel built with setuptools-scm
-- (told the version) and installed with installer. Upstream's tests need
-- filelock, not packaged; test() runs a small suite across two workers with
-- the staged plugin.

metadata({
	name = "pytest-xdist",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "pytest xdist plugin for distributed testing",
	website = "https://pytest-xdist.readthedocs.io/",
	git = "https://github.com/pytest-dev/pytest-xdist",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pytest-dev team",
		website = "https://github.com/pytest-dev/pytest-xdist",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pytest-xdist", pacman = "python-pytest-xdist", apt = "python3-pytest-xdist" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pytest_xdist/pytest_xdist-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/execnet",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/pytest",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/execnet",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pytest_xdist-" .. version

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

function test()
	-- Four tests pass across two workers with the staged plugin, from its
	-- entry point.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		printf 'import pytest\n@pytest.mark.parametrize("n", range(4))\ndef test_n(n, worker_id):\n    assert worker_id.startswith("gw")\n' > "$w/test_x.py"
		PYTHONDONTWRITEBYTECODE=1 python3 -m pytest -p no:cacheprovider -n 2 "$w/test_x.py" | grep -F '4 passed'
		rm -rf "$w"
		python3 -c "from importlib.metadata import version; assert version('pytest-xdist') == '$VER'"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
