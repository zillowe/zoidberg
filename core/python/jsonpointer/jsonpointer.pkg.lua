local version = ZOI.VERSION or "3.12"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"8e56737a49841228998fa40c4b47ffaeeb2470e7c249ed3f43053eec9c28b899ce2df16206be9f324c559eeb4f376072cf6f218b76ff2aa77cb3c490d450967c"

-- As Arch Linux's python-jsonpointer and Rocky Linux's python3-jsonpointer: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's unittest suite as Arch Linux does, then uses the
-- module.

metadata({
	name = "jsonpointer",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "Identify specific nodes in a JSON document (RFC 6901)",
	website = "https://github.com/stefankoegl/python-json-pointer",
	git = "https://github.com/stefankoegl/python-json-pointer",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Kögl",
		website = "https://github.com/stefankoegl/python-json-pointer",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-jsonpointer", pacman = "python-jsonpointer", apt = "python3-jsonpointer" },
	},
	tags = { "python", "library", "json" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/j/jsonpointer/jsonpointer-" .. version .. ".tar.gz",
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
})

local src = "jsonpointer-" .. version

function build()
	once.run("built", function()
		python.build(src, { skip_dependency_check = true })
	end)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests (Arch Linux's check: unittest discovery).
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m unittest -v
	]],
		{ SRC = src }
	)
	python.test_import({ "jsonpointer" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "import jsonpointer; assert jsonpointer.resolve_pointer({'a': [1, 2]}, '/a/1') == 2" })
	return true
end
