local version = ZOI.VERSION or "5.0.9"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"239a7ff8986ecdbe7be5e62a8ed0c9d8840811abbaefc82e9eaa9b25d744631262f183f98247e6fd7a3c2b1d5f3b27c07926ff87dd577411a52ecc9ba3f8f2e7"

-- As Arch Linux's python-configobj and Rocky Linux's python3-configobj: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's tests as Arch Linux does (src/tests, against the
-- staged package), then uses the module.

metadata({
	name = "configobj",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Config file reading, writing and validation (INI files with nesting)",
	website = "https://github.com/DiffSK/configobj",
	git = "https://github.com/DiffSK/configobj",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Foord, Nicola Larosa and the configobj contributors",
		website = "https://github.com/DiffSK/configobj",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-configobj", pacman = "python-configobj", apt = "python3-configobj" },
	},
	tags = { "python", "library", "config" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/c/configobj/configobj-" .. version .. ".tar.gz",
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
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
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
			"zoi:@core/python/pytest",
		},
	},
})

local src = "configobj-" .. version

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
		python3 -m pytest -p no:cacheprovider src/tests
	]],
		{ SRC = src }
	)
	python.test_import({ "configobj" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "from configobj import ConfigObj; c = ConfigObj(['[a]', 'b = 1']); assert c['a']['b'] == '1'" })
	return true
end
