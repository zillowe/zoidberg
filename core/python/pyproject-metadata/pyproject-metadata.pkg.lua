local version = ZOI.VERSION or "0.12.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 0.12.1 tag, pinned by the hash in Fedora's
-- python-pyproject-metadata sources (sha512). Upstream does not sign
-- releases.
local sha512 =
	"9878c3a39391de8339c78263f6e1f042b04d3bdf1e28b126fed6878346fa67f833989ae89bff94d3b93bd78f697512d7783cdbefcc127629130dfc32c4e6eba6"

-- As Arch Linux's python-pyproject-metadata: a wheel built from the tag's
-- archive (flit-core) and installed with installer, and upstream's tests.
-- @core/python/meson-python needs it (the PEP 621 metadata of the wheels
-- it builds).

metadata({
	name = "pyproject-metadata",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "PEP 621 metadata parsing",
	website = "https://pep621.readthedocs.io/",
	git = "https://github.com/pypa/pyproject-metadata",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Filipe Laíns and the pyproject-metadata contributors",
		website = "https://github.com/pypa/pyproject-metadata",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://github.com/pypa/pyproject-metadata/archive/"
				.. version
				.. "/pyproject-metadata-"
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
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pyproject-metadata-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import sys
from importlib.metadata import version
assert version('pyproject-metadata') == sys.argv[1], version('pyproject-metadata')
import pyproject_metadata
m = pyproject_metadata.StandardMetadata.from_pyproject({
    'project': {'name': 'zoitest', 'version': '1.0', 'dependencies': ['packaging>=23']},
})
text = bytes(m.as_rfc822()).decode()
assert 'Name: zoitest' in text and 'Requires-Dist: packaging>=23' in text, text]==]

function test()
	-- Upstream's tests against the staged package; then core metadata
	-- generated from a [project] table.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider tests
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "$CHECK" "$VER"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
