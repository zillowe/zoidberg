local version = ZOI.VERSION or "9.2.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 =
	"97c4f3b1f3c7414aa36465e09b8220f1d03627993bd51b1282e193753c80557b"
-- PyPI sdists are not PGP-signed. The sha256 is the one PyPI publishes
-- for the sdist (Alpine Linux is at 9.1.1; Arch Linux builds the git tag).

-- As Arch Linux's python-pytest: a wheel built from the sdist and
-- installed with installer, and upstream's test suite run against it.
-- Arch's check dependencies are here too: NumPy (for pytest.approx's array
-- tests), argcomplete (the shell completion tests), pytest-xdist, Twisted
-- (the unittest integration tests), xmlschema (JUnit XML validation) and
-- decorator. pytest-xdist itself depends on pytest: no build cycle, it is
-- only installed for test(), from the published package.

-- First build: while true, the build goes without pytest-xdist,
-- Hypothesis, Twisted, xmlschema and NumPy, and test() skips upstream's
-- test suite (some of its modules import them): they are built and
-- tested with pytest, a cycle among packages never published before. The
-- staged pytest still runs a passing and a failing test. The dependencies
-- only the full build has are wrapped in full_build_only(...), last in
-- their lists. Set false after the first publish (history rewrite second
-- pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "pytest",
	repo = "core/python",
	version = version,
	revision = "3",
	description = "Simple powerful testing with Python",
	website = "https://pytest.org/",
	git = "https://github.com/pytest-dev/pytest",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Holger Krekel and the pytest contributors",
		website = "https://github.com/pytest-dev/pytest",
	},
	bins = { "py.test", "pytest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-pytest", pacman = "python-pytest", apt = "python3-pytest" },
	},
	tags = { "python", "library", "testing", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/p/pytest/pytest-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/iniconfig",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/pygments",
		},
	},
	test = {
		required = {
			"zoi:@core/python/iniconfig",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pluggy",
			"zoi:@core/python/pygments",
			"zoi:@core/python/attrs",
			"zoi:@core/python/decorator",
			"zoi:@core/python/docutils",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/pexpect",
			"zoi:@core/python/requests",
			"zoi:@core/lsof",
			"zoi:@main/python/argcomplete",
			full_build_only(
				"zoi:@core/python/hypothesis",
				"zoi:@core/python/pytest-xdist",
				"zoi:@core/python/twisted",
				"zoi:@core/python/xmlschema",
				"zoi:@main/python/numpy"
			),
		},
	},
})

local src = "pytest-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's test suite (as Arch Linux runs it), against the staged
	-- package (not on the first build, see first_build); then the staged
	-- pytest runs a passing and a failing test.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		if [ "$FIRST_BUILD" = 0 ]; then
			cd "$SRC"
			PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider testing
			cd - >/dev/null
		fi
		w="$(mktemp -d "$PWD/pytest-test.XXXXXX")"
		printf 'def test_ok():\n    assert 1 + 1 == 2\n\ndef test_bad():\n    assert 1 + 1 == 3\n' > "$w/test_x.py"
		PYTHONPATH="$site" "$ROOT/usr/bin/pytest" --version | grep -qF "$VER"
		if PYTHONPATH="$site" "$ROOT/usr/bin/pytest" -p no:cacheprovider -q "$w/test_x.py" > "$w/out"; then
			exit 1
		fi
		grep -q '1 failed, 1 passed' "$w/out"
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version, FIRST_BUILD = first_build and "1" or "0" }
	)
	return true
end
