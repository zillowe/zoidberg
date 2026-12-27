local version = ZOI.VERSION or "0.8.5"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"85060b3d20f99f05a832cb43cfdd0010ef230cda1ad319c223c1e4b3c8b0487b22799fe3ea182f95ff38bc0319c42aca333863db2912f77e122336ebb80e1f87"


metadata({
	name = "dbus-python-client-gen",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Generates dbus-python client code from introspection data",
	website = "https://github.com/stratis-storage/dbus-python-client-gen",
	git = "https://github.com/stratis-storage/dbus-python-client-gen",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/stratis-storage/dbus-python-client-gen",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/stratis-storage/dbus-python-client-gen/archive/v" .. version .. ".tar.gz",
			name = "dbus-python-client-gen-" .. version .. ".tar.gz",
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
	-- What the tests import.
	test = {
		required = {
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/into-dbus-python",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/into-dbus-python",
		},
	},
})

local src = "dbus-python-client-gen-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		python3 -c 'import sys; from importlib.metadata import version; assert version("dbus-python-client-gen") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest tests.test_generated
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
