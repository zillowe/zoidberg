local version = ZOI.VERSION or "0.10.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.
local sha512 =
	"ed5a35cc7b084ce4f309d3edfd2d89cf9ec5f867265219cc601ca459596464437df7c290eb3da14844c92c4bc065fb96e399269a65094b29f97fb68f7c070124"

-- liblore, with which b4 (@extra/b4) reads public-inbox archives such as
-- lore.kernel.org: a wheel built with setuptools and installed with
-- installer. Checking DKIM and ARC results itself (its optional
-- authheaders) is left out: that module is not packaged.

metadata({
	name = "liblore",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Library for reading public-inbox archives such as lore.kernel.org",
	website = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git/about/",
	git = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Ryabitsev",
		website = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-liblore" },
	},
	tags = { "python", "library", "email", "git" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/liblore/liblore-" .. version .. ".tar.gz",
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
			"zoi:@core/python/requests",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
			"zoi:@core/python/requests",
		},
	},
})

local src = "liblore-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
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
		test "$(python3 -P -c 'from importlib.metadata import version; print(version("liblore"))')" = "$VER"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
