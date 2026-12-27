local version = ZOI.VERSION or "0.8.4"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"725645847ff902f56f40ce98c5e42aded6c006cda3ee8c112eab2008a5de2ca8b15792626cd44d3d0ec845bdca157c65270dbf602e8417434ecf1fd7a9553aa3"


metadata({
	name = "into-dbus-python",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Transforms Python values into dbus-python objects",
	website = "https://github.com/stratis-storage/into-dbus-python",
	git = "https://github.com/stratis-storage/into-dbus-python",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/stratis-storage/into-dbus-python",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/stratis-storage/into-dbus-python/archive/v" .. version .. ".tar.gz",
			name = "into-dbus-python-" .. version .. ".tar.gz",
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
			"zoi:@main/python/dbus-signature-pyparsing",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/dbus-signature-pyparsing",
		},
	},
})

local src = "into-dbus-python-" .. version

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
		python3 -c 'import sys; from importlib.metadata import version; assert version("into-dbus-python") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest tests.test_deterministic
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
