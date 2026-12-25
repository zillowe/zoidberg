local version = ZOI.VERSION or "1.21.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI source distribution; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the same release from the git tag. Upstream
-- does not sign releases.
local sha512 =
	"0e81e3e5fee69c4eb35ca7b7cac28a7e470f3b7c7b86627d7fd95da5bf28ad16c7e97b49c7b23bff9c7389d31cff32518c5660964e10d5f28f859fd50ed138f8"

-- PyQt-builder, the PEP 517 build system (pyqtbuild, a SIP project
-- factory) of PyQt and of bindings to Qt libraries, built as Arch Linux's
-- pyqt-builder. Upstream has no tests; test() imports the staged module
-- and checks its pyqt-bundle tool.

metadata({
	name = "pyqt-builder",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "The PEP 517 compliant PyQt build system",
	website = "https://github.com/Python-PyQt/PyQt-builder",
	git = "https://github.com/Python-PyQt/PyQt-builder",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Riverbank Computing",
		website = "https://www.riverbankcomputing.com/",
	},
	bins = { "pyqt-bundle", "pyqt-qt-wheel" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pyqt-builder", pacman = "pyqt-builder", apt = "python3-pyqtbuild" },
	},
	tags = { "python", "qt", "build-tool" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pyqt_builder/pyqt_builder-" .. version .. ".tar.gz",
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
			"zoi:@core/python/packaging",
			"zoi:@main/python/sip",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@main/python/sip",
		},
	},
})

local src = "pyqt_builder-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, its project factory, and its tools start.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('PyQt-builder') == sys.argv[1], version('PyQt-builder')
from pyqtbuild import PyQtProject, PyQtBindings
assert issubclass(PyQtBindings, object) and PyQtProject.__name__ == 'PyQtProject'
PY
		"$ROOT/usr/bin/pyqt-bundle" --help | grep -q 'usage'
	]=],
		{ VER = version }
	)
	return true
end
