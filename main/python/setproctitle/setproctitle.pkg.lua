local version = ZOI.VERSION or "1.3.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (sha512, python-setproctitle). Upstream does not sign releases.
local sha512 = "c117e479de17fedbdf0651de3f5e1e72ea205dd11c723192fc6d0da45262ac16155df320d3136a89dacbcd3a974e2d46e0132de80b6cc86a00f46f94b7948d91"

-- Lets a Python process change its title (as ps and top show it), as Arch
-- Linux's python-setproctitle: the setproctitle C extension. Orca names its
-- process "orca" with it. Upstream's tests (pytest, ps) run in test() as
-- Arch Linux runs them.

metadata({
	name = "setproctitle",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Allows a python process to change its process title",
	website = "https://github.com/dvarrazzo/py-setproctitle",
	git = "https://github.com/dvarrazzo/py-setproctitle",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniele Varrazzo",
		website = "https://github.com/dvarrazzo",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "process" },
	sources = {
		{
			url = "https://github.com/dvarrazzo/py-setproctitle/archive/version-"
				.. version
				.. "/py-setproctitle-version-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/procps-ng",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "py-setproctitle-version-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged module, then a retitled
	-- process as ps shows it.
	sh.run([=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -m pytest -q "$SRC/tests"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import os, subprocess, sys
from importlib.metadata import version
assert version('setproctitle') == sys.argv[1], version('setproctitle')
import setproctitle
setproctitle.setproctitle('zoi-title-test')
out = subprocess.run(['ps', '-o', 'args=', '-p', str(os.getpid())], capture_output=True, text=True).stdout
assert 'zoi-title-test' in out, out
PY
	]=], { SRC = src, VER = version })
	return true
end
