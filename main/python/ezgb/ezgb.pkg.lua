local version = ZOI.VERSION or "0.2.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.
local sha512 =
	"26b1f3f918f3a61053c90fab2440f3534c8b4c51d059534182da2c3c16fd3959076661751ad5d0a8c0056ffd6feec1bd4ebfc2514d1fb961e07542adba17ff55"

-- ezgb, with which b4 (@extra/b4) reads and writes the bug reports of
-- git-bug in a git repository: a wheel built with setuptools and installed
-- with installer.

metadata({
	name = "ezgb",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Library for the bug reports git-bug keeps in git repositories",
	website = "https://git.kernel.org/pub/scm/utils/ezgb/ezgb.git/about/",
	git = "https://git.kernel.org/pub/scm/utils/ezgb/ezgb.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Ryabitsev",
		website = "https://git.kernel.org/pub/scm/utils/ezgb/ezgb.git",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-ezgb" },
	},
	tags = { "python", "library", "git" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/e/ezgb/ezgb-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/pygit2",
		},
	},
	test = {
		required = {
			"zoi:@core/git",
			"zoi:@core/python/pytest",
			"zoi:@core/python/typing-extensions",
			"zoi:@main/python/pygit2",
		},
	},
})

local src = "ezgb-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, from a copy and against the staged package; then the
	-- packaged version.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && cp -r "$SRC/tests" upstream-tests
		export HOME="$(mktemp -d)" PYTHONPATH="$site"
		(cd upstream-tests && python3 -m pytest -q -p no:cacheprovider .)
		test "$(python3 -P -c 'from importlib.metadata import version; print(version("ezgb"))')" = "$VER"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
