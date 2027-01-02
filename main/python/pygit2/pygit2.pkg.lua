local version = ZOI.VERSION or "1.21.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.
local sha512 =
	"731e6877d32309c8cc7fa339947152fbb541c93fbecbcbb944ae666435e7e47897edc27f77719fd0198cb702229c99fe8c62ee48e62d608d457a4a998a7346ac"

-- As Arch Linux's python-pygit2: a wheel built with setuptools and cffi
-- against the system's libgit2 (@core/libgit2; each pygit2 supports one
-- libgit2 series, here 1.9) and installed with installer. b4 (@extra/b4)
-- uses it. Upstream's tests run against the staged package.

metadata({
	name = "pygit2",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for libgit2",
	website = "https://www.pygit2.org/",
	git = "https://github.com/libgit2/pygit2",
	license = "GPL-2.0-only WITH GCC-exception-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "J. David Ibáñez and the pygit2 contributors",
		website = "https://github.com/libgit2/pygit2",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pygit2", pacman = "python-pygit2", apt = "python3-pygit2" },
	},
	tags = { "python", "library", "git" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pygit2/pygit2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libgit2",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cffi",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libgit2",
			"zoi:@core/python",
			"zoi:@core/python/cffi",
		},
	},
	test = {
		required = {
			"zoi:@core/git",
			"zoi:@core/gnupg",
			"zoi:@core/python/cffi",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "pygit2-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, from a copy (so the source tree's module does not
	-- shadow the staged one), without those that use the internet; then the
	-- packaged version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && mkdir upstream-tests
		cp -r "$SRC/test" "$SRC/pytest.ini" upstream-tests/
		export HOME="$(mktemp -d)" PYTHONPATH="$site"
		(cd upstream-tests && python3 -m pytest -q -p no:cacheprovider test)
		python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pygit2') == sys.argv[1], version('pygit2')
import pygit2
assert pygit2.LIBGIT2_VERSION.startswith('1.9.'), pygit2.LIBGIT2_VERSION
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
