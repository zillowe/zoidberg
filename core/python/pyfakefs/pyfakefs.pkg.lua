local version = ZOI.VERSION or "6.3.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"7c67bdf4c11b42903c7cb6c74fa63432485afc697ad6f89ecce6fb0a4e4f24ed"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Arch Linux builds the tag; Alpine Linux is at 5.9.1).

-- As Arch Linux's python-pyfakefs: a wheel built from the sdist and
-- installed with installer, and upstream's tests as Arch Linux runs them
-- (without pandas, openpyxl and xlrd, whose tests skip themselves).

metadata({
	name = "pyfakefs",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A fake file system that mocks the Python file system modules",
	website = "https://pytest-pyfakefs.readthedocs.io/",
	git = "https://github.com/pytest-dev/pyfakefs",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and John McGehee",
		website = "https://github.com/pytest-dev/pyfakefs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyfakefs", pacman = "python-pyfakefs", apt = "python3-pyfakefs" },
	},
	tags = { "python", "library", "testing", "filesystem" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyfakefs/pyfakefs-" .. version .. ".tar.gz",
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
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pyfakefs-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, and its pytest plugin's, from the staged package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/pyfakefs-test.XXXXXX")"
		cd "$w"
		PYTHONPATH="$site" python3 -m pyfakefs.tests.all_tests
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider "$site/pyfakefs/pytest_tests/pytest_plugin_test.py"
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
