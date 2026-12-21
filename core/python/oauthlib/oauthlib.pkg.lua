local version = ZOI.VERSION or "4.0.1"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The hash was checked against PyPI's
-- published sha256.
local sha512 =
	"6404b2c08afefabf0cdfc413858d7a1d186c582869d8fab1ac5a9f41bf3dca06d0484d3f8e32353619bb7d8aa26c0415fe8b356089a1482a82040fe1295e51ff"

-- As Arch Linux's python-oauthlib and Rocky Linux's python3-oauthlib: a
-- wheel built from the sdist and installed with installer.
-- test() runs upstream's tests as Arch Linux does, then uses the module.

metadata({
	name = "oauthlib",
	repo = "core/python",
	version = version,
	revision = "2",
	description = "A generic implementation of OAuth request signing",
	website = "https://github.com/oauthlib/oauthlib",
	git = "https://github.com/oauthlib/oauthlib",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OAuthlib Community",
		website = "https://github.com/oauthlib/oauthlib",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-oauthlib", pacman = "python-oauthlib", apt = "python3-oauthlib" },
	},
	tags = { "python", "library", "oauth" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/o/oauthlib/oauthlib-" .. version .. ".tar.gz",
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
		-- Arch Linux's optdepends.
		optional = {
			"zoi:@core/python/blinker: signals support",
			"zoi:@core/python/cryptography: RSA and signed token support",
			"zoi:@core/python/pyjwt: signed token support",
		},
	},
	test = {
		required = {
			"zoi:@core/python/blinker",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/pyjwt",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "oauthlib-" .. version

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
	-- Upstream's tests (Arch Linux's check, with its checkdepends, so the
	-- signal, RSA and signed-token parts run).
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider
	]],
		{ SRC = src }
	)
	python.test_import({ "oauthlib" })
	-- The module works, from the staged root.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}" python3 -c "$CHECK"
	]], { CHECK = "from oauthlib.oauth1 import Client; Client('key', client_secret='secret').sign('https://example.org/')" })
	return true
end
