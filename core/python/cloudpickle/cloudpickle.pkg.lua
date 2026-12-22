local version = ZOI.VERSION or "3.1.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"cbe9fde14429a5db009ea05ce94e5182cf998c97b96918d50c10f73f9c2f4f33"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Arch Linux builds the tag archive; Alpine Linux is at
-- 3.1.2).

-- As Arch Linux's python-cloudpickle: a wheel built from the sdist and
-- installed with installer. Upstream's tests need numpy, tornado and
-- psutil's test extras; test() pickles functions with the staged
-- package.

metadata({
	name = "cloudpickle",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Extended pickling support for Python objects",
	website = "https://github.com/cloudpipe/cloudpickle",
	git = "https://github.com/cloudpipe/cloudpickle",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The cloudpickle developer team",
		website = "https://github.com/cloudpipe/cloudpickle",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-cloudpickle", pacman = "python-cloudpickle", apt = "python3-cloudpickle" },
	},
	tags = { "python", "library", "serialization" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cloudpickle/cloudpickle-" .. version .. ".tar.gz",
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
					"zoi:@core/python/flit-core",
					"zoi:@core/python/installer",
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

local src = "cloudpickle-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

local check = [==[
import pickle, cloudpickle
k = 5
f = pickle.loads(cloudpickle.dumps(lambda x: x * k))
assert f(8) == 40]==]

function test()
	-- A lambda and a closure survive a pickle round trip.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
