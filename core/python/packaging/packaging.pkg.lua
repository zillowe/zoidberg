local version = ZOI.VERSION or "26.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "563375fad8898080ac1afec4b9deede5bc822892101ba7029781220e0b103cce61fadc359561a0d79689aed464ca3777a7164e2459107cd54401974e29a2d411"
-- Upstream does not sign releases. This is GitHub's archive of the 26.4
-- tag, as Arch Linux uses it, pinned by the hash in Arch Linux's PKGBUILD.

metadata({
	name = "packaging",
	repo = "core/python",
	version = version,
	revision = "2",
	-- Moved from @core/python-packaging.
	replaces = { "@core/python-packaging<=26.4" },
	description = "Core utilities for Python packages",
	website = "https://packaging.pypa.io",
	git = "https://github.com/pypa/packaging",
	license = "Apache-2.0 OR BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Python Packaging Authority",
		website = "https://github.com/pypa/packaging",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "packaging" },
	sources = {
		{
			url = "https://github.com/pypa/packaging/archive/" .. version .. "/python-packaging-" .. version .. ".tar.gz",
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

local src = "packaging-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE.APACHE")
	zlicense(src .. "/LICENSE.BSD")
end

function test()
	-- The packaged version, and versions, specifiers, markers and
	-- requirements parsed and evaluated.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('packaging') == sys.argv[1], version('packaging')
from packaging.markers import Marker
from packaging.requirements import Requirement
from packaging.specifiers import SpecifierSet
from packaging.version import Version
assert Version("1.36.1") > Version("1.36.0rc1")
assert Version("2.0") in SpecifierSet(">=1.36,<3")
assert Marker('python_version >= "3.8"').evaluate()
r = Requirement('zoi[cli]>=1.36; os_name == "posix"')
assert (r.name, r.extras, str(r.specifier)) == ("zoi", {"cli"}, ">=1.36")
PY
	]=],
		{ VER = version }
	)
	return true
end
