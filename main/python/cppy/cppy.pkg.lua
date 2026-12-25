local version = ZOI.VERSION or "1.3.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256.
local sha256 = "55b5307c11874f242ea135396f398cb67a5bbde4fab3e3c3294ea5fce43a6d68"

-- cppy, C++ headers for writing Python extension modules, as Arch Linux's
-- python-cppy. kiwisolver (@main/python/kiwisolver) is built with it.

metadata({
	name = "cppy",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "C++ headers for C extension development",
	website = "https://github.com/nucleic/cppy",
	git = "https://github.com/nucleic/cppy",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Nucleic Development Team",
		website = "https://github.com/nucleic/cppy",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-cppy", pacman = "python-cppy", apt = "python3-cppy" },
	},
	tags = { "python", "c++", "library", "header-only" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/cppy/cppy-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/setuptools",
		},
	},
})

local src = "cppy-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)

	zlicense(src .. "/LICENSE")
end

function test()
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import cppy, os; assert os.path.exists(cppy.get_include() + "/cppy/cppy.h")'
	]],
		{ SRC = src }
	)
	return true
end
