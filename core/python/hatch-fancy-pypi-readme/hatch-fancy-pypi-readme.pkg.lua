local version = ZOI.VERSION or "25.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "04b930498dc707cd66009354c30185c121f2eb056534eacf290eabfe6aabf21d9f766e0d453ec6be6648380e37a7e18c632a7198375209e76995db162a698fe4"
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.

metadata({
	name = "hatch-fancy-pypi-readme",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Fancy PyPI READMEs with Hatch",
	website = "https://github.com/hynek/hatch-fancy-pypi-readme",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The hatch-fancy-pypi-readme developers",
		website = "https://github.com/hynek/hatch-fancy-pypi-readme",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "hatch-fancy-pypi-readme" },
		hints = { dnf = "python3-hatch-fancy-pypi-readme", pacman = "python-hatch-fancy-pypi-readme" },
	},
	tags = { "python", "library", "build-tool", "packaging" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hatch-fancy-pypi-readme/hatch_fancy_pypi_readme-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatchling",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/hatchling",
		},
	},
})

local src = "hatch_fancy_pypi_readme-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, and hatchling building a package whose readme the
	-- plugin assembles from a fragment.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('hatch-fancy-pypi-readme') == sys.argv[1], version('hatch-fancy-pypi-readme')
import os, tempfile, zipfile
d = tempfile.mkdtemp()
open(os.path.join(d, "pyproject.toml"), "w").write(
    '[project]\nname = "zoitest"\nversion = "1.0"\ndynamic = ["readme"]\n'
    '[tool.hatch.metadata.hooks.fancy-pypi-readme]\ncontent-type = "text/markdown"\n'
    '[[tool.hatch.metadata.hooks.fancy-pypi-readme.fragments]]\ntext = "Zoidberg fragment"\n')
os.makedirs(os.path.join(d, "zoitest"))
open(os.path.join(d, "zoitest", "__init__.py"), "w").close()
os.chdir(d)
from hatchling.build import build_wheel
whl = zipfile.ZipFile(os.path.join(d, "dist", build_wheel(os.path.join(d, "dist"))))
meta = whl.read("zoitest-1.0.dist-info/METADATA").decode()
assert "Zoidberg fragment" in meta and "text/markdown" in meta, meta
PY
	]=],
		{ VER = version }
	)
	return true
end
