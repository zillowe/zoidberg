local version = ZOI.VERSION or "1.49"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"47f98b7cc1fb61cbcd46adcf29896a31f0e015824722752e8f23d41f028a9a8bfdd84eb85d0a1c44ab8bb1ad1bcad2040e7bbcb3946acad95c7859f8bff3c37f"
-- simplejson is only for the examples of the tutorial, which upstream's tests
-- run. PyPI's sdist; the hash is Fedora's and Gentoo's too.
local simplejson_version = "4.3.0"
local simplejson_sha512 =
	"584a3c60e7aedfb6bb80d905201ec4cc717d922384fecda46ed088449beac5a28367e5441200247818e767a6ed76d49efbd4cf2b3ab5b537cdd59e374a2769da"

-- As Arch Linux's python-jsonpatch and Rocky Linux's python3-jsonpatch: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's unittest and property tests and its mypy stub
-- checks as Arch Linux does, then uses the module.

metadata({
	name = "jsonpatch",
	repo = "core/python",
	version = version,
	revision = "3",
	description = "Apply JSON Patches (RFC 6902)",
	website = "https://github.com/stefankoegl/python-json-patch",
	git = "https://github.com/stefankoegl/python-json-patch",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Kögl",
		website = "https://github.com/stefankoegl/python-json-patch",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jsonpatch", pacman = "python-jsonpatch", apt = "python3-jsonpatch" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jsonpatch/jsonpatch-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://files.pythonhosted.org/packages/source/s/simplejson/simplejson-" .. simplejson_version .. ".tar.gz",
			sha512 = simplejson_sha512,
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
					"zoi:@core/python/installer",
					"zoi:@core/python/jsonpointer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jsonpointer",
		},
	},
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/mypy",
		},
	},
})

local src = "jsonpatch-" .. version

function build()
	once.run("built", function()
		python.build(src, { skip_dependency_check = true })
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check: unittest discovery, the
	-- hypothesis property tests, then mypy's stub checks against the wheel
	-- installed into a scratch environment, as the stubs are a PEP 561
	-- package mypy finds only in an environment's site-packages).
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		simplejson="$PWD/$SIMPLEJSON"
		cd "$SRC"
		PYTHONPATH="$site:$simplejson${PYTHONPATH:+:$PYTHONPATH}" python3 -m unittest discover -vs .
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 property_tests.py
		env="$(mktemp -d)/env"
		python3 -m venv --system-site-packages --without-pip "$env"
		"$env/bin/python" -m installer dist/*.whl
		"$env/bin/python" -m mypy.stubtest --mypy-config-file pyproject.toml jsonpatch
		(cd typetests && "$env/bin/python" -m mypy --config-file ../pyproject.toml --cache-dir=/dev/null usage.py)
		rm -rf "$(dirname "$env")"
	]],
		{ SRC = src, SIMPLEJSON = "simplejson-" .. simplejson_version }
	)
	python.test_import({ "jsonpatch" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import jsonpatch; assert jsonpatch.apply_patch({'a': 1}, [{'op': 'replace', 'path': '/a', 'value': 2}]) == {'a': 2}" })
	return true
end
