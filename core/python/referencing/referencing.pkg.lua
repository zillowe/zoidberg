local version = ZOI.VERSION or "0.37.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"8882ac50849e66da6829772bb6140fbd4c853c7fd7410bedd61b29afe071d3c631382f624f203b446887a86cb0885fbdb946092c2d2ecc1907433fd2ef7cb426"

-- As Arch Linux's python-referencing and Rocky Linux's python3-referencing: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's tests as Arch Linux does (with the referencing
-- suite the sdist carries), then uses the module.

metadata({
	name = "referencing",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "JSON reference resolution (cross-document references, $ref)",
	website = "https://github.com/python-jsonschema/referencing",
	git = "https://github.com/python-jsonschema/referencing",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Berman",
		website = "https://github.com/python-jsonschema/referencing",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-referencing", pacman = "python-referencing", apt = "python3-referencing" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/r/referencing/referencing-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/attrs",
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/python/rpds-py",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/attrs",
			"zoi:@core/python/rpds-py",
		},
	},
	test = {
		required = {
			"zoi:@core/python/jsonschema",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "referencing-" .. version

function build()
	once.run("built", function()
		python.build(src, { skip_dependency_check = true })
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (Arch Linux's check). jsonschema (a test dependency,
	-- as Arch's checkdepends) itself depends on referencing: no build
	-- cycle, it is only installed for test(), from the published package.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider
	]],
		{ SRC = src }
	)
	python.test_import({ "referencing" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import referencing; r = referencing.Registry(); assert len(list(r)) == 0" })
	return true
end
