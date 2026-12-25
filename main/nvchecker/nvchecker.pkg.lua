local version = ZOI.VERSION or "2.22"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.22 tag, which has the manual page's source and
-- the completion that the PyPI sdist lacks. The hash matches Alpine Linux's
-- APKBUILD. (Upstream signs the git tag, not the archive.)
local sha512 =
	"a0913f78da6f468986dc863ceae8b24ac2071a98703802776031bfcaef59c205e27b552513f679f851b2bb3269878ae2180c8598a69b50ab0c12f9abb75337a7"

-- nvchecker, which reports new upstream releases (this registry's
-- nvchecker.toml files are its configuration), built as Arch Linux builds
-- it: a wheel, the manual page made with Docutils, and nvtake's bash
-- completion. Left out: nvchecker-ini2toml, which converts configurations
-- from before nvchecker 2.0 and needs the abandoned toml module. Not
-- packaged, so without their optional features: awesomeversion, pygit2,
-- Dulwich, HTTPX and pyalpm (sort_version_key = "vercmp"). The tests that
-- need neither the network nor pytest-httpbin run in test().

metadata({
	name = "nvchecker",
	repo = "main",
	version = version,
	revision = "1",
	description = "New version checker for software releases",
	website = "https://nvchecker.readthedocs.io/",
	git = "https://github.com/lilydjwg/nvchecker",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "lilydjwg and the nvchecker contributors",
		website = "https://github.com/lilydjwg/nvchecker",
	},
	bins = { "nvchecker", "nvchecker-notify", "nvcmp", "nvtake" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "nvchecker" },
		hints = { pacman = "nvchecker", apt = "nvchecker" },
	},
	tags = { "python", "cli", "packaging", "development" },
	sources = {
		{
			url = "https://github.com/lilydjwg/nvchecker/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "nvchecker-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/docutils",
					"zoi:@core/python/installer",
					"zoi:@core/python/platformdirs",
					"zoi:@core/python/pygments",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/python/pycurl",
					"zoi:@main/python/structlog",
					"zoi:@main/python/tornado",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/platformdirs",
			"zoi:@main/python/pycurl",
			"zoi:@main/python/structlog",
			"zoi:@main/python/tornado",
		},
		optional = {
			"zoi:@core/git: the git source",
			"zoi:@core/python/lxml: the htmlparser and rpmrepo sources",
			"zoi:@core/python/packaging: the pypi source",
			"zoi:@main/libnotify: desktop notifications (nvchecker-notify)",
			"zoi:@main/python/aiohttp: another HTTP client",
			"zoi:@main/python/jq: the jq source",
			"zoi:@main/python/pygobject: desktop notifications (nvchecker-notify)",
		},
	},
})

local src = "nvchecker-" .. version

function build()
	python.build(src)
	-- The script runs with the python in PATH (its first line names it).
	sh.run([[make -C "$SRC/docs" man]], { SRC = src })
end

function package()
	python.install(src)
	sh.run([[
		rm "$ROOT/usr/bin/nvchecker-ini2toml"
		install -Dm644 "$SRC/scripts/nvtake.bash_completion" "$ROOT/usr/share/bash-completion/completions/nvtake"
	]], { SRC = src })
	zman(src .. "/docs/_build/man/nvchecker.1")
	zdoc(src .. "/docs/usage.rst")
	zdoc(src .. "/sample_config.toml")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's offline tests, then the staged commands: a version found by
	-- a command, compared and taken.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		export HOME="$(mktemp -d "$PWD/nvchecker-home.XXXXXX")"
		(cd "$SRC" && python3 -m pytest -q -p no:cacheprovider -m "not needs_net" \
			--ignore=tests/test_alpm.py --ignore=tests/test_alpmfiles.py --ignore=tests/test_pacman.py)

		cat > "$HOME/nv.toml" <<'TOML'
[__config__]
oldver = "old.json"
newver = "new.json"

[zoidberg]
source = "cmd"
cmd = "echo 1.2.3"
TOML
		bin="$ROOT/usr/bin"
		"$bin/nvchecker" -c "$HOME/nv.toml"
		"$bin/nvcmp" -c "$HOME/nv.toml" | grep -q 'zoidberg.*1\.2\.3'
		"$bin/nvtake" -c "$HOME/nv.toml" zoidberg
		grep -q '1\.2\.3' "$HOME/old.json"
		test -s "$ROOT/usr/share/man/man1/nvchecker.1"
		rm -rf "$HOME"
	]=],
		{ SRC = src }
	)
	return true
end
