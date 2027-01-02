local version = ZOI.VERSION or "6.178.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 =
	"7ebd33e468750bc769b35e4bf30e261427b161d457ccdb8d682e461fb9a15c10e6d335eb3baf46f10b70c778e95545d6d89bd28031ca8c851d123542a141fe2e"
-- GitHub's archive of the release's tag in upstream's monorepo, pinned by
-- hash. Upstream signs nothing. Releases after 6.178.0 are not complete on
-- PyPI (its size limit; https://github.com/HypothesisWorks/hypothesis/issues/5093).

-- As Arch Linux's python-hypothesis: a wheel with a Rust extension, built
-- with maturin from the hypothesis directory and installed with installer.
-- The crates are fetched by prepare(), pinned by Cargo.lock. Left out: the
-- web dashboard of `hypothesis fuzz`, which is only in PyPI's sdist as
-- generated JavaScript and needs packages Zoidberg lacks. Upstream's suite
-- needs numpy, pandas, Django, lark, libcst and more, none of which
-- Zoidberg packages; test() runs a property-based test with the staged
-- package, and its pytest plugin.

metadata({
	name = "hypothesis",
	repo = "core/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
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
			url = "https://github.com/HypothesisWorks/hypothesis/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "hypothesis-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/maturin",
					-- the build backend (python -m build imports it)
					"zoi:@core/maturin:python",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/rust",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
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

local src = "hypothesis-" .. version .. "/hypothesis"

function prepare()
	-- The crates Cargo.lock names, so the build runs offline.
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$SRC/rust"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		{ SRC = src }
	)
end

function build()
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$SRC"
		MATURIN_SETUP_ARGS="--frozen" python -m build --wheel --no-isolation
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

local check = [==[
from importlib.metadata import version
assert version('hypothesis') == VER, version('hypothesis')
import hypothesis._native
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
		PYTHONPATH="$site" python3 -c "VER = '$VER'
$CHECK"
		w="$(mktemp -d "$PWD/hypothesis-test.XXXXXX")"
		printf 'from hypothesis import given, strategies as st\n@given(st.lists(st.integers()))\ndef test_rev(xs):\n    assert list(reversed(list(reversed(xs)))) == xs\n' > "$w/test_h.py"
		PYTHONPATH="$site" python3 -m pytest -p no:cacheprovider -q "$w/test_h.py" | grep -q '1 passed'
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version, CHECK = check }
	)
	return true
end
