local version = ZOI.VERSION or "0.4.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"95cc415874432b2186fed41f75fa817186e27c4218b5c7bad7d1e8b869f071953fd718ed0e3c8f77d57c3310d4211f220e0981836cd3dab69d801be7ae09b91a"


metadata({
	name = "dbus-signature-pyparsing",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Parser for D-Bus signatures",
	website = "https://github.com/stratis-storage/dbus-signature-pyparsing",
	git = "https://github.com/stratis-storage/dbus-signature-pyparsing",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/stratis-storage/dbus-signature-pyparsing",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/stratis-storage/dbus-signature-pyparsing/archive/v" .. version .. ".tar.gz",
			name = "dbus-signature-pyparsing-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/python/pyparsing",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/pyparsing",
		},
	},
})

local src = "dbus-signature-pyparsing-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests that need nothing but the package; the Hypothesis
	-- ones want hs-dbus-signature, which is not packaged.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		python3 -c 'import sys; from importlib.metadata import version; assert version("dbus-signature-pyparsing") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest tests.test_deterministic
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
