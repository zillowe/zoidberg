local version = ZOI.VERSION or "2.4.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"25caa5a06cc30b6b83d11423433f65d1f9d76c4c6a0c90e3379eaa43b9bfdb88"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux and Arch Linux build the tag archive).

-- As Arch Linux's python-sortedcontainers: a wheel built from the sdist
-- and installed with installer. test() uses the module.

metadata({
	name = "sortedcontainers",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Sorted Containers -- Sorted List, Sorted Dict, Sorted Set",
	website = "https://grantjenks.com/docs/sortedcontainers/",
	git = "https://github.com/grantjenks/python-sortedcontainers",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Grant Jenks",
		website = "https://github.com/grantjenks/python-sortedcontainers",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-sortedcontainers", pacman = "python-sortedcontainers", apt = "python3-sortedcontainers" },
	},
	tags = { "python", "library", "data-structures" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/sortedcontainers/sortedcontainers-" .. version .. ".tar.gz",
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
		},
	},
})

local src = "sortedcontainers-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
from sortedcontainers import SortedDict, SortedList, SortedSet
l = SortedList([3, 1, 2]); l.add(0)
assert list(l) == [0, 1, 2, 3] and l.bisect_left(2) == 2
assert list(SortedDict(b=1, a=2)) == ['a', 'b']
assert SortedSet('cba')[0] == 'a']==]

function test()
	-- A sorted list, dict and set from the staged package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
