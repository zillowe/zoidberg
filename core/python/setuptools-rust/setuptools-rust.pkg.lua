local version = ZOI.VERSION or "1.14.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "ad91c9b8ea82e1c639e2de0d7259094b502674a42e2993ec024bc9c4d52771c74afcb7be9f94c3800823cc153a36b61e544f22879fab6722d7dfd20716696168"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "setuptools-rust",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Setuptools Rust extension plugin",
	website = "https://github.com/PyO3/setuptools-rust",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The setuptools-rust developers",
		website = "https://github.com/PyO3/setuptools-rust",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "build-tool", "rust" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/setuptools-rust/setuptools_rust-" .. version .. ".tar.gz",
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
			"zoi:@core/python/semantic-version",
			"zoi:@core/python/setuptools",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/semantic-version",
		},
	},
})

local src = "setuptools_rust-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, and a Rust extension described for setuptools
	-- (its name and PyO3 binding).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('setuptools-rust') == sys.argv[1], version('setuptools-rust')
from setuptools_rust import Binding, RustExtension
ext = RustExtension("zoi._native", "Cargo.toml", binding=Binding.PyO3)
assert ext.name == "zoi._native" and ext.binding == Binding.PyO3
PY
	]=],
		{ VER = version }
	)
	return true
end
