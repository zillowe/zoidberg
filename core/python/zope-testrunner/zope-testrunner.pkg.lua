local version = ZOI.VERSION or "8.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"68cb8a372fa98a5bd5531d304bb0d4f17baba0a32bdf28fe03cc27986e8b99318c4812931e5e7c96b67ef563258ef3a3fbf23851a6535c21558268caf3288c14"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same tag from git.

-- As Arch Linux's python-zope-testrunner (the Zope projects' test runner;
-- zope.interface's tests use it): a wheel built with setuptools and
-- installed with installer. Upstream's own tests need zope.testing, not
-- packaged; test() runs a passing and a failing test with the staged
-- runner.

metadata({
	name = "zope-testrunner",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Zope testrunner script",
	website = "https://github.com/zopefoundation/zope.testrunner",
	git = "https://github.com/zopefoundation/zope.testrunner",
	license = "ZPL-2.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zope Foundation and contributors",
		website = "https://github.com/zopefoundation/zope.testrunner",
	},
	bins = { "zope-testrunner" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-zope-testrunner", pacman = "python-zope-testrunner", apt = "python3-zope.testrunner" },
	},
	tags = { "python", "library", "testing", "zope" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/z/zope.testrunner/zope_testrunner-" .. version .. ".tar.gz",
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
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/setuptools",
			"zoi:@core/python/zope-exceptions",
			"zoi:@core/python/zope-interface",
		},
	},
	-- What the runner imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/zope-exceptions",
			"zoi:@core/python/zope-interface",
		},
	},
})

local src = "zope_testrunner-" .. version

function build()
	-- (setuptools 82 and later build it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.md")
end

function test()
	-- The staged runner passes a passing test and fails a failing one.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		mkdir "$w/good" "$w/bad"
		touch "$w/good/__init__.py" "$w/bad/__init__.py"
		printf 'import unittest\nclass T(unittest.TestCase):\n    def test_ok(self):\n        self.assertEqual(1 + 1, 2)\n' > "$w/good/tests.py"
		printf 'import unittest\nclass T(unittest.TestCase):\n    def test_bad(self):\n        self.assertEqual(1 + 1, 3)\n' > "$w/bad/tests.py"
		PYTHONDONTWRITEBYTECODE=1 "$ROOT/usr/bin/zope-testrunner" --path "$w" --package good | grep -F '0 failures, 0 errors'
		out="$(PYTHONDONTWRITEBYTECODE=1 "$ROOT/usr/bin/zope-testrunner" --path "$w" --package bad)" && exit 1
		printf '%s\n' "$out" | grep -F '1 failures, 0 errors'
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
