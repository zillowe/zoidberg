local version = ZOI.VERSION or "1.2.1"
local sh = REQUIRE("sh")
local sha512 =
	"2a51617e420a8ece7a89b6ec539240d57d309cf5c5eaa047ebe5c720de0745d9758c19cd2c43483490e7f272a67f1301744586b47e83a23bc7c2a252c7c746c7"
-- GitHub's archive of the 1.2.1 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same archive. Upstream signs
-- nothing.

-- As Arch Linux's python-pytest-httpserver: a wheel built with poetry-core
-- and installed with installer, and upstream's tests without the release
-- check (it reads the project's toml files with the toml module).

metadata({
	name = "pytest-httpserver",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "HTTP server for pytest to test HTTP clients",
	website = "https://pytest-httpserver.readthedocs.io/",
	git = "https://github.com/csernazs/pytest-httpserver",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zsolt Cserna",
		website = "https://github.com/csernazs/pytest-httpserver",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = {
			dnf = "python3-pytest-httpserver",
			pacman = "python-pytest-httpserver",
			apt = "python3-pytest-httpserver",
		},
	},
	tags = { "python", "library", "testing", "http" },
	sources = {
		{
			url = "https://github.com/csernazs/pytest-httpserver/archive/refs/tags/" .. version .. ".tar.gz",
			name = "pytest-httpserver-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/poetry-core",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/pytest",
			"zoi:@core/python/werkzeug",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/werkzeug",
			"zoi:@core/python/requests",
		},
	},
})

local src = "pytest-httpserver-" .. version

function build()
	sh.run([[cd "$SRC" && python -m build --wheel --no-isolation]], { SRC = src })
end

function package()
	sh.run([[
		cd "$SRC"
		python -m installer --destdir="$ROOT" dist/*.whl
		install -Dm644 CHANGES.rst README.md -t "$ROOT/usr/share/doc/pytest-httpserver/"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, as Arch Linux's check() (the fixture plugin
	-- registered from the staged package's entry point).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider --ignore tests/test_release.py
		PYTHONPATH="$site" python3 -c "from importlib.metadata import version; assert version('pytest_httpserver') == '$VER'"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
