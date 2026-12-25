local version = ZOI.VERSION or "1.5.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "f1303ef2eec81262a4b708c3e858afe58d7c75ad91c1c05266eda7673369859a"

-- kiwisolver, a fast constraint solver (Cassowary), as Arch Linux's
-- python-kiwisolver. Matplotlib lays out figures with it.

metadata({
	name = "kiwisolver",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast implementation of the Cassowary constraint solver",
	website = "https://github.com/nucleic/kiwi",
	git = "https://github.com/nucleic/kiwi",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Nucleic Development Team",
		website = "https://github.com/nucleic/kiwi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-kiwisolver", pacman = "python-kiwisolver", apt = "python3-kiwisolver" },
	},
	tags = { "python", "c++", "library" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/k/kiwisolver/kiwisolver-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@main/python/cppy",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "kiwisolver-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged module solves two equations.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 - <<'PY'
from kiwisolver import Solver, Variable
x, y = Variable("x"), Variable("y")
solver = Solver()
solver.addConstraint(x + y == 10)
solver.addConstraint(x == 3)
solver.updateVariables()
assert y.value() == 7
PY
	]],
		{ SRC = src }
	)
	return true
end
