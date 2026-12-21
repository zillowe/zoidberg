local version = ZOI.VERSION or "1.7.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "945b352d9a5562764830ac7b7199d8801f4486638bf0b1630f61d7a102b466119af2c1e168cb457bcedf1212be1c5ebcb0848f05c76e91db34951f43c48ae466"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256 and Gentoo's Manifest.

metadata({
	name = "pluggy",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Plugin and hook calling mechanisms for python",
	website = "https://github.com/pytest-dev/pluggy",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pluggy developers",
		website = "https://github.com/pytest-dev/pluggy",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "plugins" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pluggy/pluggy-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools-scm",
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

local src = "pluggy-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a hook specification with two plugins whose
	-- results the hook call collects.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pluggy') == sys.argv[1], version('pluggy')
import pluggy
spec, impl = pluggy.HookspecMarker("zoi"), pluggy.HookimplMarker("zoi")
class Spec:
    @spec
    def double(self, x): ...
class A:
    @impl
    def double(self, x): return 2 * x
class B:
    @impl
    def double(self, x): return x + x + 1
pm = pluggy.PluginManager("zoi")
pm.add_hookspecs(Spec)
pm.register(A()); pm.register(B())
assert sorted(pm.hook.double(x=3)) == [6, 7]
PY
	]=],
		{ VER = version }
	)
	return true
end
