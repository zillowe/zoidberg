local version = ZOI.VERSION or "26.1.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"f9ae9f3a3d313c5f111870d14308fdbb3e2d75a077e76a3b8304d6b9688902c256d7d5b097eaa41e674c29db08c5034e635ee564252096c62f64b6b817f145ae"

-- As Arch Linux's python-attrs and Rocky Linux's python3-attrs: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's tests against the staged package, as Arch Linux
-- runs them (against the installed wheel), then uses the module.

metadata({
	name = "attrs",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Classes without boilerplate",
	website = "https://www.attrs.org/",
	git = "https://github.com/python-attrs/attrs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hynek Schlawack and the attrs contributors",
		website = "https://github.com/python-attrs/attrs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-attrs", pacman = "python-attrs", apt = "python3-attrs" },
	},
	tags = { "python", "library" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/a/attrs/attrs-" .. version .. ".tar.gz",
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
					"zoi:@core/python/hatch-fancy-pypi-readme",
					"zoi:@core/python/hatch-vcs",
					"zoi:@core/python/hatchling",
					"zoi:@core/python/installer",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
	test = {
		required = {
			"zoi:@core/python/cloudpickle",
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
			"zoi:@core/python/zope-interface",
		},
	},
})

local src = "attrs-" .. version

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
	-- Upstream's tests (Arch Linux's check), against the staged package.
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider
	]],
		{ SRC = src }
	)
	python.test_import({ "attrs" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import attrs\n@attrs.define\nclass P:\n    x: int\nassert P(1).x == 1" })
	return true
end
