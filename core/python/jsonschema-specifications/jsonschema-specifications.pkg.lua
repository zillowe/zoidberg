local version = ZOI.VERSION or "2025.9.1"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"04486de70d0fe5242d4a84006027499978983d7aacdb047711218510a5ffda41d5fa5da4acccb047b472e387ca580f6cb41221fb53207e931cb5bc5b9ad3a623"

-- As Arch Linux's python-jsonschema-specifications and Rocky Linux's python3-jsonschema-specifications: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's tests as Arch Linux does, then uses the module.

metadata({
	name = "jsonschema-specifications",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "The JSON Schema meta-schemas and vocabularies, exposed as a registry",
	website = "https://github.com/python-jsonschema/jsonschema-specifications",
	git = "https://github.com/python-jsonschema/jsonschema-specifications",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Julian Berman",
		website = "https://github.com/python-jsonschema/jsonschema-specifications",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jsonschema-specifications", pacman = "python-jsonschema-specifications", apt = "python3-jsonschema-specifications" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jsonschema-specifications/jsonschema_specifications-" .. version .. ".tar.gz",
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
					"zoi:@core/python/build",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
					"zoi:@core/python/referencing",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/referencing",
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
		},
	},
})

local src = "jsonschema_specifications-" .. version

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
	-- Upstream's tests (Arch Linux's check).
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider
	]],
		{ SRC = src }
	)
	python.test_import({ "jsonschema_specifications" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "from jsonschema_specifications import REGISTRY; assert 'https://json-schema.org/draft/2020-12/schema' in REGISTRY" })
	return true
end
