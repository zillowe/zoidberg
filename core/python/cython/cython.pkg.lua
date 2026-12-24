local version = ZOI.VERSION or "3.3.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "0815c21cf77bd3b9b7fe858ada197a023b0e401b6389bbdf55c193d776ede8d649e2d0f8f3d687518daa57c07d3ac7c68f4f3857150fed081a6c53582642dfa1"
-- PyPI sdists are not PGP-signed. The hash matches Gentoo's Manifest.

metadata({
	name = "cython",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C-Extensions for Python",
	website = "https://cython.org/",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The cython developers",
		website = "https://cython.org/",
	},
	bins = { "cygdb", "cygdb3", "cython", "cython3", "cythonize", "cythonize3" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cython" },
		hints = { dnf = "python3-cython", pacman = "cython" },
	},
	tags = { "python", "compiler" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cython/cython-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/glibc",
		},
	},
})

local src = "cython-" .. version

function build()
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	-- As Arch Linux: also as cython3, cythonize3 and cygdb3.
	sh.run([[
		for f in cygdb cython cythonize; do
			mv "$ROOT/usr/bin/$f" "$ROOT/usr/bin/${f}3"
			ln -s "${f}3" "$ROOT/usr/bin/$f"
		done
	]])
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- The packaged version, its commands and their 3-suffixed names, and a
	-- .pyx module translated to C (no C compiler needed).
	sh.run(
		[=[
		for f in cygdb cython cythonize; do
			test -x "$ROOT/usr/bin/${f}3" && test -L "$ROOT/usr/bin/$f"
		done
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('cython') == sys.argv[1], version('cython')
import os, subprocess, tempfile
import Cython
d = tempfile.mkdtemp()
pyx = os.path.join(d, "zoi.pyx")
open(pyx, "w").write("def double(int x):\n    return 2 * x\n")
subprocess.run([sys.executable, "-m", "cython", "-3", pyx], check=True)
c = open(os.path.join(d, "zoi.c")).read()
assert "PyInit_zoi" in c
PY
	]=],
		{ VER = version }
	)
	return true
end
