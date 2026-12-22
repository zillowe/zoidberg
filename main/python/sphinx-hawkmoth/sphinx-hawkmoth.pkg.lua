local version = ZOI.VERSION or "0.22.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist, pinned by PyPI's published sha256 (Arch Linux builds the
-- signed git tag; no distribution publishes a hash of the sdist). PyPI
-- sdists are not PGP-signed.
local sha256 = "bb65c16da7857ee5ec2f2bf3dd05626dc040b44b4662615afab6323769159f10"

-- As Arch Linux's python-sphinx-hawkmoth: the Sphinx extension that
-- documents C sources from their comments, parsing them with libclang's
-- Python bindings. Mesa's HTML documentation uses it. Here rather than in
-- core/python: nothing in core uses it. Upstream's tests (Arch Linux's
-- check(), with strictyaml and pytest-xdist) are not in the sdist, which
-- ships only src/, and no hash is published for an archive of the tag;
-- test() runs the extension on a small C file instead.

metadata({
	name = "sphinx-hawkmoth",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Sphinx autodoc extension for C",
	website = "https://jnikula.github.io/hawkmoth/",
	git = "https://github.com/jnikula/hawkmoth",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jani Nikula and the Hawkmoth contributors",
		website = "https://github.com/jnikula/hawkmoth",
	},
	bins = { "hawkmoth" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "sphinx", "documentation", "c" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/h/hawkmoth/hawkmoth-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			-- get_include_args() asks clang for its include paths.
			"zoi:@core/llvm:clang",
			-- libclang and its Python bindings.
			"zoi:@core/llvm:clang-libs",
			"zoi:@core/python",
			"zoi:@core/python/docutils",
			"zoi:@core/python/sphinx",
		},
	},
	test = {
		required = {
			"zoi:@core/llvm:clang",
			"zoi:@core/llvm:clang-libs",
			"zoi:@core/python/docutils",
			"zoi:@core/python/sphinx",
		},
	},
})

local src = "hawkmoth-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The packaged version, then Sphinx documents a C function with the
	-- staged extension (clang's bindings parse the comment).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site"
		python3 -c 'import sys, hawkmoth; assert hawkmoth.__version__ == sys.argv[1], hawkmoth.__version__' "$VER"
		w="$(mktemp -d "$PWD/hawkmoth-test.XXXXXX")"
		cat > "$w/zoi.c" <<'C'
/**
 * Adds two numbers for the Hawkmoth test.
 */
int zoi_add(int a, int b);
C
		cat > "$w/conf.py" <<'PY'
extensions = ['hawkmoth']
hawkmoth_root = __import__('os').path.dirname(__file__)
PY
		printf 'Test\n====\n\n.. c:autofunction:: zoi_add\n   :file: zoi.c\n' > "$w/index.rst"
		python3 -m sphinx -q -b html "$w" "$w/html"
		grep -q 'Adds two numbers for the Hawkmoth test' "$w/html/index.html"
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
