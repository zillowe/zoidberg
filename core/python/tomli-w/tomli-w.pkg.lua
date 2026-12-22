local version = ZOI.VERSION or "1.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"d7b5888d7e60eda701c4d3d02189b9e26467a647ed4e09f55ee325c6d62618de6a6b299de522d105decaee68fb9804968c59d4c911bdfb7520a0beb6c05f432b"
-- GitHub's archive of the 1.2.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.

-- As Arch Linux's python-tomli-w: a wheel built with flit-core and
-- installed with installer, and upstream's tests. They read TOML back with
-- tomli, which Zoidberg does not package: Python's own tomllib is that
-- parser (merged into the standard library), so the tests get a two-line
-- tomli module that re-exports it.

metadata({
	name = "tomli-w",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "A lil' TOML writer",
	website = "https://github.com/hukkin/tomli-w",
	git = "https://github.com/hukkin/tomli-w",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Taneli Hukkinen",
		website = "https://github.com/hukkin",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-tomli-w", pacman = "python-tomli-w", apt = "python3-tomli-w" },
	},
	tags = { "python", "library", "toml" },
	sources = {
		{
			url = "https://github.com/hukkin/tomli-w/archive/" .. version .. "/tomli-w-" .. version .. ".tar.gz",
			sha512 = sha512,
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
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "tomli-w-" .. version

function build()
	-- (flit_core 4 builds it too; the project asks for an older one.)
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package, with tomllib standing in
	-- for tomli.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		shim="$(mktemp -d)"
		printf 'from tomllib import *\nfrom tomllib import TOMLDecodeError, load, loads\n' > "$shim/tomli.py"
		cd "$SRC"
		PYTHONPATH="$site:$shim" python3 -m pytest -p no:cacheprovider tests
		PYTHONPATH="$site" python3 -c "import tomli_w, tomllib; d = {'a': 1, 'b': {'c': [1, 2]}}; assert tomllib.loads(tomli_w.dumps(d)) == d"
		rm -r "$shim"
	]=],
		{ SRC = src }
	)
	return true
end
