local version = ZOI.VERSION or "1.13.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's sdist from PyPI; the hash is PyPI's published sha256. PyPI
-- sdists are not PGP-signed. (Arch Linux builds the git tag.)
local sha256 = "e62bdddeab3b8a0a404581a7bb6f1e8c4cc6082280870031f746074f4cac52c0"

-- jq.py, Python bindings for jq, as Arch Linux's python-jq: the Cython
-- module on the system jq and Oniguruma, not the copy of jq the sdist
-- carries (removed in prepare()). nvchecker's jq source uses it. Upstream's
-- tests run in test(), as Arch's check().

metadata({
	name = "jq",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Python bindings for the jq JSON processor",
	website = "https://github.com/mwilliamson/jq.py",
	git = "https://github.com/mwilliamson/jq.py",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Williamson",
		website = "https://github.com/mwilliamson/jq.py",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-jq", pacman = "python-jq", apt = "python3-jq" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jq/jq-" .. version .. ".tar.gz",
			name = "jq.py-" .. version .. ".tar.gz",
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
					"zoi:@core/oniguruma",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/cython",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/jq",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/oniguruma",
			"zoi:@core/python",
			"zoi:@main/jq",
		},
	},
})

local src = "jq-" .. version

function prepare()
	sh.run([[rm -r "$SRC/deps"]], { SRC = src })
end

function build()
	-- The build requirement pins one exact Cython version.
	sh.run([[
		export JQPY_USE_SYSTEM_LIBS=1
		cd "$SRC" && python -m build --wheel --no-isolation --skip-dependency-check
	]], { SRC = src })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged module, which is linked to the
	-- system libjq.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		readelf -d "$(ls "$site"/jq*.so)" | grep -q 'libjq\.so'
		cd "$SRC/tests"
		PYTHONPATH="$site" python3 -m pytest -q -p no:cacheprovider
	]=],
		{ SRC = src }
	)
	return true
end
