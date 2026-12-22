local version = ZOI.VERSION or "3.17.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"e9948a8086ced8366f3de291950258b145e78977dc1e873147d9045e2676ad0bd40a7362c2f2cf2a5c7583d9a5668c09d49c971427d85d8cf0ad4a8a3985c873"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-pytest-mock: a wheel built from the sdist and
-- installed with installer, and upstream's tests, the async ones with
-- pytest-asyncio.

metadata({
	name = "pytest-mock",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Thin-wrapper around the mock package for easier use with pytest",
	website = "https://github.com/pytest-dev/pytest-mock",
	git = "https://github.com/pytest-dev/pytest-mock",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bruno Oliveira",
		website = "https://github.com/pytest-dev/pytest-mock",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pytest-mock", pacman = "python-pytest-mock", apt = "python3-pytest-mock" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pytest-mock/pytest_mock-" .. version .. ".tar.gz",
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
			"zoi:@core/python/pytest-asyncio",
		},
	},
})

local src = "pytest_mock-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (the plugin registered from the staged package's
	-- entry point).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		# pytest prints full diffs when CI is set; the tests expect them cut.
		unset CI
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider tests
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
