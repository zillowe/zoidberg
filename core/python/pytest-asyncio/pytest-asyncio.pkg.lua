local version = ZOI.VERSION or "1.5.0"
local sh = REQUIRE("sh")
local sha512 =
	"352512f845cfad983e81f1e2d6b1ad08b238b36feb8a80572a8f74ddb4f353a93593081de4812c8a927e935a90630ccce0cae4aba19c91528873e5a93e38a1f8"
-- GitHub's archive of the v1.5.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.

-- As Arch Linux's python-pytest-asyncio: a wheel built from the tagged
-- tree (setuptools-scm, told the version, as the archive has no git
-- metadata) and installed with installer, and upstream's tests with
-- Hypothesis.

metadata({
	name = "pytest-asyncio",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Pytest support for asyncio",
	website = "https://pytest-asyncio.readthedocs.io/",
	git = "https://github.com/pytest-dev/pytest-asyncio",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pytest-dev team",
		website = "https://github.com/pytest-dev/pytest-asyncio",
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
			dnf = "python3-pytest-asyncio",
			pacman = "python-pytest-asyncio",
			apt = "python3-pytest-asyncio",
		},
	},
	tags = { "python", "library", "testing", "asyncio" },
	sources = {
		{
			url = "https://github.com/pytest-dev/pytest-asyncio/archive/v" .. version .. ".tar.gz",
			name = "pytest-asyncio-" .. version .. ".tar.gz",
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
			"zoi:@core/python/pytest",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/hypothesis",
		},
	},
})

local src = "pytest-asyncio-" .. version

function build()
	sh.run([[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC" && python -m build --wheel --no-isolation
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[cd "$SRC" && python -m installer --destdir="$ROOT" dist/*.whl]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

local check = [==[
import pytest_asyncio
from importlib.metadata import entry_points, version
assert any(e.name == 'asyncio' for e in entry_points(group='pytest11'))
assert version('pytest-asyncio') == VER, version('pytest-asyncio')]==]

function test()
	-- Upstream's tests, as Arch Linux's check() (the plugin registered from
	-- the staged package's entry point); then the staged plugin's version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider
		cd - >/dev/null
		PYTHONPATH="$site" python3 -c "VER = '$VER'
$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
