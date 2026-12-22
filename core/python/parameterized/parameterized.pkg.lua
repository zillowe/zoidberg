local version = ZOI.VERSION or "0.9.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"2c1c97a841db631608e0a9fcd93fa1af819aa288538851e0c771b56ba0bb27fb682ac3a09fcdb33e57162926d1e8fae452f7bab9384d0c40bec9a03ab3d6b126"
-- PyPI sdists are not PGP-signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux's python-parameterized: a wheel built from the sdist
-- and installed with installer. Upstream's tests run under nose2 with mock,
-- as Alpine Linux runs them (Arch Linux runs none), with Alpine's two
-- test-only patches (upstream pull requests 169 and 176) for Python 3.12's
-- removed assertRaisesRegexp and 3.13's docstring dedenting; then test()
-- runs parameterized unittest and pytest tests with the staged package.

metadata({
	name = "parameterized",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Parameterized testing with any Python test framework",
	website = "https://github.com/wolever/parameterized",
	git = "https://github.com/wolever/parameterized",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Wolever",
		website = "https://github.com/wolever/parameterized",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-parameterized", pacman = "python-parameterized", apt = "python3-parameterized" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/parameterized/parameterized-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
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
		},
	},
	test = {
		required = {
			"zoi:@core/python/mock",
			"zoi:@core/python/nose2",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "parameterized-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-tests-assertRaisesRegex-python-3.12.patch 0002-tests-docstring-indents-python-3.13.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests under nose2 (as Alpine Linux runs them, from the
	-- tree); then parameterized unittest and pytest tests expand to one
	-- test per case with the staged package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONDONTWRITEBYTECODE=1 python3 -m nose2 -v parameterized)
		w="$(mktemp -d "$PWD/parameterized-test.XXXXXX")"
		cat > "$w/test_p.py" <<'PY'
import unittest
from parameterized import parameterized
class T(unittest.TestCase):
    @parameterized.expand([(1, 2, 3), (2, 2, 4), (0, 0, 0)])
    def test_add(self, a, b, c):
        self.assertEqual(a + b, c)
@parameterized([(2, 4), (3, 9)])
def test_square(a, b):
    assert a * a == b
PY
		cd "$w"
		PYTHONPATH="$site" python3 -m unittest -v test_p 2>&1 | grep -q 'Ran 3 tests'
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider -q test_p.py | grep -q '5 passed'
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
