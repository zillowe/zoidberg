local version = ZOI.VERSION or "1.10"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash is the sha256 PyPI publishes for
-- the sdist (its JSON API).
local sha256 = "bfbb479c53d0a696ea7402601f4e693c97b0367837c8898bc6471adfca37a6bd"

-- As Arch Linux's python-toposort: topological sorting of dependency
-- graphs (hotdoc's extension order), a wheel built with setuptools.
-- test() runs upstream's tests.

metadata({
	name = "toposort",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Implements a topological sort algorithm",
	website = "https://gitlab.com/ericvsmith/toposort",
	git = "https://gitlab.com/ericvsmith/toposort",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric V. Smith",
		website = "https://gitlab.com/ericvsmith",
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
			dnf = "python3-toposort",
			pacman = "python-toposort",
			apt = "python3-toposort",
		},
	},
	tags = { "python", "library", "graph" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/t/toposort/toposort-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
		},
	},
})

local src = "toposort-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'from toposort import toposort_flatten as f; assert f({2: {1}, 3: {2}}) == [1, 2, 3]'
	]=])
	return true
end
