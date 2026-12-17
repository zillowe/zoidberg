local version = ZOI.VERSION or "4.26.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"a7ae00392b8deb742f5826a65bce0a9149a67c6ddc4deff0bb2e99a79ed94f02c4738d93fef5247e30016fa38397ec68ecdead1c1d76a0caaf7755941544a0a2"

-- As Arch Linux's python-jsonschema and Rocky Linux's python3-jsonschema: a
-- wheel built from the sdist and installed with installer.
-- Upstream's tests need pytest, which Zoidberg does not package yet; test()
-- imports and uses the module.

metadata({
	name = "jsonschema",
	repo = "core/python",
	version = version,
	revision = "1",
	description = "An implementation of JSON Schema validation",
	website = "https://github.com/python-jsonschema/jsonschema",
	git = "https://github.com/python-jsonschema/jsonschema",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Berman",
		website = "https://github.com/python-jsonschema/jsonschema",
	},
	bins = { "jsonschema" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jsonschema", pacman = "python-jsonschema", apt = "python3-jsonschema" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jsonschema/jsonschema-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/python/jsonschema-specifications",
					"zoi:@core/python/referencing",
					"zoi:@core/python/rpds-py",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/attrs",
			"zoi:@core/python/jsonschema-specifications",
			"zoi:@core/python/referencing",
			"zoi:@core/python/rpds-py",
		},
	},
})

local src = "jsonschema-" .. version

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
	python.test_import({ "jsonschema" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import jsonschema; jsonschema.validate(3, {'type': 'integer'})\ntry:\n    jsonschema.validate('x', {'type': 'integer'})\nexcept jsonschema.ValidationError:\n    pass\nelse:\n    raise SystemExit(1)" })
	return true
end
