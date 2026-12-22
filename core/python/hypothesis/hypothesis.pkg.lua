local version = ZOI.VERSION or "6.151.12"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"5bfae6c4b0248d2e86b44b91ac633a0131577a64b36360661a5ae205b3f008c2797bf04b34aedf2e0c453cf266e14ca75e4624dc77a08f4078504629d78f677c"
-- Upstream tags releases in its monorepo and publishes no tarball of
-- its own besides PyPI's sdist; the tag archive is the one Alpine Linux
-- builds, and the hash matches its APKBUILD (sha512). Arch Linux is at
-- 6.170 (from git), whose new Rust extension this version does not have.

-- As Alpine Linux's py3-hypothesis: a wheel built from the release tag's
-- hypothesis-python directory and installed with installer. Upstream's
-- suite needs numpy, pandas, Django, lark, libcst and more, none of which
-- Zoidberg packages; test() runs a property-based test with the staged
-- package, and its pytest plugin.

metadata({
	name = "hypothesis",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "Library for property-based testing",
	website = "https://hypothesis.works/",
	git = "https://github.com/HypothesisWorks/hypothesis",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David R. MacIver and the Hypothesis contributors",
		website = "https://github.com/HypothesisWorks/hypothesis",
	},
	bins = { "hypothesis" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-hypothesis", pacman = "python-hypothesis", apt = "python3-hypothesis" },
	},
	tags = { "python", "library", "testing" },
	sources = {
		{
			url = "https://github.com/HypothesisWorks/hypothesis/archive/hypothesis-python-" .. version .. ".tar.gz",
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
			"zoi:@core/python/sortedcontainers",
		},
		optional = {
			"zoi:@core/python/pytest: the pytest plugin",
		},
	},
	test = {
		required = {
			"zoi:@core/python/sortedcontainers",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "hypothesis-hypothesis-python-" .. version .. "/hypothesis-python"

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from hypothesis import given, settings, strategies as st
@given(st.integers(), st.integers())
def add(a, b):
    assert a + b == b + a
add()
found = []
@settings(database=None)
@given(st.integers())
def small(n):
    if n > 100:
        found.append(n)
        raise AssertionError
try:
    small()
except AssertionError:
    pass
else:
    raise SystemExit('no counterexample')
assert found[-1] == 101, found[-1]]==]

function test()
	-- A property holds for generated values and a false one is found and
	-- shrunk; then the same through the staged pytest plugin.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c "$CHECK"
		w="$(mktemp -d "$PWD/hypothesis-test.XXXXXX")"
		printf 'from hypothesis import given, strategies as st\n@given(st.lists(st.integers()))\ndef test_rev(xs):\n    assert list(reversed(list(reversed(xs)))) == xs\n' > "$w/test_h.py"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider -q "$w/test_h.py" | grep -q '1 passed'
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
