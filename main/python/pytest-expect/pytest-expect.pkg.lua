local version = ZOI.VERSION or "1.1.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"dbef3c394e974663179e91ca3cd6f096fdb055693b3e540dd0f27d6bf59a5c7298144598eb069f8f0acddd82ecce0bdce14ccd25728eb6a024d41895403e5144"
-- GitHub's archive of the 1.1.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same tag from git.

-- As Arch Linux's python-pytest-expect (html5lib's tests mark expected
-- failures with it): a wheel built with setuptools and installed with
-- installer. Upstream has no tests; test() records a failing test as
-- expected and reruns the suite with the staged plugin.

metadata({
	name = "pytest-expect",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "py.test plugin to store test expectations and mark tests based on them",
	website = "https://github.com/gsnedders/pytest-expect",
	git = "https://github.com/gsnedders/pytest-expect",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Geoffrey Sneddon",
		website = "https://github.com/gsnedders",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "python-pytest-expect", apt = "python3-pytest-expect" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://github.com/gsnedders/pytest-expect/archive/" .. version .. ".tar.gz",
			name = "pytest-expect-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/pytest",
			"zoi:@core/python/six",
			"zoi:@main/python/u-msgpack-python",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/six",
			"zoi:@main/python/u-msgpack-python",
		},
	},
})

local src = "pytest-expect-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- With the staged plugin, a failing test is recorded as expected, and the
	-- rerun passes with it marked xfail.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		w="$(mktemp -d)"
		printf 'def test_ok():\n    pass\n\ndef test_bad():\n    assert False\n' > "$w/test_x.py"
		cd "$w"
		if PYTHONDONTWRITEBYTECODE=1 python3 -m pytest -p no:cacheprovider --update-xfail test_x.py; then
			exit 1
		fi
		test -s .pytest.expect
		PYTHONDONTWRITEBYTECODE=1 python3 -m pytest -p no:cacheprovider test_x.py | grep -F '1 passed, 1 xfailed'
		cd - >/dev/null
		rm -rf "$w"
		python3 -c "from importlib.metadata import version; assert version('pytest-expect') == '$VER'"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
