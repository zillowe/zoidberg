local version = ZOI.VERSION or "0.5.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"9747d397ca05333b631f611693c298f8a3348f5c0dc6bf72fe365bc52128f41610d1bc6d31365c9beb802d956852f21681bdbc501bfd0ba57e7cd72a5004e0e5"


metadata({
	name = "dbus-client-gen",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Generates classes and methods for D-Bus clients",
	website = "https://github.com/stratis-storage/dbus-client-gen",
	git = "https://github.com/stratis-storage/dbus-client-gen",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Anne Mulhern",
		website = "https://github.com/stratis-storage/dbus-client-gen",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library" },
	sources = {
		{
			url = "https://github.com/stratis-storage/dbus-client-gen/archive/v" .. version .. ".tar.gz",
			name = "dbus-client-gen-" .. version .. ".tar.gz",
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
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "dbus-client-gen-" .. version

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
		python3 -c 'import sys; from importlib.metadata import version; assert version("dbus-client-gen") == sys.argv[1]' "$VER"
		cd "$SRC"
		python3 -m unittest tests.test_deterministic
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
